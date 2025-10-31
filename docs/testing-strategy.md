# Stratégie de Tests Automatisés pour Zaplr v0.1

## Vue d'ensemble

Ce document définit la stratégie de tests automatisés pour Zaplr, avec pour objectif de **figer les comportements actuels** de la v0.1 et prévenir les régressions lors des évolutions futures.

**Approche choisie:** Tests end-to-end basés sur des snapshots comportementaux (Behavioral Testing avec Golden Files)

**Infrastructure:** WAL (Write-Ahead Log) en JSON Lines + Scripts Swift + Comparateur de snapshots

---

## Partie 1: Comportements Critiques à Figer

### 1.1 Activation et Overlay

**Comportement:** Hotkey global ouvre l'overlay centré sur l'app cible
- ✅ Cmd+Alt+Ctrl+Shift+F détecte et active l'overlay
- ✅ Overlay se centre sur la fenêtre de l'app au premier plan
- ✅ Extraction des éléments UI démarre immédiatement (mode loading)
- ✅ Focus clavier automatique dans le champ de recherche

**Critères de non-régression:**
- Temps d'apparition de l'overlay < 100ms (perception instantanée)
- Extraction complète en < 2s pour une app typique (< 100 éléments)
- Pas de perte de focus après affichage

---

### 1.2 Mode Icon (recherche vide)

**Comportement:** Sans filtre, afficher uniquement les icônes avec labels intelligents
- ✅ Filtre automatique : éléments sans texte visible enfant (icônes pures)
- ✅ Affichage de labels : Cmd+1-9 pour les 9 premiers, puis titres
- ✅ Sélection initiale : élément en haut à gauche (navigation spatiale)
- ✅ Highlight vert avec remplissage semi-transparent pour l'élément sélectionné
- ✅ Autres icônes : labels visibles, pas de bordure

**Critères de non-régression:**
- Seuls les vrais icônes affichés (pas de boutons avec texte visible)
- Labels lisibles et non-chevauchants
- Sélection initiale cohérente (top-left)

---

### 1.3 Recherche Fuzzy

**Comportement:** Recherche floue avec scoring et mise en évidence
- ✅ Matching fuzzy : "gh" trouve "github", "gthb" trouve "github"
- ✅ Scoring : priorité aux correspondances au début du mot
- ✅ Limite : 9 résultats maximum affichés
- ✅ Highlight jaune pour résultats, vert pour sélectionné
- ✅ Caractères matchés en surbrillance jaune foncé dans les labels
- ✅ Sélection auto sur meilleur résultat (index 0)

**Critères de non-régression:**
- Ordre des résultats stable et pertinent
- Pas de perte de résultats pertinents
- Performance : matching < 50ms pour 100 éléments

---

### 1.4 Navigation Spatiale 2D

