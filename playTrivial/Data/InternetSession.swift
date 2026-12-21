//
//  InternetSession.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseDatabase

/// Partida por internet a través de Firebase Realtime Database (mismo esquema que la versión Android).
///
/// Todo cuelga de rooms/<código>:
/// - hostUid: usuario anónimo del anfitrión. Las reglas impiden crear una sala que ya existe.
/// - broadcast: último mensaje del anfitrión para todos (lobby o snapshot) en JSON. Cada mensaje
///   sustituye al anterior, así que solo sirve para mensajes que llevan el estado completo.
/// - members/<uid>: el invitado entra escribiendo joinedAt; el anfitrión responde con name o reason.
/// - inbox/<id>: mensajes de los invitados al anfitrión ({from, message}); el anfitrión los borra al leerlos.
/// Si el anfitrión se desconecta, Firebase borra la sala; si se va un invitado, borra su entrada en members.
class InternetSession: GameSession {

    let isHost: Bool
    private(set) var code: String
    private(set) var localPlayerName: String?
    private(set) var lobbyPlayers: [String] = []
    private(set) var isGameStarted = false

    var onLobbyChanged: (() -> Void)?
    var onMessage: ((NetworkMessage, String?) -> Void)?
    var onPeerDisconnected: ((String) -> Void)?
    var onConnectionLost: ((String) -> Void)?

    private let rooms = Database.database().reference(withPath: "rooms")
    private var room: DatabaseReference { rooms.child(code) }
    private var uid: String?
    private var observers: [(DatabaseReference, DatabaseHandle)] = []
    private var isClosed = false

    // Anfitrión
    private var memberNames: [String: String] = [:]   // uid → nombre
    private var freeNames: [String] = []

    private static let networkErrorMessage = "No se ha podido conectar con el servidor de partidas. Comprueba la conexión a internet."
    private static let hostLostMessage = "Se ha perdido la conexión con el anfitrión: ha cerrado la partida o ha salido de la app."

    init(isHost: Bool, code: String = "") {
        self.isHost = isHost
        self.code = code
    }

    // MARK: - Anfitrión

    func startHosting() {
        freeNames = Player.funNames.shuffled()
        let hostName = freeNames.removeFirst()
        signIn { [weak self] uid in
            self?.createRoom(uid: uid, hostName: hostName, attemptsLeft: 5)
        }
    }

