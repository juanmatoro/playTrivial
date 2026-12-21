# playTrivial 🎲

Juego de preguntas tipo **Trivial** para iOS hecho con **UIKit** y **Storyboards**.

El jugador tira un dado que decide la categoría, responde a una pregunta aleatoria de esa categoría y, si acierta, gana el quesito correspondiente. Cuando consigue los seis quesitos, gana la partida.

## Categorías

| Categoría | Color |
|---|---|
| Geografía | Azul |
| Arte y Literatura | Morado |
| Historia | Amarillo |
| Entretenimiento | Rosa |
| Ciencias y Naturaleza | Verde |
| Deportes y Pasatiempos | Naranja |

## Requisitos

- Xcode 27 o superior
- iOS 27.2 o superior (simulador o dispositivo)

Abre `playTrivial.xcodeproj` y ejecuta con **Cmd + R**.

## Estructura del proyecto

```
playTrivial/
├── Data/
│   ├── Category.swift            // Las 6 categorías: nombre, color e icono
│   ├── Question.swift            // Modelo de pregunta
│   ├── GameStats.swift           // Datos de la partida: aciertos y fallos por categoría
│   ├── GameStorage.swift         // Guardar, cargar y borrar la partida (UserDefaults)
│   ├── NetworkMessage.swift      // Mensajes y estado de la partida en red (JSON)
│   ├── OnlineSession.swift       // Conexión en red local: anunciar, buscar y enviar mensajes
│   ├── Player.swift              // Jugador: nombre, quesitos y estadísticas
│   ├── TrivialRepository.swift   // Banco de preguntas y funciones aleatorias
│   └── opentdb_questions.json    // Preguntas de Open Trivia DB traducidas (paso 17)
├── ViewControllers/
│   ├── PlayersViewController.swift  // Selección del número de jugadores
│   ├── OnlineViewController.swift   // Sala de la partida en red: crear o unirse con código
│   ├── GameViewController.swift     // Pantalla de juego
│   └── VictoryViewController.swift  // Pantalla de victoria
├── ViewCells/
│   ├── AnswerViewCell.swift         // Celda de cada respuesta
│   └── CategoryStatsViewCell.swift  // Celda con las estadísticas de una categoría
├── Utils/
│   └── UIView+Styles.swift       // Extensión para esquinas, bordes y sombras
└── Views/
    └── Base.lproj/
        ├── Main.storyboard
        └── LaunchScreen.storyboard
```

---

## Construcción paso a paso

### Paso 1 · Crear el proyecto y organizar carpetas

1. En Xcode: **File ▸ New ▸ Project ▸ iOS ▸ App**, con interfaz **Storyboard** y lenguaje **Swift**.
2. Creamos las carpetas `Data`, `ViewControllers`, `ViewCells`, `Utils` y `Views`, y movemos los storyboards a `Views/Base.lproj`. Así separamos modelo, controladores, celdas, utilidades y vistas.
3. Añadimos un `.gitignore` para no subir `xcuserdata/`, `DerivedData/`, etc.

### Paso 2 · Modelo de datos

**`Category`** es un `enum` con `rawValue` entero (0…5) y conforme a `CaseIterable`, para poder recorrer o elegir al azar todas las categorías. Cada caso expone:

- `name`: el nombre que se muestra.
- `color`: el `UIColor` del quesito (`.systemBlue`, `.systemPurple`…).
- `icon`: un SF Symbol para identificarla visualmente.

```swift
enum Category: Int, CaseIterable {
    case geography
    case artAndLiterature
    case history
    case entertainment
    case science
    case sports
    // name, color, icon...
}
```

**`Question`** guarda la categoría, el texto, las respuestas posibles y el índice de la correcta:

```swift
struct Question {
    let category: Category
    let text: String
    let answers: [String]
    let correctAnswer: Int

    func isCorrect(answer index: Int) -> Bool {
        return index == correctAnswer
    }
}
```

### Paso 3 · Banco de preguntas y funciones aleatorias