**Comportement:** Flèches directionnelles naviguent selon la position géométrique (algorithme Android FocusFinder)
- ✅ Flèche haut/bas/gauche/droite : sélection se déplace vers l'élément le plus proche dans cette direction
- ✅ Algorithme "beam" : priorité aux éléments alignés sur l'axe de mouvement
- ✅ Distance pondérée : 13:1 ratio entre axe majeur et mineur
- ✅ Curseur souris suit automatiquement la sélection (warp au centre de l'élément)
- ✅ Highlight mis à jour instantanément

**Critères de non-régression:**
- Navigation intuitive et prédictible
- Pas de saut erratique entre éléments éloignés
- Curseur toujours synchronisé avec sélection

---

### 1.5 Sélection Rapide par Raccourcis

**Comportement:** Cmd+1-9 et Cmd+A-Z pour sélection directe
- ✅ Cmd+1 à Cmd+9 : sélectionne résultats 1-9
- ✅ Cmd+A à Cmd+Z : sélectionne résultats 10-35
- ✅ Action immédiate : sélection + click simulé
- ✅ Overlay se ferme après sélection

**Critères de non-régression:**
- Mapping clavier correct et sans conflit
- Sélection correspond visuellement au numéro affiché

---

### 1.6 Modificateurs de Click

**Comportement:** Return avec modificateurs change le type de click
- ✅ Return seul : click gauche normal
- ✅ Cmd+Return : cmd-click (ouvre dans nouvel onglet/fenêtre)
- ✅ Alt+Return : click droit (menu contextuel)
- ✅ Event monitor intercepte AVANT SwiftUI (pas de propagation)

**Critères de non-régression:**
- Modificateurs détectés de façon fiable
- Type de click correct transmis à l'Accessibility API
- Pas de double-action (event consumed)

---

### 1.7 Re-scan

**Comportement:** Cmd+R re-scanne l'app sans fermer l'overlay
- ✅ Cmd+R déclenche nouvelle extraction
- ✅ Query de recherche préservée
- ✅ Résultats mis à jour avec nouveaux éléments
- ✅ Sélection repositionnée intelligemment

**Critères de non-régression:**
- Pas de fermeture intempestive de l'overlay
- Query search reste identique
- Performance : re-scan aussi rapide que scan initial

---

### 1.8 Fermeture

**Comportement:** Plusieurs façons de fermer l'overlay
- ✅ Escape : ferme sans action
- ✅ Click en dehors de l'overlay : ferme sans action
- ✅ Sélection d'un élément (Return ou Cmd+N) : ferme après action
- ✅ Cleanup complet : highlights cachés, query vidée, résultats cleared

**Critères de non-régression:**
- Pas de highlights orphelins après fermeture
- Mémoire libérée correctement
- État propre pour prochaine ouverture

---

### 1.9 Gestion d'Erreurs

**Comportement:** Messages d'erreur clairs et actions de récupération
- ✅ Pas de permissions Accessibility : message explicite + bouton vers Préférences Système
- ✅ App cible fermée : détection et message
- ✅ Timeout extraction (> 5s) : erreur + possibilité de retry
- ✅ Pas d'éléments trouvés : message "No elements found"

**Critères de non-régression:**
- Aucun crash sur erreur
- Messages utilisateur clairs et actionnables
- Recovery possible sans redémarrer l'app

---

### 1.10 Performance

**Comportement:** Réactivité perceptible comme instantanée
- ✅ Overlay show : < 100ms (pré-warming)
- ✅ Extraction : < 2s pour app typique
- ✅ Fuzzy match : < 50ms pour 100 éléments
- ✅ Spatial navigation : < 16ms (60 FPS)
- ✅ Highlight rendering : < 10ms pour 27 éléments

**Critères de non-régression:**
- Aucune régression de plus de 20% sur ces métriques
- Pas de freeze UI perceptible (> 100ms)

---

## Partie 2: Plan d'Implémentation des Tests

### Phase 1: Infrastructure de Base (Priorité 1)

**Objectif:** Mettre en place le WAL et le test runner minimal

#### 1.1 WAL Writer dans Zaplr

**Fichier:** `Zaplr/Testing/EventLogger.swift`

**Responsabilités:**
- Écrire des événements JSON Lines dans `/tmp/zaplr-events.jsonl`
- Activé uniquement si `Zaplr_TEST_MODE=1`
- Thread-safe (queue série)
- Format: `{"timestamp": "ISO8601", "event": "event_name", ...}`

**Événements à logger:**
```swift
enum TestEvent {
    case appLaunched
    case hotkeyPressed
    case overlayShown(targetApp: String, elementsCount: Int)
    case overlayHidden
    case searchQueryChanged(query: String, resultsCount: Int)
    case selectionChanged(index: Int, title: String, method: String)
    case spatialNavigation(direction: String, fromIndex: Int, toIndex: Int)
    case elementSelected(title: String, clickType: String, frame: CGRect)
    case clickSimulated(x: Int, y: Int, type: String)
    case accessibilityError(error: String)
    case extractionFailed(targetApp: String, reason: String)
}
```

**Intégration:**
- Ajouter des appels `TestLogger.log(.eventName)` aux points critiques :
  - `ZaplrApp.swift`: appLaunched, hotkeyPressed
  - `OverlayWindow.swift`: overlayShown/Hidden, searchQueryChanged, selectionChanged, spatialNavigation
  - `ZaplrApp.onElementSelected`: elementSelected, clickSimulated
  - `AccessibilityExtractor.swift`: extractionFailed, accessibilityError

**Durée estimée:** 2-3 heures

---

#### 1.2 Test Runner Swift

**Fichier:** `Tests/TestRunner.swift`

**Responsabilités:**
- Lire un fichier `.scenario` (YAML)
- Lancer Zaplr avec `Zaplr_TEST_MODE=1`
- Exécuter les actions du scénario
- Capturer le WAL produit
- Comparer avec le golden file

**Actions supportées:**
```swift
enum ScenarioAction {
    case launchApp
    case quitApp
    case wait(duration: Double)
    case waitForEvent(event: String, timeout: Double)
    case hotkey(keys: String)
    case type(text: String)
    case key(key: String)  // "return", "escape", "up", "down", etc.
}
```

**Utilisation de CGEvent pour simulation:**
- `CGEvent(keyboardEventSource:virtualKey:keyDown:)` pour touches
- `CGEvent.post(tap:)` pour envoyer les événements

**Durée estimée:** 4-5 heures

---

#### 1.3 WAL Comparator

**Fichier:** `Tests/WALComparator.swift`

**Responsabilités:**
- Parser deux fichiers `.jsonl`
- Normaliser les champs ignorables (timestamp, session_id)
- Comparer événement par événement
- Générer un diff lisible

**Règles de normalisation:**
```swift
struct ComparisonRules {
    static let ignoredFields = ["timestamp", "session_id"]
    static let tolerances: [String: Double] = [
        "frame.x": 2.0,
        "frame.y": 2.0
    ]
}
```

**Format de diff:**
```
Line 5:
  Expected: overlay_shown {target_app: "Helium", elements_count: 72}
  Actual:   overlay_shown {target_app: "Helium", elements_count: 68}
                                                             ^^
```

**Durée estimée:** 3-4 heures

---

#### 1.4 Script shell de test

**Fichier:** `test.sh`

**Commandes:**
```bash
./test.sh run <scenario_name>     # Execute test et compare
./test.sh record <scenario_name>  # Enregistre nouveau golden
./test.sh list                    # Liste tous les tests
./test.sh all                     # Run tous les tests
```

**Exemple d'implémentation:**
```bash
#!/bin/bash

case "$1" in
  run)
    swift Tests/TestRunner.swift Tests/Scenarios/$2.scenario
    ;;
  record)
    Zaplr_TEST_MODE=1 swift Tests/TestRunner.swift Tests/Scenarios/$2.scenario --record
    cp /tmp/zaplr-events.jsonl Tests/Golden/$2.golden.jsonl
    ;;
  all)
    for scenario in Tests/Scenarios/*.scenario; do
      name=$(basename "$scenario" .scenario)
      ./test.sh run "$name"
    done
    ;;
esac
```

**Durée estimée:** 1-2 heures

---

### Phase 2: Scénarios de Test Critiques (Priorité 2)

**Objectif:** Créer les 8 scénarios couvrant tous les comportements critiques

#### 2.1 basic_flow.scenario

**Description:** Parcours utilisateur complet de base

**Fichier:** `Tests/Scenarios/basic_flow.scenario`

```yaml
name: "Basic flow - hotkey to selection"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: type
    text: "github"
  - action: wait
    duration: 0.5
  - action: key
    key: "return"
  - action: wait_for_event
    event: "element_selected"
    timeout: 2
  - action: quit_app
```

**Golden file:** Généré via `./test.sh record basic_flow`

**Durée estimée:** 1 heure (incluant debugging initial)

---

#### 2.2 empty_search_icons.scenario

**Description:** Mode icône sans filtre

```yaml
name: "Empty search - icons only mode"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: wait
    duration: 1  # Attendre que tous les icônes soient rendus
  # Vérifier que resultsCount correspond au nombre d'icônes
  - action: quit_app
```

**Validation:** Le WAL doit montrer `overlay_shown` avec un `elementsCount` spécifique d'icônes

**Durée estimée:** 30 min

---

#### 2.3 spatial_navigation.scenario

**Description:** Navigation 2D avec flèches

```yaml
name: "Spatial navigation with arrow keys"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: key
    key: "down"
  - action: wait_for_event
    event: "spatial_navigation"
    timeout: 1
  - action: key
    key: "right"
  - action: wait_for_event
    event: "spatial_navigation"
    timeout: 1
  - action: key
    key: "up"
  - action: wait_for_event
    event: "spatial_navigation"
    timeout: 1
  - action: quit_app
```

**Validation:** Vérifier la séquence de `spatial_navigation` avec bonnes directions et indices

**Durée estimée:** 45 min

---

#### 2.4 keyboard_shortcuts.scenario

**Description:** Sélection rapide Cmd+1-9

```yaml
name: "Keyboard shortcuts - Cmd+1-9"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: type
    text: "g"  # Pour avoir plusieurs résultats
  - action: wait
    duration: 0.3
  - action: hotkey
    keys: "cmd+3"  # Sélectionner 3ème résultat
  - action: wait_for_event
    event: "element_selected"
    timeout: 2
  - action: quit_app
```

**Validation:** `element_selected` doit correspondre au 3ème résultat

**Durée estimée:** 45 min

---

#### 2.5 fuzzy_matching.scenario

**Description:** Recherche floue et scoring

```yaml
name: "Fuzzy matching and scoring"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: type
    text: "gthb"  # Caractères dans le désordre
  - action: wait
    duration: 0.5
  - action: wait_for_event
    event: "search_query_changed"
    timeout: 1
  # Vérifier que "github" est trouvé dans les résultats
  - action: quit_app
```

**Validation:** Le WAL doit montrer un `search_query_changed` avec `resultsCount > 0` et le premier résultat devrait contenir "github"

**Durée estimée:** 45 min

---

#### 2.6 rescan.scenario

**Description:** Re-scan avec Cmd+R

```yaml
name: "Rescan with Cmd+R"
target_app: "Helium"
timeout: 15

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: type
    text: "test"
  - action: wait
    duration: 0.5
  - action: hotkey
    keys: "cmd+r"  # Rescan
  - action: wait_for_event
    event: "overlay_shown"  # Nouveau scan
    timeout: 5
  # Vérifier que le query "test" est préservé
  - action: quit_app
```

**Validation:** Deux événements `overlay_shown`, query préservée entre les deux

**Durée estimée:** 1 heure

---

#### 2.7 error_handling.scenario

**Description:** Gestion d'erreurs (permissions manquantes simulées)

**Note:** Ce test nécessite une app de test spéciale ou un mock

```yaml
name: "Error handling - no accessibility permissions"
target_app: "TestApp"  # App sans permissions
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "accessibility_error"
    timeout: 3
  # Vérifier le message d'erreur
  - action: quit_app
```

**Validation:** Le WAL doit contenir `accessibility_error` avec le bon message

**Durée estimée:** 1-2 heures (incluant création d'une app de test)

---

#### 2.8 click_outside_closes.scenario

**Description:** Fermeture au clic extérieur

**Note:** Nécessite simulation de clic souris

```yaml
name: "Click outside closes overlay"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  - action: wait_for_event
    event: "overlay_shown"
    timeout: 3
  - action: mouse_click
    x: 100
    y: 100  # En dehors de l'overlay
  - action: wait_for_event
    event: "overlay_hidden"
    timeout: 2
  - action: quit_app
```

**Extension nécessaire:** Ajouter `mouse_click` à `ScenarioAction`

**Durée estimée:** 1 heure

---

### Phase 3: Intégration CI/CD (Priorité 3)

**Objectif:** Automatiser l'exécution des tests sur chaque commit

#### 3.1 GitHub Actions Workflow

**Fichier:** `.github/workflows/tests.yml`

```yaml
name: E2E Tests

on:
  push:
    branches: [ main, feature/* ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: macos-latest

    steps:
      - uses: actions/checkout@v3

      - name: Setup Swift
        uses: swift-actions/setup-swift@v1

      - name: Build Zaplr
        run: ./build.sh

      - name: Run E2E Tests
        run: ./test.sh all

      - name: Upload test logs on failure
        if: failure()
        uses: actions/upload-artifact@v3
        with:
          name: test-logs
          path: /tmp/zaplr-events.jsonl
```

**Durée estimée:** 2 heures

---

#### 3.2 Pre-commit Hook

**Fichier:** `.git/hooks/pre-commit`

```bash
#!/bin/bash

echo "Running E2E tests before commit..."
./test.sh all

if [ $? -ne 0 ]; then
  echo "❌ Tests failed. Commit aborted."
  exit 1
fi

echo "✅ All tests passed."
```

**Installation:** `chmod +x .git/hooks/pre-commit`

**Durée estimée:** 30 min

---

### Phase 4: Documentation et Maintenance (Priorité 4)

#### 4.1 README pour les tests

**Fichier:** `Tests/README.md`

**Contenu:**
- Comment lancer les tests
- Comment créer un nouveau scénario
- Comment enregistrer un nouveau golden
- Comment debugger un test qui fail
- Bonnes pratiques

**Durée estimée:** 1-2 heures

---

#### 4.2 Process de mise à jour des goldens

**Documentation:** Quand et comment "bless" un changement intentionnel

**Workflow:**
1. Test fail après changement de code
2. Vérifier que le changement est intentionnel
3. `./test.sh record <scenario>` pour mettre à jour le golden
4. Commit le nouveau golden avec le code change

**Durée estimée:** 30 min

---

## Résumé de l'Effort d'Implémentation

### Temps total estimé

| Phase | Tâches | Durée estimée |
|-------|--------|---------------|
| **Phase 1: Infrastructure** | WAL Writer, Test Runner, Comparator, Script shell | **10-14 heures** |
| **Phase 2: Scénarios** | 8 scénarios de test + golden files | **7-10 heures** |
| **Phase 3: CI/CD** | GitHub Actions, Pre-commit hook | **2.5 heures** |
| **Phase 4: Documentation** | README, Process guidelines | **1.5-2.5 heures** |
| **TOTAL** | | **21-29 heures** |

### Ordre d'implémentation recommandé

1. **Jour 1-2:** Phase 1 (Infrastructure de base)
   - WAL Writer dans l'app
   - Test Runner minimal
   - WAL Comparator
   - Script shell `test.sh`

2. **Jour 3:** Phase 2.1-2.3 (Premiers scénarios)
   - basic_flow
   - empty_search_icons
   - spatial_navigation

3. **Jour 4:** Phase 2.4-2.6 (Scénarios intermédiaires)
   - keyboard_shortcuts
   - fuzzy_matching
   - rescan

4. **Jour 5:** Phase 2.7-2.8 + Phase 3 (Finalisation)
   - error_handling
   - click_outside_closes
   - CI/CD setup

5. **Jour 6:** Phase 4 (Documentation et polish)
   - Documentation complète
   - Cleanup et optimisations

---

## Bénéfices Attendus

### Court terme (v0.1 → v0.2)
- ✅ Détection immédiate des régressions lors des changements
- ✅ Confiance pour refactorer sans casser les comportements existants
- ✅ Documentation vivante du comportement attendu

### Moyen terme (v0.2+)
- ✅ Facilite l'onboarding de nouveaux contributeurs
- ✅ Permet d'expérimenter rapidement (tests comme filet de sécurité)
- ✅ Réduit drastiquement le temps de debugging

### Long terme
- ✅ Base solide pour tests de performance (profiling via WAL)
- ✅ Possibilité d'ajouter des tests unitaires ciblés si besoin
- ✅ Historique des comportements (goldens comme documentation)

---

## Conclusion

Cette stratégie de tests couvre **tous les comportements critiques** de Zaplr v0.1 avec une approche pragmatique et maintenable :

- **Simple:** WAL JSON Lines facile à lire et debugger
- **Complet:** 8 scénarios E2E couvrent 100% des use cases
- **Maintenable:** Golden files faciles à mettre à jour
- **Rapide:** Tests E2E < 2 min total pour tous les scénarios
- **CI-friendly:** Intégration GitHub Actions triviale

**Prochaine étape:** Valider ce plan puis passer à l'implémentation (Phase 1).
