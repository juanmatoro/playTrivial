//
//  OnlineSession.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation
import Network

/// Conexión de la partida en red local.
///
/// - El anfitrión anuncia la partida con Bonjour ("Trivial-<código>") y acepta conexiones TCP.
/// - Los invitados buscan la partida por su código y se conectan al anfitrión.
/// - Cada mensaje viaja como 4 bytes de longitud (big-endian) seguidos del JSON en UTF-8.
class OnlineSession: GameSession {

    static let serviceType = "_playtrivial._tcp"
    static let maxPlayers = Player.funNames.count

    let isHost: Bool
    let code: String

    // Nombre del jugador de este dispositivo (el invitado lo recibe en "welcome")
    private(set) var localPlayerName: String?
    // Jugadores en la sala de espera, el anfitrión primero
    private(set) var lobbyPlayers: [String] = []
    // Cuando empieza la partida ya no se admiten jugadores nuevos
    private(set) var isGameStarted = false

    // Avisos para la pantalla que esté usando la sesión
    var onLobbyChanged: (() -> Void)?
    var onMessage: ((NetworkMessage, String?) -> Void)?   // mensaje y nombre de quien lo envía (en el anfitrión)
    var onPeerDisconnected: ((String) -> Void)?           // anfitrión: un invitado se ha ido
    var onConnectionLost: ((String) -> Void)?             // invitado: se ha perdido la conexión (motivo)

    // Anfitrión
    private var listener: NWListener?
    private var clients: [ObjectIdentifier: NWConnection] = [:]
    private var clientNames: [ObjectIdentifier: String] = [:]
    private var freeNames: [String] = []

    // Invitado
    private var browser: NWBrowser?
    private var connection: NWConnection?

    private var isClosed = false

    init(isHost: Bool, code: String) {
        self.isHost = isHost
        self.code = code
    }

    /// Código aleatorio de 6 cifras para la partida (también para las partidas por internet).
    static func randomCode() -> String {
        return String(format: "%06d", Int.random(in: 0...999_999))
    }

    private static let hostLostMessage = "Se ha perdido la conexión con el anfitrión: ha cerrado la partida o ha salido de la app."

    var serviceName: String {
        return "Trivial-\(code)"
    }

    // MARK: - Anfitrión

