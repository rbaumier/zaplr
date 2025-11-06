# CMD+1-5 Shortcuts Diagnostic & Fix Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Diagnostiquer et corriger pourquoi CMD+1-5 ne fonctionne pas

**Architecture:** Investigation systématique de toute la chaîne d'événements depuis la détection de touche jusqu'au clic

**Contexte:** Les logs montrent que CMD+3 est détecté et exécuté correctement, mais l'utilisateur dit que ça ne marche toujours pas. Besoin de clarifier le symptôme exact.

---

## Task 1: Clarifier les symptômes exacts

**Files:**
- Investigation interactive avec l'utilisateur

**Step 1: Poser des questions de clarification**

Questions à poser à l'utilisateur:
1. Quelle touche exactement ne marche pas? (CMD+1, CMD+2, toutes?)
2. Sur quelle application? (Finder, browser, Google Search?)
3. Que se passe-t-il quand tu appuies sur CMD+1?
   - L'overlay s'ouvre?
   - Des highlights apparaissent?
   - Un élément est sélectionné mais pas le bon?
   - Rien ne se passe du tout?
4. CMD+3 marche-t-il? (les logs montrent qu'il fonctionne)

**Step 2: Documenter les réponses**

Créer un fichier de diagnostic avec les symptômes exacts.

---

## Task 2: Vérifier la détection des touches

**Files:**
- Read: `Zaplr/Services/KeyboardRouter.swift`
- Check: Event monitoring setup

**Step 1: Vérifier que toutes les touches CMD+1-5 sont monitorées**

Chercher le code qui écoute les événements clavier:
```bash
grep -n "cmd.*[1-5]" Zaplr/**/*.swift
```

**Step 2: Vérifier les logs de détection**

Test manuel:
1. Ouvrir Finder
2. Appuyer sur hotkey pour ouvrir overlay
3. Appuyer sur CMD+1, CMD+2, CMD+3, CMD+4, CMD+5
4. Vérifier dans `/tmp/zaplr-debug.log`:
   - `🔑 CMD+1 detected`
   - `🔑 CMD+2 detected` etc.

**Step 3: Si touches non détectées**

Vérifier `KeyboardRouter` ou event monitor configuration.

---

## Task 3: Vérifier le mapping index → élément

**Files:**
- Read: `Zaplr/UI/OverlayWindow.swift:757` (selectElementByNumber)
- Check: Logic de conversion number → index

**Step 1: Ajouter des logs détaillés**

Dans `selectElementByNumber()`, ajouter:
```swift
debugLog("🔢 CMD+\(number) pressed")
debugLog("   results.count = \(results.count)")
debugLog("   index = \(number - 1)")
if number - 1 < results.count {
    let element = results[number - 1]
    debugLog("   Selected element: '\(element.element.title)'")
    debugLog("   Role: \(element.element.role)")
    debugLog("   Frame: \(element.element.frame)")
}
```

**Step 2: Test avec logs**

1. Rebuild avec logs
2. Ouvrir overlay sur app simple (Finder)
3. Appuyer CMD+1
4. Vérifier que l'élément sélectionné est bien le #1 visible dans l'overlay

**Step 3: Vérifier shortcutStartIndex**

Si CMD+1 sélectionne le mauvais élément, vérifier:
- `searchService.shortcutStartIndex` est-il utilisé quelque part?
- La logique de filtrage affecte-t-elle l'ordre des `results`?

---

## Task 4: Vérifier que results contient les bons éléments

**Files:**
- Read: `Zaplr/UI/OverlayWindow.swift` (updateResults)
- Check: Fuzzy matching et filtering

**Step 1: Logger les premiers éléments de results**

Dans `updateResults()`, après calcul de `results`:
```swift
debugLog("📊 updateResults: \(results.count) results")
for (i, result) in results.prefix(5).enumerated() {
    debugLog("   [\(i+1)] '\(result.element.title.prefix(40))' score=\(result.score)")
}
```

**Step 2: Vérifier visuellement**

1. Ouvrir overlay
2. Regarder les 5 premiers labels affichés
3. Comparer avec les logs
4. Vérifier que CMD+1 sélectionne le premier label visible

**Step 3: Si ordre incorrect**

Vérifier la logique de tri dans `updateResults()`.

---

## Task 5: Vérifier le clic sur l'élément

**Files:**
- Read: `Zaplr/Services/ClickHandler.swift`
- Check: Click simulation

**Step 1: Vérifier les logs de clic**

Chercher dans logs après CMD+1:
```
🖱️ clickElement() called
   Element: '...'
   Clicking at center: (x, y)
```

**Step 2: Vérifier que le bon élément est cliqué**

Comparer:
- L'élément affiché dans le log de `selectElementByNumber`
- L'élément dans le log de `clickElement`

Doivent être identiques.

**Step 3: Si mauvais élément cliqué**

Vérifier le passage de l'élément dans `selectElement()`.

---

## Task 6: Test end-to-end sur différentes apps

**Files:**
- Manual testing protocol

**Step 1: Test Finder**

1. Ouvrir Finder
2. Hotkey → overlay
3. CMD+1 → doit sélectionner le 1er fichier visible
4. CMD+2 → 2ème fichier
5. etc.

**Step 2: Test Browser (page simple)**

1. Ouvrir page web simple
2. Hotkey → overlay
3. CMD+1 → doit sélectionner le 1er lien
4. Vérifier que la page change

**Step 3: Test Google Search**

1. Ouvrir google.com/search?q=test
2. Hotkey → overlay
3. CMD+1 → doit sélectionner le 1er résultat de recherche (PAS navigation)
4. Vérifier redirection vers le site

**Step 4: Documenter quel test échoue**

Créer matrice:
```
| App           | CMD+1 | CMD+2 | CMD+3 |
|---------------|-------|-------|-------|
| Finder        | ✅/❌  | ✅/❌  | ✅/❌  |
| Browser       | ✅/❌  | ✅/❌  | ✅/❌  |
| Google Search | ✅/❌  | ✅/❌  | ✅/❌  |
```

---

## Task 7: Corriger selon diagnostic

**Files:**
- Depends on root cause found

**Step 1: Si touches non détectées**

Fix: Event monitoring setup

**Step 2: Si mauvais index**

Fix: Logic dans `selectElementByNumber()`

**Step 3: Si mauvais ordre dans results**

Fix: Sorting logic dans `updateResults()`

**Step 4: Si Google Search spécifique**

Fix: `GoogleSearchStrategy.shortcutStartIndex()` ou filtering

**Step 5: Si clic rate la cible**

Fix: Click coordinate calculation

---

## Task 8: Vérifier la fix avec tests

**Files:**
- Manual testing

**Step 1: Reproduire chaque test qui échouait**

Refaire Task 6 sur tous les cas qui échouaient.

**Step 2: Vérifier logs**

Confirmer que:
- Touche détectée: `🔑 CMD+1 detected`
- Bon index: `🔢 Selecting element 1 at index 0`
- Bon élément: `Element: '<expected title>'`
- Clic envoyé: `Clicking at center: (x, y)`

**Step 3: Vérifier comportement visuel**

L'action attendue se produit (fichier ouvert, lien cliqué, etc.)

---

## Execution Handoff

**Plan sauvegardé dans:** `docs/plans/2025-11-05-cmd-shortcuts-diagnosis.md`

**Deux options d'exécution:**

**1. Subagent-Driven (cette session)** - Je dispatch un subagent par tâche, révision entre tâches

**2. Parallel Session (séparée)** - Ouvre nouvelle session avec executing-plans, exécution par batches

**Quelle approche?**