En **`TrivialRepository`** guardamos 7 preguntas por categoría (42 en total) en un array estático. Las 3 primeras de cada categoría están sacadas de [psicologiaymente.com](https://psicologiaymente.com/cultura/preguntas-trivial) y el resto son de elaboración propia. Cada pregunta tiene 4 respuestas posibles.

Las dos funciones clave del juego:

```swift
/// Simula la tirada del dado: devuelve una categoría aleatoria.
static func randomCategory() -> Category {
    return Category.allCases.randomElement()!
}

/// Devuelve una pregunta aleatoria de la categoría indicada.
static func randomQuestion(of category: Category) -> Question {
    let categoryQuestions = questions.filter { question in
        question.category == category
    }
    return categoryQuestions.randomElement()!
}
```

### Paso 4 · Diseñar la pantalla de juego en el Storyboard

En `Main.storyboard`:

1. Un **Navigation Controller** como controlador inicial, con el `GameViewController` como raíz (título «Trivial»).
2. Un **UIStackView vertical** anclado al *safe area*, que contiene de arriba abajo:
   - **Indicador de quesitos**: un stack horizontal con 6 `UIView` de 40×40. Cada vista tiene un `tag` de 0 a 5 que coincide con el `rawValue` de su `Category`.
   - **Vista de categoría**: una etiqueta compacta en forma de cápsula (`cornerConfiguration = .capsule()`) con un icono y un `UILabel`. Muestra la categoría que ha salido en el dado: en gris con «Sin categoría» antes de tirar, y rellena del color de la categoría después. Su forma y tamaño la diferencian del botón de tirar el dado, para que no parezca pulsable.
   - **Label de la pregunta** (`numberOfLines = 0` para que ocupe varias líneas).
   - **UITableView** de respuestas, con una celda prototipo `Answer Cell` de clase `AnswerViewCell`.
   - **Botón «Tirar dado»** con estilo *filled* e icono `dice.fill`.
3. Conectamos los `@IBOutlet` y la `@IBAction`. Los 6 quesitos se conectan como **outlet collection** (`@IBOutlet var cheeseViews: [UIView]!`).

### Paso 5 · Estilos reutilizables

`UIView+Styles.swift` añade métodos encadenables a `UIView`: `roundCorners(radius:)`, `roundAsCircle()`, `setBorder(width:color:)` y `setShadow(...)`. Con ellos dejamos las tarjetas de respuesta redondeadas y los quesitos circulares:

```swift
cardView
    .roundCorners(radius: 16)
    .setBorder(width: 1, color: .lightGray)
```

### Paso 6 · Celda de respuesta

`AnswerViewCell` tiene un `cardView` y un `answerLabel`. Su método `configure(with:highlightColor:)` pinta la respuesta y, cuando ya se ha contestado, colorea la tarjeta:

```swift
func configure(with answer: String, highlightColor: UIColor? = nil) {
    answerLabel.text = answer
    cardView.backgroundColor = highlightColor ?? .systemBackground
    answerLabel.textColor = highlightColor == nil ? .label : .white
}
```

### Paso 7 · Lógica del juego (`GameViewController`)

El controlador es `UITableViewDataSource` y `UITableViewDelegate`, y guarda el estado de la partida:

```swift
var currentQuestion: Question?
var selectedAnswer: Int?
var wonCategories: Set<Category> = []
```

**Tirar el dado:** obtiene una categoría y una pregunta aleatorias, actualiza la vista de categoría con su color e icono, muestra la pregunta y recarga la tabla. El botón se desactiva hasta que el jugador responda.

```swift
@IBAction func rollDiceClicked(_ sender: Any) {
    let category = TrivialRepository.randomCategory()
    currentQuestion = TrivialRepository.randomQuestion(of: category)
    // ...actualizar UI
    rollDiceButton.isEnabled = false
    tableView.reloadData()
}
```

**Mostrar respuestas:** `numberOfRowsInSection` devuelve el número de respuestas, y `cellForRowAt` configura cada celda. Si ya se ha respondido, la correcta se pinta en **verde** y la elegida, si es incorrecta, en **rojo**.

**Seleccionar una respuesta:** en `didSelectRowAt` llamamos a `checkAnswer(_:)`, que:

1. Comprueba si la respuesta es correcta con `question.isCorrect(answer:)`.
2. Si es correcta y el jugador **aún no tenía ese quesito**, lo añade a `wonCategories` y actualiza el indicador.
3. Avisa del resultado con un `UIAlertController`. Si ha fallado, le dice cuál era la respuesta correcta.
4. Al cerrar la alerta, si ya tiene los 6 quesitos lanza el segue `goToVictory`. Si no, vuelve a activar el botón del dado.

**Indicador de quesitos:** cada vista se identifica por su `tag`. Si el quesito está ganado se rellena con el color de la categoría; si no, solo se dibuja el borde.

```swift
func updateCheeses() {
    for cheeseView in cheeseViews {
        let category = Category(rawValue: cheeseView.tag)!
        if wonCategories.contains(category) {
            cheeseView.backgroundColor = category.color
            cheeseView.setBorder(width: 0, color: category.color)
        } else {
            cheeseView.backgroundColor = .clear
            cheeseView.setBorder(width: 2, color: category.color)
        }
    }
}
```

### Paso 8 · Pantalla de victoria

1. En el storyboard añadimos un `VictoryViewController` con un trofeo (`trophy.fill`), el texto «¡Has ganado!» y un botón **«Jugar de nuevo»**.
2. Lo conectamos desde el juego con un segue **Present Modally** a pantalla completa, con identificador `goToVictory`.
3. En `prepare(for:sender:)` le pasamos un *closure* que reinicia la partida:

```swift
override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    if segue.identifier == "goToVictory" {
        let victoryViewController = segue.destination as! VictoryViewController
        victoryViewController.onPlayAgain = { [weak self] in
            self?.resetGame()
        }
    }
}
```

Al pulsar «Jugar de nuevo», `VictoryViewController` ejecuta `onPlayAgain` y se cierra con `dismiss`.

### Paso 9 · Datos de la partida

Guardamos en una variable las respuestas **acertadas y falladas de cada categoría** durante toda la partida, hasta conseguir los 6 quesitos, y las mostramos en la pantalla de victoria.

**Modelo.** En `GameStats.swift`, `CategoryStats` cuenta los aciertos y fallos de una categoría, y `GameStats` agrupa las seis en un diccionario `[Category: CategoryStats]`:

```swift
struct GameStats {
    private(set) var byCategory: [Category: CategoryStats] = [:]

    mutating func register(category: Category, correct: Bool) {
        var stats = byCategory[category] ?? CategoryStats()
        if correct {
            stats.correct += 1
        } else {
            stats.wrong += 1
        }
        byCategory[category] = stats
    }

    // stats(for:), totalCorrect, totalWrong, totalAnswered...
}
```

**Registro.** `GameViewController` tiene una variable `var gameStats = GameStats()`:

- En `checkAnswer(_:)` registra cada respuesta con `gameStats.register(category:correct:)`. También cuentan los aciertos en categorías cuyo quesito ya se tenía.
- En `resetGame()` se vacía al empezar una partida nueva.
- En `prepare(for:sender:)` se pasa a la pantalla de victoria: `victoryViewController.gameStats = gameStats`.

**Pantalla final.** `VictoryViewController` muestra:

- Una línea de resumen con el total de preguntas, aciertos y fallos (por ejemplo, «13 preguntas · 12 acertadas · 1 fallada»). Un pequeño método `plural(_:_:_:)` pone cada palabra en singular o plural según el número.
- Un `UITableView` con una fila por categoría. Cada fila es una `CategoryStatsViewCell` con el color de la categoría, su nombre y los contadores ✓ (verde) y ✗ (rojo).

```swift
func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "Stats Cell", for: indexPath) as! CategoryStatsViewCell
    let category = Category.allCases[indexPath.row]
    cell.configure(with: category, stats: gameStats.stats(for: category))
    return cell
}
```

---

### Paso 10 · Multijugador por turnos

Varios jugadores (de 1 a 6) se turnan en el mismo dispositivo. Seguimos las reglas del Trivial clásico: **si aciertas, sigues tirando; si fallas, el turno pasa al siguiente jugador**. Gana el primero que consigue los 6 quesitos.

**Modelo.** Cada jugador guarda sus propios quesitos y estadísticas en `Player.swift`:

```swift
struct Player {
    let name: String
    var wonCategories: Set<Category> = []
    var stats = GameStats()

    var hasWon: Bool {
        return wonCategories.count == Category.allCases.count
    }
}
```

**Pantalla de selección de jugadores.** Añadimos al storyboard un `PlayersViewController` («Nueva partida») y lo ponemos como raíz del Navigation Controller, en lugar del juego:

- Un `UIStepper` con `minimumValue = 1` y `maximumValue = 6`. Al cambiar, el label muestra «1 jugador», «2 jugadores»…
- Un botón **«Empezar partida»** con un segue *Show* (`goToGame`) hacia el `GameViewController`.
- En `prepare(for:sender:)` creamos los jugadores:

```swift
gameViewController.players = (1...playersCount).map { number in
    Player(name: "Jugador \(number)")
}
```

**Lógica de turnos en `GameViewController`.** Las variables `wonCategories` y `gameStats` del paso 9 pasan a cada jugador. El controlador guarda ahora la lista de jugadores y el índice del jugador en turno:

```swift
var players: [Player] = [Player(name: "Jugador 1")]
var currentPlayerIndex = 0

var currentPlayer: Player {
    return players[currentPlayerIndex]
}
```

- `checkAnswer(_:)` registra la respuesta y el quesito en `players[currentPlayerIndex]`.
- Al cerrar la alerta:
  - si el jugador ya tiene los 6 quesitos, se abre la pantalla de victoria;
  - si ha acertado, vuelve a tirar;
  - si ha fallado, se llama a `nextTurn()`.
- `nextTurn()` avanza al siguiente jugador con `(currentPlayerIndex + 1) % players.count` y llama a `startTurn()`.
- `startTurn()` limpia la pregunta, pone en la barra de navegación «Turno de Jugador N» y muestra en el indicador **los quesitos del jugador en turno**.
- Las alertas indican si el jugador sigue («Sigue jugando Jugador 2») o a quién le toca («Turno de Jugador 3»).

**Pantalla de victoria.** Recibe el ganador y todos los jugadores:

- Título «¡Jugador N ha ganado!», o «¡Has ganado!» si juega una sola persona.
- Línea de resumen con los totales de la partida, sumando a todos los jugadores.
- Tabla con **una sección por jugador**, con el ganador primero. La cabecera de cada sección resume sus quesitos, aciertos y fallos (por ejemplo, «Jugador 2 · 1 quesito · ✓ 1 · ✗ 1»), y debajo van sus 6 filas de categorías.
- «Jugar de nuevo» reinicia la partida con los mismos jugadores.

### Paso 11 · Salir y guardar la partida

En la barra de navegación del juego sustituimos el botón «atrás» por un botón **«Salir»** (`leftBarButtonItem` con `hidesBackButton`). Así no se puede abandonar la partida por accidente, ni siquiera deslizando desde el borde.

**Opciones al salir.** Al pulsar «Salir» aparece una alerta con tres opciones:

- **Guardar y salir:** guarda la partida para continuarla más tarde.
- **Salir sin guardar** (en rojo): se pierde el progreso.
- **Seguir jugando.**

Si hay una pregunta sin responder, la opción de guardar no aparece, para que no se pueda esquivar una pregunta difícil:

```swift
let canSave = currentQuestion == nil || selectedAnswer != nil
// ...
if canSave {
    alert.addAction(UIAlertAction(title: "Guardar y salir", style: .default) { _ in
        GameStorage.save(SavedGame(players: self.players, currentPlayerIndex: self.currentPlayerIndex))
        self.navigationController?.popToRootViewController(animated: true)
    })
}
```

**Modelos guardables.** Para poder guardar, hacemos `Codable` los modelos `Category`, `CategoryStats`, `GameStats` y `Player`. El estado de la partida se agrupa en un `SavedGame`:

```swift
struct SavedGame: Codable {
    let players: [Player]
    let currentPlayerIndex: Int
}
```

**Dónde se guarda.** `GameStorage` lo guarda en `UserDefaults` como JSON, así que se conserva aunque se cierre la app:

```swift
class GameStorage {
    static let key = "savedGame"

    static func save(_ game: SavedGame) {
        if let data = try? JSONEncoder().encode(game) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func load() -> SavedGame? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SavedGame.self, from: data)
    }

    static func delete() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
```

**Continuar la partida.** En `PlayersViewController`, cada vez que aparece la pantalla (`viewWillAppear`) comprobamos si hay una partida guardada:

- Si la hay, mostramos el botón **«Continuar partida»** con un resumen, por ejemplo «2 jugadores · Turno de Jugador 2».
- Ese botón tiene un segue `continueGame` que pasa al juego los jugadores y el turno guardados. Por eso `GameViewController` ya no reinicia los jugadores en `viewDidLoad`: llama directamente a `startTurn()`.
- Si se pulsa «Empezar partida» habiendo una guardada, `shouldPerformSegue(withIdentifier:sender:)` pide confirmación antes de borrarla.

**Cuándo se borra la partida guardada:** al ganar, al salir sin guardar y al empezar una partida nueva.

### Paso 12 · Nombres divertidos para los jugadores

Para mejorar la experiencia, en lugar de «Jugador 1», «Jugador 2»… cada jugador recibe al azar un nombre de animal sabio con su emoji. En `Player.swift`:

```swift
static let funNames = [
    "🦉 Búho Sabelotodo",
    "🐙 Pulpo Pensador",
    "🦊 Zorro Listillo",
    "🐢 Tortuga Erudita",
    "🦄 Unicornio Curioso",
    "🐧 Pingüino Preguntón"
]

/// Crea los jugadores de una partida nueva con nombres aleatorios sin repetir.
static func randomPlayers(count: Int) -> [Player] {
    return funNames.shuffled().prefix(count).map { name in
        Player(name: name)
    }
}
```

- `PlayersViewController` crea los jugadores con `Player.randomPlayers(count: playersCount)`.
- El máximo de jugadores es `Player.funNames.count`, así que siempre hay un nombre distinto para cada uno.
- El emoji forma parte del nombre, así que aparece en toda la interfaz sin tocar nada más: la barra de turno, las alertas, «Continuar partida» y la pantalla de victoria.
- Como el nombre se guarda con el jugador, se conserva al guardar y continuar la partida.

### Paso 13 · Tiempo máximo de la partida

Para que las partidas no se alarguen, en **Nueva partida** se puede elegir una duración máxima: Sin límite, 10, 15, 20, 30, 45 o 60 minutos.

**Selector de duración.** Es un botón desplegable (`UIButton` con `menu`, `showsMenuAsPrimaryAction` y `changesSelectionAsPrimaryAction`) que se construye a partir de las opciones:

```swift
static let durationOptions: [Int?] = [nil, 10, 15, 20, 30, 45, 60]

let actions = PlayersViewController.durationOptions.map { minutes in
    UIAction(title: durationTitle(minutes), state: minutes == selectedDuration ? .on : .off) { [weak self] _ in
        self?.selectedDuration = minutes
    }
}
durationButton.menu = UIMenu(children: actions)
```

**Cuenta atrás.** `GameViewController` guarda `timeLimit` y `remainingSeconds`, en segundos (`nil` = sin límite), y muestra arriba un reloj «⏱ M:SS» que se pone en rojo en el último minuto. El reloj es una tarea asíncrona que descuenta un segundo cada vez, sin `Timer` ni Combine:

```swift
timerTask = Task { [weak self] in
    while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled, let self else { return }
        self.timerTick()
    }
}
```

- Empieza en `viewWillAppear` y se para en `viewWillDisappear`. Así el reloj no corre mientras la partida está guardada ni en la pantalla final.
- Al guardar, `SavedGame` incluye `timeLimit` y `remainingSeconds`, y al continuar se sigue desde el tiempo que quedaba.

**Fin por tiempo.** Cuando el reloj llega a 0:00:

- Si hay una pregunta sin responder o una alerta abierta, se espera a que se cierre. Así nadie pierde la respuesta porque se acabe el tiempo mientras lee. Ya no se puede guardar ni volver a tirar.
- La partida termina con `finishIfTimeIsUp()`: borra la partida guardada y abre la pantalla final.
- **Gana quien tenga más aciertos**. Si empatan, gana quien tenga más quesitos, y si siguen empatados es empate. La clasificación la calcula `Player.ranking(_:)`.
- La pantalla final muestra «⏰ ¡Se acabó el tiempo!» y, por ejemplo, «Gana 🐢 Tortuga Erudita con 3 aciertos».
- «Jugar de nuevo» reinicia la partida con el tiempo completo.

### Paso 14 · Tiempo por pregunta

Para que nadie se quede pensando demasiado, en **Nueva partida** también se puede elegir el tiempo máximo para responder cada pregunta: Sin límite, 30, 45, 60 o 90 segundos. Es otro botón desplegable igual que el de la duración. Los dos tienen el mismo ancho fijo para que las filas queden alineadas.

**Cuenta atrás de la pregunta.** `GameViewController` guarda `questionTimeLimit` y `questionRemainingSeconds`:

- Al tirar el dado empieza la cuenta atrás, que se muestra como «⏳ N s» entre la categoría y la pregunta. En los últimos 10 segundos se pone en rojo.
- Usa la misma tarea asíncrona que el reloj de la partida: en cada segundo, `timerTick()` llama también a `questionTimerTick()`.
- Al responder, el contador desaparece.

**Si se agota el tiempo, cuenta como fallo.** `checkAnswer(_:)` recibe ahora un `Int?`, y `nil` significa que se acabó el tiempo:

```swift
func checkAnswer(_ index: Int?) {
    // ...
    // -1 marca la pregunta como respondida sin resaltar ninguna respuesta en rojo
    selectedAnswer = index ?? -1
    let isCorrect = index.map { question.isCorrect(answer: $0) } ?? false
    // ...
    title = index == nil ? "⏳ ¡Tiempo agotado!" : "Incorrecto 😢"
}
```

- Se registra como fallo en las estadísticas, se marca en verde la respuesta correcta y el turno pasa al siguiente jugador.
- Si hay una alerta abierta (por ejemplo, la de «Salir») cuando llega a 0, el fallo se aplica al cerrarla.
- El tiempo por pregunta se guarda con la partida (`questionTimeLimit` en `SavedGame`) y se mantiene al continuarla.

### Paso 15 · Multijugador en red local

> 📘 Hay un tutorial detallado en [docs/TUTORIAL_MULTIJUGADOR_WIFI.md](docs/TUTORIAL_MULTIJUGADOR_WIFI.md).

Varios dispositivos conectados a la **misma red Wi‑Fi** pueden jugar la misma partida, cada jugador en su móvil. Uno crea la partida y los demás se unen con un **código de 6 cifras** (eran 4 hasta el paso 18). No hace falta servidor ni cuenta.

**Tecnología.** Usamos el framework **Network** de Apple (`NWListener`, `NWBrowser` y `NWConnection`) con Bonjour. No usamos Multipeer Connectivity porque está obsoleto desde Xcode 27.

- **Anfitrión:** `NWListener` acepta conexiones TCP y anuncia el servicio `_playtrivial._tcp` con el nombre `Trivial-<código>`.
- **Invitados:** `NWBrowser` busca ese nombre en la red y se conecta con `NWConnection`.
- **Formato de cada mensaje:** 4 bytes con la longitud (big-endian), seguidos del JSON en UTF‑8.
- **Info.plist:** hay que declarar `NSLocalNetworkUsageDescription` y `NSBonjourServices`.

**El anfitrión manda.** El dispositivo que crea la partida ejecuta toda la lógica: dado, preguntas, turnos, relojes y puntuación. Después de cada cambio envía a todos el estado completo (`GameSnapshot`). Los invitados solo envían sus acciones (`rollDice`, `answer`, `continueTurn`) y pintan el estado que reciben. Así se reaprovecha casi toda la lógica de `GameViewController`.

**Protocolo.** Los mensajes son un JSON con un campo `type` y solo los datos necesarios. Es el mismo formato que usa la versión Android, así que **no se debe cambiar por separado**:

```json
{"type":"hello"}
{"type":"welcome","playerName":"🐙 Pulpo Pensador"}
{"type":"lobby","players":["🦉 Búho Sabelotodo","🐙 Pulpo Pensador"]}
{"type":"answer","index":2}
{"type":"snapshot","snapshot":{"players":[...],"currentPlayerIndex":0,"isTimeUp":false,"isFinished":false}}
```

**Pantallas.**

- En «Nueva partida» hay un botón **«Jugar en red»** que abre la sala (`OnlineViewController`).
- **Crear partida:** muestra el código en grande y la lista de jugadores. «Empezar partida» se activa con 2 o más. Se aplican la duración y el tiempo por pregunta elegidos en «Nueva partida».
- **Unirse:** escribes el código. Si en 15 segundos no se encuentra la partida, sale un aviso.
- **En la partida:**
  - Arriba pone «Tu turno» o «Turno de …», y debajo «Eres …».
  - Solo el jugador con el turno puede tirar y responder. Los demás ven «Esperando a …».
  - Tras responder, el resultado aparece en todos los dispositivos sin alertas, y el jugador pulsa «Continuar».
- **Desconexiones:**
  - Si un invitado se va, se saltan sus turnos.
  - Si se va el anfitrión, los demás reciben «Se ha perdido la conexión con el anfitrión: ha cerrado la partida o ha salido de la app.»
- **Pantalla y segundo plano:**
  - Durante la partida en red la pantalla no se apaga sola (`isIdleTimerDisabled`). Si iOS suspende la app, por ejemplo al bloquear la pantalla o cambiar de app, se cortan sus conexiones.
  - Al empezar la partida, el anfitrión deja de anunciarla (`startGame()` cancela el `NWListener`). Ya no puede entrar nadie más, y así un fallo del anuncio (como `DefunctConnection` al volver de segundo plano) no termina la partida. Las conexiones con los jugadores siguen abiertas.
- Las partidas en red **no se guardan**. Al terminar, el botón de la pantalla final vuelve al inicio.

### Probar el multijugador en red

- **En un solo Mac:** abre dos simuladores distintos y ejecuta la app en los dos. Uno crea la partida y el otro se une con el código.
- **Con dos ordenadores:**
  1. Los dos con el repo en el mismo commit (`git pull`), y con **Xcode 27 y el SDK de iOS 27.2**.
  2. Los dos ordenadores, o sus iPhone, en la **misma red Wi‑Fi**. Las redes de invitados, de empresa o de hotel suelen aislar los dispositivos; una red de casa o el punto de acceso de un móvil van bien.
  3. Con simuladores no hace falta firmar nada.
  4. Para instalar en un iPhone, cada persona elige su equipo en *Signing & Capabilities* y, si hace falta, cambia el *Bundle Identifier*. **No subas esos cambios** al repo.
  5. La primera vez, el iPhone pide permiso para acceder a la **red local**: hay que aceptarlo. Si el Mac anfitrión tiene el cortafuegos activado, puede pedir permiso para aceptar conexiones.

### Paso 16 · No repetir preguntas a un mismo jugador

Para que a nadie le salga dos veces la misma pregunta, `GameViewController` guarda el historial de preguntas de cada jugador:

```swift
// Preguntas que ya le han salido a cada jugador (por nombre), para no repetírselas
var askedQuestions: [String: Set<String>] = [:]
```

Al tirar el dado, `nextQuestion(of:)` elige solo entre las preguntas de la categoría que ese jugador todavía no ha visto. Cuando ya le han salido todas las de esa categoría, se borran de su historial y empieza un ciclo nuevo:

```swift
func nextQuestion(of category: Category) -> Question {
    var asked = askedQuestions[currentPlayer.name] ?? []
    // Si ya le han salido todas las de la categoría, empieza de nuevo con ellas
    let categoryTexts = Set(TrivialRepository.questions(of: category).map { $0.text })
    if categoryTexts.isSubset(of: asked) {
        asked.subtract(categoryTexts)
    }
    let question = TrivialRepository.randomQuestion(of: category, excluding: asked)
    asked.insert(question.text)
    askedQuestions[currentPlayer.name] = asked
    return question
}
```

- `TrivialRepository.randomQuestion(of:excluding:)` recibe las preguntas que hay que evitar.
- El historial se guarda con la partida (`askedQuestions` en `SavedGame`). Es opcional, así que las partidas guardadas antes de este cambio se siguen pudiendo cargar.
- En la partida en red las preguntas las elige el anfitrión, así que funciona igual y no cambia el protocolo.
- Dos jugadores distintos sí pueden recibir la misma pregunta: lo que se evita es que se le repita **al mismo jugador**.

### Paso 17 · Más de 2.000 preguntas de Open Trivia DB

Además de las 42 preguntas propias, la app incluye **2.118 preguntas** de [Open Trivia DB](https://opentdb.com) traducidas al español de España. Son gratuitas, pero solo están en inglés y la API admite una petición cada 5 segundos, así que no se piden durante la partida: se descargan y traducen una vez y van dentro de la app. Así se juega sin conexión y el protocolo de red no cambia.

**Script `scripts/opentdb/opentdb_questions.py`** (Python 3):

| Comando | Qué hace |
|---|---|
| `download` | Descarga las preguntas de opción múltiple de las categorías equivalentes a las nuestras en `data/opentdb_en.json`. |
| `translate` | Las traduce con un lote de la Claude API (necesita `pip install anthropic` y credenciales de la Claude Console). |
| `merge` | Alternativa a `translate`: junta traducciones hechas por partes en `data/chunks/es_XX.json`. |
| `export` | Genera `data/questions.json` a partir de las preguntas revisadas: desordena las respuestas y quita las repetidas o las que ya están entre las propias, porque el historial del paso 16 distingue las preguntas por su texto. |

La traducción deja en `data/questions_es_review.json` cada pregunta con su original en inglés y un campo `keep`. Se han descartado 65 preguntas que no funcionan en español (juegos de palabras, siglas inglesas), con datos que pueden estar desactualizados o con respuestas erróneas en el original. Para quitar o corregir una pregunta, se edita ese fichero y se vuelve a ejecutar `export`.

| Nuestra categoría | Categorías de Open Trivia DB | Preguntas |
|---|---|---|
| Geografía | Geography | 305 |
| Arte y Literatura | Art, Books | 155 |
| Historia | History | 349 |
| Entretenimiento | Film, Music, Television | 857 |
| Ciencias y Naturaleza | Science & Nature, Animals | 298 |
| Deportes y Pasatiempos | Sports | 154 |

**En la app.** `export` genera el JSON con el mismo formato que `Question`, así que se copia a `Data/opentdb_questions.json` y se lee con `JSONDecoder`:

```swift
static let questions: [Question] = localQuestions + openTriviaQuestions()
```

El JSON ocupa 389 KB (unos 113 KB comprimido dentro de la app). La app de Android usa exactamente el mismo fichero.

**Licencia.** Las preguntas de Open Trivia DB tienen licencia [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/): se pueden usar, también comercialmente, citando la fuente, y las traducciones se comparten con la misma licencia. Por eso la pantalla de inicio muestra «Incluye preguntas de Open Trivia DB (opentdb.com), con licencia CC BY-SA 4.0».

### Paso 18 · Partidas por internet con Firebase

Para jugar sin compartir Wi‑Fi, la sala de espera tiene un selector **En esta Wi‑Fi / Por internet**. Por internet, los mensajes son los mismos (`NetworkMessage`, en JSON) y el anfitrión sigue llevando la partida; solo cambia el canal: en vez de una conexión TCP directa, pasan por **Firebase Realtime Database** (plan gratuito Spark). No hay servidor propio.

- `GameSession`: protocolo con lo que usan las pantallas. Lo cumplen `OnlineSession` (Wi‑Fi) e `InternetSession` (internet).
- Cada dispositivo entra con un **usuario anónimo** de Firebase Auth (se borran solos a los 30 días).
- Esquema, igual en iOS y Android:

| Ruta | Quién escribe | Para qué |
|---|---|---|
| `rooms/<código>/hostUid` | anfitrión | crea la sala; si el código ya existe, las reglas lo rechazan y se prueba otro |
| `rooms/<código>/broadcast` | anfitrión | último `lobby` o `snapshot` en JSON (cada uno sustituye al anterior) |
| `rooms/<código>/members/<uid>` | invitado (`joinedAt`) y anfitrión (`name` o `reason`) | entrar en la sala y saber el nombre asignado o por qué no puede entrar |
| `rooms/<código>/inbox/<id>` | invitado | sus acciones (`rollDice`, `answer`, `continueTurn`); el anfitrión las borra al leerlas |

- Con `onDisconnect`, si el anfitrión pierde la conexión Firebase borra la sala y los demás reciben el aviso; si se va un invitado, se borra su entrada.
- Los códigos pasan de 4 a **6 cifras** en los dos modos: por internet, 10.000 códigos eran pocos.
- **Seguridad.** Las reglas (`firebase/database.rules.json`, publicadas en la consola) exigen usuario, no dejan listar salas, solo el anfitrión cambia su sala, cada invitado solo crea o borra su entrada y solo escribe en el buzón si el anfitrión lo ha aceptado. `GoogleService-Info.plist` va en el repo: su clave de API identifica el proyecto, no es un secreto; lo que protege los datos son las reglas.
- El SDK se añade con Swift Package Manager (`firebase-ios-sdk`: FirebaseCore, FirebaseAuth y FirebaseDatabase) y se arranca con `FirebaseApp.configure()` en `AppDelegate`.

---

## Cómo jugar

1. En **Nueva partida**, elige el número de jugadores (de 1 a 6) y, si quieres, una **duración máxima** de la partida (hasta 60 min) y un **tiempo por pregunta** (de 30 a 90 s). Pulsa **Empezar partida**. Cada jugador recibe al azar un nombre divertido, como «🦉 Búho Sabelotodo».
2. El jugador en turno pulsa **Tirar dado** para obtener una categoría y una pregunta.
3. Toca la respuesta que creas correcta. Si hay tiempo por pregunta y se agota, cuenta como fallo.
4. Si aciertas, ganas el quesito de esa categoría (si no lo tenías ya) y **vuelves a tirar**. Si fallas, el turno pasa al siguiente jugador.
5. El primero en conseguir los **6 quesitos** gana la partida. Si se acaba el tiempo antes, gana quien tenga **más aciertos**.
6. En la pantalla final verás cuántas preguntas ha acertado y fallado cada jugador en cada categoría.
7. Para jugar cada uno en su móvil, pulsa **Jugar en red** y elige **En esta Wi‑Fi** o **Por internet**: uno crea la partida y los demás se unen con su código de 6 cifras.
8. Con **Salir** puedes abandonar la partida, guardándola para continuarla más tarde (incluso después de cerrar la app) o sin guardar.

### Más preguntas con The Trivia API (estudio previo)

[The Trivia API](https://the-trivia-api.com/docs/) es una API REST de preguntas que podría ampliar el banco local de 42 preguntas. Lo revisamos el 21-12-2026 y esto es lo que hay que saber antes de usarla:

- **Qué ofrece:** unas 15.500 preguntas aprobadas en 10 categorías (`geography`, `arts_and_literature`, `history`, `film_and_tv`, `music`, `science`, `sport_and_leisure`, `society_and_culture`, `food_and_drink`, `general_knowledge`), tres dificultades, etiquetas temáticas y campos extra como `hint` y `explanation`.
- **Petición:** `GET https://the-trivia-api.com/v2/questions?limit=50&categories=history&difficulties=easy`. Límites: 50 preguntas por petición y 20 peticiones cada 5 s por IP sin clave (100 con clave).
- **Formato de cada pregunta:** `question.text`, `correctAnswer` e `incorrectAnswers` (3). Basta barajar las 4 respuestas y guardar el índice de la correcta para construir nuestro modelo `Question`.
- **Idioma:** sin clave solo hay preguntas en **inglés**. Las preguntas en **español** (`language=es`) requieren una clave de API con el plan de pago «Complete» (el precio se consulta en su panel). La documentación no aclara si las traducciones son automáticas o revisadas: hay que probar la calidad antes de pagar.
- **Licencia:** Creative Commons BY-NC 4.0. Gratis para uso no comercial con atribución; el uso comercial requiere suscripción.

**Cómo encajaría en la app:**

| Nuestra categoría | Categorías de la API |
|---|---|
| Geografía | `geography` |
| Arte y Literatura | `arts_and_literature` |
| Historia | `history` |
| Entretenimiento | `film_and_tv` + `music` |
| Ciencias y Naturaleza | `science` |
| Deportes y Pasatiempos | `sport_and_leisure` |

- Al empezar la partida se descargarían hasta 50 preguntas por categoría y se guardarían en caché; sin conexión se usaría el banco local.
- En la **partida en red** solo el anfitrión necesita internet: ya envía el texto completo de cada pregunta en el snapshot, así que el protocolo iOS–Android no cambia.
- El historial de preguntas por jugador (paso 16) sigue valiendo, porque compara por texto. El endpoint de sesiones de la API no hace falta.
- La clave de API iría fuera del repo (`local.properties` en Android, `xcconfig` en iOS) y habría que añadir la atribución a The Trivia API en la app.

## Próximos pasos

- Revisar a mano las preguntas traducidas (sobre todo las muy centradas en Estados Unidos) y equilibrar las categorías: Entretenimiento tiene muchas más que Arte y Literatura o Deportes.
- Guardar un histórico de partidas.
- Guardar automáticamente después de cada respuesta.
- Permitir escribir el nombre de cada jugador.
- Jugar en red por internet (por ejemplo, con Game Center y códigos de grupo), no solo en la misma Wi‑Fi.
