# Système de Rendu des Highlights - État Actuel

## Vue d'ensemble

Le système de highlights utilise 2 composants principaux:
- **HighlightCoordinator**: Décide quand faire un rendu complet vs update granulaire
- **HighlightRenderer**: Gère le rendu Metal et les layers CALayer

## Architecture

```
OverlayWindow (état: results, selectedIndex)
    ↓
HighlightCoordinator.update()
    ↓
    ├─→ Full Render (si results changent)
    │   └─→ createHighlights() → renderer.show()
    │
    └─→ Granular Update (si seulement selectedIndex change)
        └─→ renderer.updateSelectionStyle()
```

## Flux de Rendu Initial (Opt+I)

### 1. OverlayWindow détecte Opt+I
```swift
toggleInputFilterMode() {
    filterMode = .input
    highlightCoordinator.hide()
    searchService.allElements = []

    if searchService.switchToFilterMode(.input) {
        updateResults()  // Cache hit
    } else {
        rescan()  // Cache miss
    }
}
```

### 2. updateResults() crée les SearchResult
```swift
updateResults() {
    results = searchService.search(query: searchQuery, limit: 9)

    if searchQuery.isEmpty && filterMode == .all {
        // Navigation spatiale (top-left)
        selectedIndex = findNextElementIndex(...)
    } else {
        // Input mode OU recherche active → index 0
        selectedIndex = 0
    }

    // $selectedIndex publisher → updateSelection()
}
```

### 3. updateSelection() appelle HighlightCoordinator
```swift
updateSelection(to newIndex: Int) {
    highlightCoordinator.moveCursorToElement(results[newIndex].element)

    highlightCoordinator.update(
        results: results,
        selectedIndex: selectedIndex,
        shortcutStartIndex: searchService.shortcutStartIndex,
        targetScreen: targetScreen
    )
}
```

### 4. HighlightCoordinator.update() - Décision
```swift
func update(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
    let resultsChanged = !results.elementsEqual(currentResults) { ... }
    let selectionChanged = selectedIndex != currentSelectedIndex
    let shortcutIndexChanged = shortcutStartIndex != currentShortcutStartIndex

    if resultsChanged || shortcutIndexChanged || !isShowing {
        // FULL RENDER
        let highlights = createHighlights(results: results, selectedIndex: selectedIndex, shortcutStartIndex: shortcutStartIndex)
        renderer.show(highlights: highlights, targetScreen: targetScreen)

        // Update state
        currentResults = results
        currentSelectedIndex = selectedIndex
        currentShortcutStartIndex = shortcutStartIndex
        isShowing = true
    } else if selectionChanged {
        // GRANULAR UPDATE
        renderer.updateSelectionStyle(selectedIndex: selectedIndex)
        currentSelectedIndex = selectedIndex
    }
}
```

### 5. createHighlights() - Génération des Highlight structs
```swift
private func createHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int) -> [Highlight] {
    var highlights: [Highlight] = []

    for (index, result) in results.enumerated() {
        let isSelected = index == selectedIndex
        let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

        // Keyboard shortcuts (⌘1 to ⌘5) start from shortcutStartIndex
        let label: String
        if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
            let shortcutNumber = index - shortcutStartIndex + 1
            label = "\(truncatedTitle) ⌘\(shortcutNumber)"
        } else {
            label = truncatedTitle
        }

        highlights.append(Highlight(
            frame: result.element.frame,
            red: style.red,           // GREEN si isSelected, YELLOW sinon
            green: style.green,
            blue: style.blue,
            alpha: 0.9,
            lineWidth: style.lineWidth, // 3.0 si isSelected, 1.5 sinon
            connectionStart: .zero,
            connectionEnd: .zero,
            label: label,
            fillAlpha: style.fillAlpha  // 0.5 si isSelected, 0.0 sinon
        ))
    }

    return highlights
}
```

### 6. HighlightRenderer.show() - Setup complet
```swift
func show(highlights: [Highlight], targetScreen: NSScreen?) {
    self.highlights = highlights

    // Clean up old layers
    for hlLayers in highlightLayers {
        hlLayers.textLayer?.removeFromSuperlayer()
        hlLayers.arrowLayer?.removeFromSuperlayer()
    }
    highlightLayers.removeAll()
    currentSelectedIndex = 0  // ⚠️ RESET!

    // Create label layers (CATextLayer) for each highlight
    for highlight in highlights {
        if let label = highlight.label {
            let textLayer = createLabelLayer(text: label, for: highlight, ...)
            highlightLayers.append((textLayer: textLayer, arrowLayer: nil))
        }
    }

    // Show window
    highlightWindow?.setFrame(screenFrame, display: true)
    highlightWindow?.orderFront(nil)

    // Trigger Metal redraw
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

### 7. Metal drawHighlights() - Rendu GPU (60fps)
```swift
private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
    for (index, highlight) in highlights.enumerated() {
        // Draw fill if selected
        if highlight.fillAlpha > 0.0 {
            drawRect(highlight.frame,
                    red: highlight.red,
                    green: highlight.green,
                    blue: highlight.blue,
                    alpha: highlight.fillAlpha,
                    lineWidth: 0.0,
                    filled: true, ...)
        }

        // Draw border
        drawRect(highlight.frame,
                red: highlight.red,
                green: highlight.green,
                blue: highlight.blue,
                alpha: highlight.alpha,
                lineWidth: highlight.lineWidth,
                filled: false, ...)
    }
}
```

## Flux de Navigation (Flèche bas/haut)

### 1. OverlayWindow détecte KeyDown
```swift
handleKeyDown(event: NSEvent) {
    case .down:
        moveSelection(direction: .down)
}
```

### 2. moveSelection() change selectedIndex
```swift
func moveSelection(direction: NavigationDirection) {
    let elements = results.map { $0.element }
    if let newIndex = findNextElementIndex(from: elements, currentIndex: selectedIndex, in: direction) {
        selectedIndex = newIndex  // Trigger $selectedIndex publisher
    }
}
```

### 3. $selectedIndex publisher → updateSelection()
```swift
.onChange(of: selectedIndex) { oldValue, newValue in
    updateSelection(to: newValue)
}

