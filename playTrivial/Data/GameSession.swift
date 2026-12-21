//
//  GameSession.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

/// Lo que usan las pantallas de una partida en red, juegue por la Wi‑Fi (OnlineSession)
/// o por internet (InternetSession).
protocol GameSession: AnyObject {
    var isHost: Bool { get }
    var code: String { get }
    // Nombre del jugador de este dispositivo (el invitado lo recibe al entrar)
    var localPlayerName: String? { get }
    // Jugadores en la sala de espera, el anfitrión primero
    var lobbyPlayers: [String] { get }

    var onLobbyChanged: (() -> Void)? { get set }
    var onMessage: ((NetworkMessage, String?) -> Void)? { get set }   // mensaje y nombre de quien lo envía (en el anfitrión)
    var onPeerDisconnected: ((String) -> Void)? { get set }           // anfitrión: un invitado se ha ido
    var onConnectionLost: ((String) -> Void)? { get set }             // se ha perdido la conexión (motivo)

    /// Empieza la partida: ya no puede entrar nadie más.
    func startGame()
    /// Anfitrión: envía un mensaje a todos los invitados.
    func broadcast(_ message: NetworkMessage)
    /// Invitado: envía un mensaje al anfitrión.
    func send(_ message: NetworkMessage)
    func disconnect()
}
