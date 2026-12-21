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
│   └── TrivialRepository.swift   // Banco de preguntas y funciones aleatorias
├── ViewControllers/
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

## Cómo jugar

1. Pulsa **Tirar dado** para obtener una categoría y una pregunta.
2. Toca la respuesta que creas correcta.
3. Si aciertas, ganas el quesito de esa categoría (si no lo tenías ya).
4. Consigue los **6 quesitos** para ganar la partida.
5. En la pantalla final verás cuántas preguntas has acertado y fallado en cada categoría.

## Próximos pasos

- Evitar que se repitan preguntas ya respondidas.
- Guardar un histórico de partidas.