    func startHosting() throws {
        freeNames = Player.funNames.shuffled()
        let hostName = freeNames.removeFirst()
        localPlayerName = hostName
        lobbyPlayers = [hostName]

        let listener = try NWListener(using: .tcp)
        listener.service = NWListener.Service(name: serviceName, type: OnlineSession.serviceType)
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                self?.accept(connection)
            }
        }
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                if case .failed(let error) = state {
                    self?.lost("Se ha cortado la partida en la red Wi‑Fi. Comprueba la conexión y no bloquees la pantalla ni salgas de la app mientras esperas a los jugadores.")
                }
            }
        }
        listener.start(queue: .main)
        self.listener = listener
    }

    /// Empieza la partida y deja de anunciarla: ya no puede entrar nadie más.
    /// Así, si iOS corta el anuncio (por ejemplo, al bloquearse la pantalla), la partida sigue.
    func startGame() {
        isGameStarted = true
        listener?.cancel()
        listener = nil
    }

    private func accept(_ connection: NWConnection) {
        let id = ObjectIdentifier(connection)
        clients[id] = connection
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .cancelled:
                    self?.removeClient(id)
                default:
                    break
                }
            }
        }
        connection.start(queue: .main)
        receive(on: connection, onMessage: { [weak self] message in
            self?.handleFromClient(message, id: id)
        }, onClose: { [weak self] in
            self?.removeClient(id)
        })
    }

    private func handleFromClient(_ message: NetworkMessage, id: ObjectIdentifier) {
        guard let connection = clients[id] else { return }

        if message.type == .hello {
            // Solo se puede entrar en la sala de espera y si queda sitio
            guard !isGameStarted, lobbyPlayers.count < OnlineSession.maxPlayers, !freeNames.isEmpty else {
                let reason = isGameStarted ? "La partida ya ha empezado." : "La partida está llena."
                send(NetworkMessage(type: .rejected, reason: reason), over: connection) {
                    connection.cancel()
                }
                return
            }
            let name = freeNames.removeFirst()
            clientNames[id] = name
            lobbyPlayers.append(name)
            send(NetworkMessage(type: .welcome, playerName: name), over: connection)
            broadcast(NetworkMessage(type: .lobby, players: lobbyPlayers))
            onLobbyChanged?()
        } else if let name = clientNames[id] {
            onMessage?(message, name)
        }
    }

    private func removeClient(_ id: ObjectIdentifier) {
        guard let connection = clients.removeValue(forKey: id) else { return }
        connection.cancel()
        guard let name = clientNames.removeValue(forKey: id) else { return }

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

    /// Envía un mensaje a todos los invitados.
    func broadcast(_ message: NetworkMessage) {
        for (id, connection) in clients where clientNames[id] != nil {
            send(message, over: connection)
        }
    }

    // MARK: - Invitado

    func startJoining() {
        let browser = NWBrowser(for: .bonjour(type: OnlineSession.serviceType, domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated {
                self?.found(results)
            }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    /// Busca entre las partidas anunciadas la que tiene nuestro código.
    private func found(_ results: Set<NWBrowser.Result>) {
        guard connection == nil else { return }
        for result in results {
            if case let .service(name, _, _, _) = result.endpoint, name == serviceName {
                browser?.cancel()
                browser = nil
                connect(to: result.endpoint)
                return
            }
        }
    }

    private func connect(to endpoint: NWEndpoint) {
        let connection = NWConnection(to: endpoint, using: .tcp)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    self?.send(NetworkMessage(type: .hello))
                case .failed:
                    self?.lost(OnlineSession.hostLostMessage)
                default:
                    break
                }
            }
        }
        connection.start(queue: .main)
        receive(on: connection, onMessage: { [weak self] message in
            self?.handleFromHost(message)
        }, onClose: { [weak self] in
            self?.lost(OnlineSession.hostLostMessage)
        })
    }

    private func handleFromHost(_ message: NetworkMessage) {
        switch message.type {
        case .welcome:
            localPlayerName = message.playerName
            onLobbyChanged?()
        case .lobby:
            lobbyPlayers = message.players ?? []
            onLobbyChanged?()
        case .rejected:
            lost(message.reason ?? "No se ha podido entrar en la partida.")
        default:
            onMessage?(message, nil)
        }
    }

    /// Envía un mensaje al anfitrión.
    func send(_ message: NetworkMessage) {
        guard let connection else { return }
        send(message, over: connection)
    }

    // MARK: - Común

    private func lost(_ reason: String) {
        guard !isClosed else { return }
        disconnect()
        onConnectionLost?(reason)
    }

    /// Cierra todas las conexiones y deja de anunciar o buscar la partida.
    func disconnect() {
        isClosed = true
        listener?.cancel()
        listener = nil
        browser?.cancel()
        browser = nil
        connection?.cancel()
        connection = nil
        for connection in clients.values {
            connection.cancel()
        }
        clients = [:]
        clientNames = [:]
    }

    private func send(_ message: NetworkMessage, over connection: NWConnection, completion: (() -> Void)? = nil) {
        guard let body = try? JSONEncoder().encode(message) else { return }
        // 4 bytes con la longitud en big-endian y después el JSON
        var length = UInt32(body.count).bigEndian
        var data = Data(bytes: &length, count: 4)
        data.append(body)
        connection.send(content: data, completion: .contentProcessed { _ in
            MainActor.assumeIsolated {
                completion?()
            }
        })
    }

    /// Lee mensajes de la conexión uno detrás de otro hasta que se cierra.
    private func receive(on connection: NWConnection,
                         onMessage: @escaping (NetworkMessage) -> Void,
                         onClose: @escaping () -> Void) {
        connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] header, _, _, error in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                guard let header, header.count == 4, error == nil else {
                    onClose()
                    return
                }
                let length = header.reduce(0) { ($0 << 8) | Int($1) }
                // Tope de seguridad: un mensaje de la partida nunca ocupa tanto
                guard length > 0, length <= 1_000_000 else {
                    onClose()
                    return
                }
                connection.receive(minimumIncompleteLength: length, maximumLength: length) { body, _, _, error in
                    MainActor.assumeIsolated {
                        guard !self.isClosed else { return }
                        guard let body, body.count == length, error == nil else {
                            onClose()
                            return
                        }
                        // Los mensajes que no se entienden se ignoran
                        if let message = try? JSONDecoder().decode(NetworkMessage.self, from: body) {
                            onMessage(message)
                        }
                        self.receive(on: connection, onMessage: onMessage, onClose: onClose)
                    }
                }
            }
        }
    }
}