func updateSelection(to newIndex: Int) {
    highlightCoordinator.moveCursorToElement(results[newIndex].element)
    highlightCoordinator.update(
        results: results,
        selectedIndex: selectedIndex,
        shortcutStartIndex: searchService.shortcutStartIndex,
        targetScreen: targetScreen
    )
}
```

### 4. HighlightCoordinator.update() - Décision
```swift
// results n'ont pas changé, shortcutStartIndex n'a pas changé
// → selectionChanged = true
→ renderer.updateSelectionStyle(selectedIndex: selectedIndex)
```

### 5. HighlightRenderer.updateSelectionStyle() - Update granulaire
```swift
func updateSelectionStyle(selectedIndex: Int) {
    let oldIndex = currentSelectedIndex
    currentSelectedIndex = selectedIndex  // ⚠️ Update state

    // Update ONLY text label colors for oldIndex and newIndex
    for index in [oldIndex, selectedIndex] {
        let isSelected = index == selectedIndex
        let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

        if let textLayer = highlightLayers[index].textLayer {
            textLayer.backgroundColor = CGColor(
                red: style.red,
                green: style.green,
                blue: style.blue,
                alpha: 0.8
            )
        }
    }

    // ⚠️ PROBLÈME: Trigger Metal redraw mais highlights[] n'a pas été mis à jour!
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

### 6. Metal drawHighlights() - Redraw avec ANCIEN state
```swift
// ⚠️ PROBLÈME: highlights[] contient toujours les anciennes couleurs!
// Le struct Highlight n'a pas été mis à jour par updateSelectionStyle()

for (index, highlight) in highlights.enumerated() {
    // highlight.red/green/blue/fillAlpha/lineWidth sont IMMUTABLES
    // → Ils contiennent les valeurs du rendu initial!

    if highlight.fillAlpha > 0.0 {  // Toujours 0.5 pour l'ancien selectedIndex!
        drawRect(..., red: highlight.red, ...)  // Toujours GREEN pour l'ancien!
    }

    drawRect(..., red: highlight.red, ...)  // Bordure avec ancienne couleur!
}
```

## Problèmes Identifiés

### 🐛 Problème #1: Double bordure au rendu initial (Opt+I)
**Symptôme**: Éléments Cmd3 et Cmd4 ont bordure verte + jaune dès Opt+I

**Cause possible**:
- highlights[] contient des éléments en double?
- drawHighlights() appelé plusieurs fois avec des states différents?
- Blending/accumulation dans Metal?

**À investiguer**:
- Vérifier si `results` contient des SearchResult dupliqués
- Vérifier si `createHighlights()` génère des doublons
- Vérifier si Metal fait plusieurs passes de rendu

### 🐛 Problème #2: updateSelectionStyle() ne fonctionne pas
**Symptôme**: Ancien élément sélectionné garde bordure verte après navigation

**Cause ROOT**:
```swift
// highlights[] = struct avec let (immutable)
struct Highlight {
    let red: CGFloat      // ⚠️ Immutable!
    let green: CGFloat
    let blue: CGFloat
    let fillAlpha: CGFloat
    let lineWidth: CGFloat
}

// updateSelectionStyle() ne met à jour QUE les textLayer (labels)
// Mais drawHighlights() utilise highlight.red/green/blue qui sont IMMUTABLES!
```

**Solution possible**:
1. Changer `let` → `var` dans Highlight struct
2. updateSelectionStyle() doit mettre à jour highlights[oldIndex] et highlights[newIndex]

### 🐛 Problème #3: currentSelectedIndex réinitialisé à 0 dans show()
**Code**:
```swift
func show(highlights: [Highlight], targetScreen: NSScreen?) {
    highlightLayers.removeAll()
    currentSelectedIndex = 0  // ⚠️ PERTE D'INFO!
}
```

**Impact**: Si show() est appelé avec selectedIndex=2, mais currentSelectedIndex est reset à 0, incohérence.

## Recommandations

### Architecture souhaitée (selon user)

```
1. RENDU INITIAL:
   État (results[], selectedIndex, shortcutStartIndex)
   → Génération COMPLÈTE des highlights avec couleurs correctes
   → Rendu Metal

2. UPDATE GRANULAIRE (navigation):
   Changement de selectedIndex
   → Mutation des highlights[oldIndex] et highlights[newIndex]
   → Redraw Metal avec nouveaux highlights
```

### Changements requis

1. **Highlights mutables**:
   - `var red/green/blue/fillAlpha/lineWidth` au lieu de `let`

2. **updateSelectionStyle() doit muter highlights[]**:
   ```swift
   highlights[oldIndex].red = style.red
   highlights[oldIndex].fillAlpha = 0.0
   highlights[newIndex].red = style.red
   highlights[newIndex].fillAlpha = 0.5
   ```

3. **Supprimer currentSelectedIndex de HighlightRenderer**:
   - Source de vérité = highlights[] uniquement
   - Pas besoin de tracker l'index séparément

4. **Debug double-bordure**:
   - Vérifier si highlights[] contient des doublons
   - Instrumenter drawRect() pour voir combien de fois chaque frame est dessiné