    /// Crea la sala con un código al azar; si ese código ya está en uso, las reglas lo rechazan y se prueba otro.
    private func createRoom(uid: String, hostName: String, attemptsLeft: Int) {
        code = OnlineSession.randomCode()
        let lobby = NetworkMessage(type: .lobby, players: [hostName])
        let values: [String: Any] = [
            "hostUid": uid,
            "createdAt": ServerValue.timestamp(),
            "broadcast": InternetSession.encode(lobby) ?? ""
        ]
        room.setValue(values) { [weak self] error, _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                if error != nil {
                    if attemptsLeft > 1 {
                        self.createRoom(uid: uid, hostName: hostName, attemptsLeft: attemptsLeft - 1)
                    } else {
                        self.lost(InternetSession.networkErrorMessage)
                    }
                    return
                }
                self.room.onDisconnectRemoveValue()
                self.localPlayerName = hostName
                self.lobbyPlayers = [hostName]
                self.watchRoomExists()

                let members = self.room.child("members")
                self.observe(members, .childAdded) { [weak self] snapshot in
                    self?.memberJoined(uid: snapshot.key)
                }
                self.observe(members, .childRemoved) { [weak self] snapshot in
                    self?.memberLeft(uid: snapshot.key)
                }
                self.observe(self.room.child("inbox"), .childAdded) { [weak self] snapshot in
                    self?.received(snapshot)
                }
                self.onLobbyChanged?()
            }
        }
    }

    private func memberJoined(uid: String) {
        guard memberNames[uid] == nil else { return }
        let member = room.child("members").child(uid)

        // Solo se puede entrar en la sala de espera y si queda sitio
        guard !isGameStarted, lobbyPlayers.count < OnlineSession.maxPlayers, !freeNames.isEmpty else {
            let reason = isGameStarted ? "La partida ya ha empezado." : "La partida está llena."
            member.child("reason").setValue(reason)
            return
        }
        let name = freeNames.removeFirst()
        memberNames[uid] = name
        lobbyPlayers.append(name)
        member.child("name").setValue(name)
        broadcast(NetworkMessage(type: .lobby, players: lobbyPlayers))
        onLobbyChanged?()
    }

    private func memberLeft(uid: String) {
        guard let name = memberNames.removeValue(forKey: uid) else { return }
        if isGameStarted {
            onPeerDisconnected?(name)
        } else {
            // En la sala de espera se libera su sitio y su nombre
            lobbyPlayers.removeAll { $0 == name }
            freeNames.append(name)
            broadcast(NetworkMessage(type: .lobby, players: lobbyPlayers))
            onLobbyChanged?()
        }
    }

    /// Mensaje de un invitado en el buzón del anfitrión.
    private func received(_ snapshot: DataSnapshot) {
        snapshot.ref.removeValue()
        guard let from = snapshot.childSnapshot(forPath: "from").value as? String,
              let name = memberNames[from],
              let text = snapshot.childSnapshot(forPath: "message").value as? String,
              let message = InternetSession.decode(text) else { return }
        onMessage?(message, name)
    }

    func startGame() {
        isGameStarted = true
    }

    func broadcast(_ message: NetworkMessage) {
        guard let text = InternetSession.encode(message) else { return }
        room.child("broadcast").setValue(text)
    }

    // MARK: - Invitado

    func startJoining() {
        signIn { [weak self] uid in
            self?.join(uid: uid)
        }
    }

    private func join(uid: String) {
        let member = room.child("members").child(uid)
        // Las reglas solo dejan entrar si la sala existe
        member.setValue(["joinedAt": ServerValue.timestamp()]) { [weak self] error, _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                guard error == nil else {
                    self.lost("No hay ninguna partida con el código \(self.code).")
                    return
                }
                member.onDisconnectRemoveValue()
                self.watchRoomExists()

                self.observe(member, .value) { [weak self] snapshot in
                    guard let self else { return }
                    if let reason = snapshot.childSnapshot(forPath: "reason").value as? String {
                        self.lost(reason)
                    } else if self.localPlayerName == nil, let name = snapshot.childSnapshot(forPath: "name").value as? String {
                        self.localPlayerName = name
                        self.onLobbyChanged?()
                    }
                }
                self.observe(self.room.child("broadcast"), .value) { [weak self] snapshot in
                    guard let text = snapshot.value as? String, let message = InternetSession.decode(text) else { return }
                    self?.handleFromHost(message)
                }
            }
        }
    }

    private func handleFromHost(_ message: NetworkMessage) {
        if message.type == .lobby {
            lobbyPlayers = message.players ?? []
            onLobbyChanged?()
        } else {
            onMessage?(message, nil)
        }
    }

    func send(_ message: NetworkMessage) {
        guard let uid, let text = InternetSession.encode(message) else { return }
        room.child("inbox").childByAutoId().setValue(["from": uid, "message": text])
    }

    // MARK: - Común

    private func signIn(_ completion: @escaping (String) -> Void) {
        Auth.auth().signInAnonymously { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                guard let uid = result?.user.uid else {
                    self.lost(InternetSession.networkErrorMessage)
                    return
                }
                self.uid = uid
                completion(uid)
            }
        }
    }

    /// Si la sala desaparece (el anfitrión se ha desconectado), la partida se acaba para todos.
    private func watchRoomExists() {
        observe(room.child("hostUid"), .value) { [weak self] snapshot in
            guard !snapshot.exists() else { return }
            self?.lost(InternetSession.hostLostMessage)
        }
    }

    private func observe(_ reference: DatabaseReference, _ event: DataEventType, _ handler: @escaping (DataSnapshot) -> Void) {
        let handle = reference.observe(event) { [weak self] snapshot in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                handler(snapshot)
            }
        }
        observers.append((reference, handle))
    }

    private func lost(_ reason: String) {
        guard !isClosed else { return }
        disconnect()
        onConnectionLost?(reason)
    }

    func disconnect() {
        guard !isClosed else { return }
        isClosed = true
        for (reference, handle) in observers {
            reference.removeObserver(withHandle: handle)
        }
        observers = []
        guard !code.isEmpty, let uid else { return }
        if isHost {
            room.removeValue()
        } else {
            room.child("members").child(uid).removeValue()
        }
    }

    private static func encode(_ message: NetworkMessage) -> String? {
        guard let data = try? JSONEncoder().encode(message) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func decode(_ text: String) -> NetworkMessage? {
        return try? JSONDecoder().decode(NetworkMessage.self, from: Data(text.utf8))
    }
}
