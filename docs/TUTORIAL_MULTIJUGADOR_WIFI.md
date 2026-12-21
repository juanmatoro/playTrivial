# Tutorial: multijugador por Wi‑Fi en playTrivial

En este tutorial se explica, paso a paso, cómo hemos añadido a playTrivial el modo **multijugador en red local**. Con él, varios dispositivos conectados a la misma Wi‑Fi juegan la misma partida, cada jugador en su móvil. Uno crea la partida y los demás se unen con un **código de 6 cifras** (al principio eran 4). No hace falta servidor, cuenta ni conexión a internet.

> Requisitos: Xcode 27, iOS 27.2, UIKit con Storyboards. Se parte del juego para un solo dispositivo ya terminado (pasos 1–14 del [README](../README.md)).

## Índice

1. [Elegir la tecnología](#1-elegir-la-tecnología)
2. [Diseñar la arquitectura: el anfitrión manda](#2-diseñar-la-arquitectura-el-anfitrión-manda)
3. [Definir el protocolo de mensajes](#3-definir-el-protocolo-de-mensajes)
4. [Permisos de red local en el Info.plist](#4-permisos-de-red-local-en-el-infoplist)
5. [La sesión de red: `OnlineSession`](#5-la-sesión-de-red-onlinesession)
6. [Enviar y recibir mensajes por TCP](#6-enviar-y-recibir-mensajes-por-tcp)
7. [La sala de espera: `OnlineViewController`](#7-la-sala-de-espera-onlineviewcontroller)
8. [Adaptar la pantalla de juego](#8-adaptar-la-pantalla-de-juego)
9. [Desconexiones y fin de partida](#9-desconexiones-y-fin-de-partida)
10. [Probarlo](#10-probarlo)
11. [Problemas que nos encontramos](#11-problemas-que-nos-encontramos)

---

## 1. Elegir la tecnología

Valoramos cuatro opciones:

| Opción | Alcance | ¿Servidor o cuenta? | Decisión |
|---|---|---|---|
| Multipeer Connectivity | Misma red o Bluetooth | No | ❌ Obsoleto desde Xcode 27 (nota técnica TN3213). |
| **Network + Bonjour** | Misma Wi‑Fi | No | ✅ **Elegida**: sencilla, sin dependencias y es lo que recomienda Apple. |
| Game Center (GameKit) | Internet | Cuenta de Game Center y App Store Connect | Para más adelante, si queremos jugar por internet. |
| Backend propio (Firebase…) | Internet | Servicio externo | Demasiado trabajo para este proyecto. |

Del framework **Network** usamos la API clásica: `NWListener`, `NWBrowser` y `NWConnection`. Es estable, está bien documentada y no está obsoleta. Existe una API nueva (`NetworkListener`/`NetworkConnection`), pero es más compleja y no aportaba nada para un caso tan simple.

**Bonjour** (mDNS/DNS‑SD) sirve para encontrar la partida sin saber la IP del anfitrión:

- El anfitrión anuncia un servicio con un nombre.
- Los demás lo buscan por ese nombre.
- El código de partida forma parte del nombre del servicio: `Trivial-4827`.

## 2. Diseñar la arquitectura: el anfitrión manda

Usamos un modelo **cliente–servidor con anfitrión autoritativo**:

```
        ┌───────────── Anfitrión ─────────────┐
        │  GameViewController (lógica real)   │
        │  dado · preguntas · turnos · relojes│
        └──────┬───────────────▲──────────────┘
   snapshot    │               │  rollDice / answer / continueTurn
   (estado)    ▼               │
        ┌──────────── Invitados ─────────────┐
        │  GameViewController (solo pinta)    │
        └─────────────────────────────────────┘
```

- **El anfitrión** ejecuta toda la lógica del juego, la misma que ya teníamos para un solo dispositivo. Después de cada cambio envía a todos el **estado completo** de la partida (un *snapshot*).
- **Los invitados** no calculan nada. Envían sus acciones (tirar el dado, responder, continuar) y pintan el estado que reciben.

**Ventajas:**

- **No puede haber dos versiones distintas de la partida**: solo hay una, la del anfitrión.
- **Se reaprovecha casi todo `GameViewController`**: es la misma clase en todos los dispositivos, con un «modo invitado».
- **Los bancos de preguntas no tienen que coincidir**, porque el anfitrión envía el texto completo de cada pregunta. Esto es importante para jugar con la versión Android.

## 3. Definir el protocolo de mensajes

Como queremos que en el futuro un **iPhone y un Android puedan jugar juntos**, el formato de los mensajes tiene que ser explícito y sencillo. No vale el formato que Swift genera solo, porque por ejemplo los diccionarios con claves `enum` los convierte en arrays.

### Formato en el cable

Cada mensaje es un JSON en UTF‑8 precedido de **4 bytes con su longitud** (big-endian):

```
[ longitud N (4 bytes, big-endian) ][ N bytes de JSON en UTF-8 ]
```

TCP es un flujo de bytes, no de mensajes. Sin esa longitud no sabríamos dónde acaba un mensaje y empieza el siguiente.

### Tipos de mensaje

Todos los mensajes llevan un campo `type` y solo los datos que necesitan. Están en `Data/NetworkMessage.swift`:

```swift
struct NetworkMessage: Codable {

    enum MessageType: String, Codable {
        case hello          // cliente → anfitrión al conectar
        case welcome        // anfitrión → cliente: nombre asignado (playerName)
        case lobby          // anfitrión → todos: jugadores en la sala (players)
        case rejected       // anfitrión → cliente: partida llena o empezada (reason)
        case snapshot       // anfitrión → todos: estado completo de la partida (snapshot)
        case rollDice       // cliente → anfitrión: tirar el dado
        case answer         // cliente → anfitrión: responder (index)
        case continueTurn   // cliente → anfitrión: continuar tras ver el resultado
    }

    var type: MessageType
    var playerName: String? = nil
    var players: [String]? = nil
    var reason: String? = nil
    var snapshot: GameSnapshot? = nil
    var index: Int? = nil
}
```

`JSONEncoder` **omite las propiedades opcionales que valen `nil`**, así que los mensajes quedan limpios:

```json
{"type":"hello"}
{"type":"welcome","playerName":"🐙 Pulpo Pensador"}
{"type":"lobby","players":["🦉 Búho Sabelotodo","🐙 Pulpo Pensador"]}
{"type":"answer","index":2}
```

### El estado de la partida (`GameSnapshot`)

Es todo lo que un invitado necesita para pintar la pantalla:

```swift
struct GameSnapshot: Codable {
    var players: [PlayerState]
    var currentPlayerIndex: Int
    var question: Question? = nil
    var selectedAnswer: Int? = nil          // -1 = se acabó el tiempo de la pregunta
    var remainingSeconds: Int? = nil        // reloj de la partida
    var questionRemainingSeconds: Int? = nil
    var isTimeUp: Bool
    var resultMessage: String? = nil        // resultado que se muestra tras responder
    var isFinished: Bool
}
```

Los jugadores viajan en un formato pensado para la red (`PlayerState`):

- las categorías van como enteros del 0 al 5;
- los aciertos y fallos van como dos arrays de 6 números, uno por categoría.

`PlayerState` sabe convertirse desde un `Player` y volver a crearlo:

```swift
struct PlayerState: Codable {
    let name: String
    let wonCategories: [Int]
    let correct: [Int]   // aciertos por categoría (6 valores)
    let wrong: [Int]     // fallos por categoría (6 valores)
    let disconnected: Bool

    init(player: Player, disconnected: Bool) {
        name = player.name
        wonCategories = player.wonCategories.map { $0.rawValue }.sorted()
        correct = Category.allCases.map { player.stats.stats(for: $0).correct }
        wrong = Category.allCases.map { player.stats.stats(for: $0).wrong }
        self.disconnected = disconnected
    }

    var player: Player {
        return Player(
            name: name,
            wonCategories: Set(wonCategories.compactMap { Category(rawValue: $0) }),
            stats: GameStats(correct: correct, wrong: wrong)
        )
    }
}
```

Para que esto funcione añadimos dos cosas al modelo:

- `Question` pasa a ser `Codable`.
- `GameStats` tiene un `init(correct:wrong:)`, en una extensión para no perder el `init()` por defecto.

## 4. Permisos de red local en el Info.plist

Desde iOS 14, las apps que usan la red local tienen que declararlo. Si no, Bonjour no encuentra nada. En `Info.plist`:

```xml
<key>NSLocalNetworkUsageDescription</key>
<string>playTrivial usa la red local para jugar partidas con otros dispositivos conectados a la misma Wi‑Fi.</string>
<key>NSBonjourServices</key>
<array>
    <string>_playtrivial._tcp</string>
</array>
```

La primera vez que la app usa la red local en un iPhone, iOS le pide permiso al usuario con ese texto. En el simulador el aviso no aparece.

## 5. La sesión de red: `OnlineSession`

Toda la parte de red está en una clase, `Data/OnlineSession.swift`. Las pantallas no saben nada de sockets: solo llaman a métodos y reciben avisos por *closures*:

```swift
var onLobbyChanged: (() -> Void)?
var onMessage: ((NetworkMessage, String?) -> Void)?   // mensaje y nombre de quien lo envía
var onPeerDisconnected: ((String) -> Void)?           // anfitrión: un invitado se ha ido
var onConnectionLost: ((String) -> Void)?             // invitado: se ha perdido la conexión
```

### Anfitrión: anunciar la partida

`NWListener` escucha conexiones TCP en un puerto que elige el sistema. Con la propiedad `service` lo anuncia por Bonjour:

```swift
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
    listener.start(queue: .main)
    self.listener = listener
}
```

`serviceName` es `"Trivial-\(code)"`, y el código es un número aleatorio de 6 cifras: `String(format: "%06d", Int.random(in: 0...999_999))`.

> **Sobre la concurrencia:** el proyecto tiene `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. Los *handlers* de Network son `@Sendable`, pero como arrancamos todo con `queue: .main` sabemos que se ejecutan en el hilo principal. Por eso los envolvemos en `MainActor.assumeIsolated { ... }` para poder tocar las propiedades de la clase.

Cuando llega un invitado y envía `hello`, el anfitrión:

1. Comprueba que la partida no ha empezado y que queda sitio (máximo 6). Si no, responde `rejected` y cierra la conexión.
2. Le asigna un nombre divertido libre y se lo envía con `welcome`.
3. Envía a todos la lista actualizada con `lobby`.

```swift
let name = freeNames.removeFirst()
clientNames[id] = name
lobbyPlayers.append(name)
send(NetworkMessage(type: .welcome, playerName: name), over: connection)
broadcast(NetworkMessage(type: .lobby, players: lobbyPlayers))
onLobbyChanged?()
```

### Invitado: buscar la partida por su código

`NWBrowser` busca servicios Bonjour del tipo `_playtrivial._tcp`. Cuando aparece uno cuyo nombre es `Trivial-<código>`, nos conectamos a él:

```swift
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
```

No hace falta conocer la IP ni el puerto: `NWConnection(to: result.endpoint, using: .tcp)` resuelve el servicio solo. Cuando la conexión está lista (`.ready`), el invitado envía `hello`.

## 6. Enviar y recibir mensajes por TCP

### Enviar

Se codifica el mensaje a JSON y se pone delante su longitud:

```swift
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
```

### Recibir

Leemos primero exactamente 4 bytes (la longitud) y luego exactamente ese número de bytes (el JSON). Después volvemos a empezar. `receive(minimumIncompleteLength:maximumLength:)` espera a que lleguen todos los bytes pedidos, así que no hay que juntar trozos a mano:

```swift
connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] header, _, _, error in
    MainActor.assumeIsolated {
        guard let self, !self.isClosed else { return }
        guard let header, header.count == 4, error == nil else {
            onClose()
            return
        }
        let length = header.reduce(0) { ($0 << 8) | Int($1) }
        guard length > 0, length <= 1_000_000 else {   // tope de seguridad
            onClose()
            return
        }
        connection.receive(minimumIncompleteLength: length, maximumLength: length) { body, _, _, error in
            MainActor.assumeIsolated {
                // ...
                if let message = try? JSONDecoder().decode(NetworkMessage.self, from: body) {
                    onMessage(message)   // los mensajes que no se entienden se ignoran
                }
                self.receive(on: connection, onMessage: onMessage, onClose: onClose)
            }
        }
    }
}
```

Si la lectura falla o la conexión se cierra, se llama a `onClose`:

- **En el anfitrión** quita al invitado. Si estaba en la sala, libera su nombre; si estaba jugando, lo marca como desconectado.
- **En el invitado** avisa de que el anfitrión ha cerrado la partida.

## 7. La sala de espera: `OnlineViewController`

En el storyboard añadimos:

- En «Nueva partida», un botón **«Jugar en red»** con un segue *Show* (`goToOnline`) a la sala. La pantalla de inicio le pasa la duración y el tiempo por pregunta elegidos.
- La escena **«Jugar en red»** (`OnlineViewController`) contiene:
  - el botón «Crear partida»;
  - un campo de texto para el código (teclado numérico) y el botón «Unirse»;
  - una etiqueta grande con el código;
  - una etiqueta de estado con la lista de jugadores;
  - el botón «Empezar partida».
- Un segue manual `goToOnlineGame` desde la sala a la pantalla de juego.

### Crear y unirse

```swift
@IBAction func createClicked(_ sender: Any) {
    let session = OnlineSession(isHost: true, code: OnlineSession.randomCode())
    configure(session)
    do {
        try session.startHosting()
    } catch {
        showError("No se ha podido crear la partida: \(error.localizedDescription)")
        return
    }
    codeLabel.text = session.code
    codeLabel.isHidden = false
    startButton.isHidden = false
    updateLobby()
}
```

Para unirse se valida que el código tenga 6 cifras y se empieza a buscar. Con una tarea asíncrona damos **15 segundos** de margen; si en ese tiempo no se ha recibido el `welcome`, avisamos:

```swift
Task { [weak self] in
    try? await Task.sleep(for: .seconds(15))
    guard let self, self.session === session, session.localPlayerName == nil else { return }
    session.disconnect()
    self.showError("No se encuentra la partida. Comprueba el código y que estáis en la misma red Wi‑Fi.")
}
```

### Empezar la partida

- **Anfitrión:** al pulsar «Empezar partida» (activo con 2 o más jugadores), marca la sesión como empezada (ya no entra nadie más) y navega al juego.
- **Invitados:** no reciben un mensaje especial de «empezar». **El primer `snapshot` que llega significa que la partida ha empezado**:

```swift
session.onMessage = { [weak self] message, _ in
    guard let self, message.type == .snapshot, let snapshot = message.snapshot, self.firstSnapshot == nil else { return }
    self.firstSnapshot = snapshot
    self.performSegue(withIdentifier: "goToOnlineGame", sender: nil)
}
```

En `prepare(for:sender:)` se pasa la sesión a la pantalla de juego:

- **El anfitrión** le pasa además los jugadores y los relojes.
- **El invitado** le pasa el primer estado recibido.

En ese momento la pantalla de juego pasa a ser la que atiende los mensajes (`attachOnlineHandlers()`).

## 8. Adaptar la pantalla de juego

`GameViewController` es el mismo para el juego local y para el juego en red. Añadimos unas pocas propiedades:

```swift
var online: OnlineSession?               // nil = todos juegan en este dispositivo
var disconnectedPlayers: Set<String> = []
var resultMessage: String?
var isFinished = false

var isOnline: Bool { online != nil }
var isHost: Bool { online?.isHost ?? true }       // en local, este dispositivo "es el anfitrión"
var isMyTurn: Bool {
    guard let online else { return true }
    return currentPlayer.name == online.localPlayerName
}
```

### Las acciones: el anfitrión las ejecuta, el invitado las envía

```swift
func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard isMyTurn, isQuestionPending else { return }
    if isHost {
        checkAnswer(indexPath.row)
    } else {
        online?.send(NetworkMessage(type: .answer, index: indexPath.row))
    }
}
```

El anfitrión recibe las acciones de los invitados y **solo acepta las del jugador que tiene el turno**:

```swift
func handleOnlineMessage(_ message: NetworkMessage, from sender: String?) {
    if isHost {
        guard sender == currentPlayer.name, !isFinished else { return }
        switch message.type {
        case .rollDice:
            if currentQuestion == nil && !isTimeUp { rollDice() }
        case .answer:
            if let index = message.index, isQuestionPending,
               currentQuestion?.answers.indices.contains(index) == true {
                checkAnswer(index)
            }
        case .continueTurn:
            continueTurn()
        default:
            break
        }
    } else if message.type == .snapshot, let snapshot = message.snapshot {
        apply(snapshot)
    }
}
```

### Sincronizar: después de cada cambio, enviar el estado

Al final de `startTurn()`, `rollDice()`, `checkAnswer(_:)`, de cada segundo de reloj y al terminar la partida, el anfitrión llama a `syncOnline()`:

```swift
func syncOnline() {
    guard let online, online.isHost else { return }
    render()
    online.broadcast(NetworkMessage(type: .snapshot, snapshot: makeSnapshot()))
}
```

Mientras haya algún reloj en marcha, eso supone un mensaje por segundo, y así los invitados ven la cuenta atrás. **Los relojes solo corren en el anfitrión.**

### Pintar el estado en el invitado

El invitado copia el estado recibido en sus propiedades y llama a `render()`, que pinta toda la pantalla a partir de ese estado: título, categoría, pregunta, respuestas, quesitos, relojes, resultado y botón principal.

```swift
func apply(_ snapshot: GameSnapshot) {
    players = snapshot.players.map { $0.player }
    disconnectedPlayers = Set(snapshot.players.filter { $0.disconnected }.map { $0.name })
    currentPlayerIndex = snapshot.currentPlayerIndex
    currentQuestion = snapshot.question
    selectedAnswer = snapshot.selectedAnswer
    remainingSeconds = snapshot.remainingSeconds
    questionRemainingSeconds = snapshot.questionRemainingSeconds
    isTimeUp = snapshot.isTimeUp
    resultMessage = snapshot.resultMessage
    render()

    if snapshot.isFinished && !isFinished {
        isFinished = true
        performSegue(withIdentifier: "goToVictory", sender: nil)
    }
}
```

### Sin alertas: resultado en pantalla y botón «Continuar»

En el juego local, el resultado de cada respuesta salía en una alerta con «Continuar». En red no puede ser así, porque **solo el jugador del turno debe decidir cuándo seguir** y los demás también tienen que ver el resultado. Por eso:

- **El resultado:** se muestra en una etiqueta nueva (`resultLabel`) debajo de las respuestas, en todos los dispositivos. En los demás dispositivos lleva delante el nombre del jugador: «🦊 Zorro Listillo: ¡Correcto! 🎉…».
- **El botón principal tiene tres estados:**
  - «Tirar dado» para el jugador del turno;
  - «Continuar» después de responder;
  - «Esperando a …», desactivado, para los demás.

```swift
if selectedAnswer != nil && !isFinished {
    rollDiceButton.configuration?.title = isMyTurn ? "Continuar" : "Esperando a \(currentPlayer.name)"
    rollDiceButton.isEnabled = isMyTurn
} else {
    rollDiceButton.configuration?.title = isMyTurn ? "Tirar dado" : "Esperando a \(currentPlayer.name)"
    rollDiceButton.isEnabled = isMyTurn && currentQuestion == nil && !isTimeUp && !isFinished
}
```

Al pulsar «Continuar», el anfitrión aplica las mismas reglas que en local:

```swift
func continueTurn() {
    guard selectedAnswer != nil, !isFinished else { return }
    if currentPlayer.hasWon || isTimeUp {
        endGame()
    } else if lastAnswerWasCorrect {
        startTurn()          // sigue el mismo jugador
    } else {
        nextTurn()           // pasa al siguiente (saltando a los desconectados)
    }
}
```

Además:

- La barra de navegación muestra «Tu turno» o «Turno de …».
- `navigationItem.prompt` muestra «Eres …», para que cada uno sepa qué jugador es.

## 9. Desconexiones y fin de partida

- **Un invitado se va en la sala:** el anfitrión libera su nombre y su sitio.
- **Un invitado se va durante la partida:**
  - el anfitrión lo añade a `disconnectedPlayers`;
  - `nextTurn()` salta sus turnos;
  - si era su turno, se pasa al siguiente.
- **El anfitrión se va:** a los invitados se les cierra la conexión y ven la alerta «Se ha perdido la conexión con el anfitrión: ha cerrado la partida o ha salido de la app.» con el botón «Volver al inicio».
- **Salir:** en red, el botón «Salir» solo ofrece salir o seguir jugando. **Las partidas en red no se guardan.**
- **Fin de partida:** `endGame()` marca `isFinished`, envía el último estado y abre la pantalla final. Los invitados la abren al recibir `isFinished = true`. En red, el botón «Jugar de nuevo» pasa a ser **«Volver al inicio»**.

## 10. Probarlo

- **En un solo Mac:** arranca dos simuladores distintos, instala la app en los dos (desde Xcode, o con `xcrun simctl install`) y crea la partida en uno y únete desde el otro. Los simuladores usan la red del Mac, así que se encuentran entre sí.
- **Con dos ordenadores**:
  1. Mismo commit del repo y **Xcode 27** en los dos.
  2. Todos en la **misma Wi‑Fi**. Las redes de invitados, de empresa y de hotel suelen bloquear Bonjour; una red de casa o el punto de acceso de un móvil van bien.
  3. Con simuladores no hace falta firmar.
  4. En un iPhone, cada uno elige su equipo en *Signing & Capabilities* y, si hace falta, cambia el *Bundle Identifier*. Esos cambios no se suben al repo.
  5. En el iPhone hay que aceptar el permiso de red local.

Qué comprobamos:

- Unirse con el código (tarda 1–3 s) y con un código que no existe (aviso a los 15 s).
- Que la pregunta y el resultado aparecen en los dos dispositivos.
- Que solo puede jugar quien tiene el turno.
- Que el turno pasa al fallar y que cada jugador tiene sus propios quesitos.
- Que un invitado puede salir y que el anfitrión puede cerrar la partida.

## 11. Problemas que nos encontramos

- **Multipeer Connectivity está obsoleto:** lo descubrimos al consultar la documentación de Xcode 27, así que cambiamos a Network antes de escribir código.
- **El formato JSON automático de Swift** no era adecuado para compartirlo con Android. Por eso diseñamos un formato propio con `type` y campos opcionales, y un `PlayerState` con arrays en lugar de diccionarios.
- **Mensajes partidos o juntos en TCP:** se resuelve con el prefijo de longitud de 4 bytes.
- **Concurrencia:** los *handlers* de Network son `@Sendable` y el proyecto es `MainActor` por defecto. La solución fue arrancar todo en `.main` y usar `MainActor.assumeIsolated`.
- **Mensajes que llegan antes de que la vista se cargue:** al pasar de la sala al juego puede llegar un estado antes de `viewDidLoad`. Se guarda en `pendingSnapshot` y se aplica al cargar la vista.
- **Alertas bloqueantes:** en red no sirven, porque la partida no puede esperar a que alguien pulse «Continuar» en otro dispositivo. Se sustituyeron por el resultado en pantalla y el botón «Continuar» del jugador del turno.
