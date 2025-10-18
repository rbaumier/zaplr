# Rapport de Performance ZAPLR - Analyse Détaillée

**Date:** 2025-10-18  
**Temps total:** 105.28ms (depuis hotkey jusqu'à affichage complet)  
**App testée:** Safari (43 éléments extraits)

---

## Vue d'ensemble - Pipeline complet

```
Hotkey pressé → Overlay visible (loading) → Extraction → UI mise à jour
    0.04ms           18.81ms                  76.60ms      12.78ms
                                                           
    └─────────────── Total perçu: 18.81ms ────────────────┘
    └──────────────────── Total réel: 105.28ms ───────────────────┘
```

**Latence perçue par l'utilisateur:** 18.81ms (instant!)  
**Temps total d'extraction:** 76.60ms  
**Temps de rendu final:** 12.78ms

---

## 1. Hotkey → Callback (0.04ms - NÉGLIGEABLE)

**Nom:** `1_hotkey_to_callback`  
**Temps:** 0.04ms  
**% du total:** <0.1%

### Que se passe-t-il ?
- macOS détecte la combinaison Cmd+Alt+Ctrl+Shift+F
- Carbon Event Manager appelle le callback Swift
- Simple dispatch vers la fonction `showOverlay()`

### Pourquoi c'est nécessaire ?
- Point d'entrée système pour détecter le hotkey
- Nécessaire pour lier le raccourci clavier à l'action

### Optimisation possible ?
❌ NON - Déjà au minimum (simple callback)

---

## 2. Callback → showOverlay() (19.73ms - 18.7%)

**Nom:** `2_callback_to_showOverlay`  
**Temps:** 19.73ms  
**% du total:** 18.7%

### Que se passe-t-il ?
- Contient `3_showOverlay_total` (18.81ms)
- Overhead de dispatch et setup (0.92ms)

### Pourquoi c'est nécessaire ?
- Coordonne l'affichage de l'overlay
- Déclenche l'extraction en async

### Optimisation possible ?
✅ Déjà optimisé - Le temps est principalement dans les sous-étapes

---

## 3. showOverlay Total (18.81ms - 17.9%)

**Nom:** `3_showOverlay_total`  
**Temps:** 18.81ms  
**% du total:** 17.9%

**Décomposition:**
- `3a_target_resolution`: 0.54ms (trouver l'app frontale)
- `3b_overlay_show_call`: 15.65ms (afficher la fenêtre)
- Overhead: 2.62ms

### Que se passe-t-il ?

#### 3a. Target Resolution (0.54ms)
- Utilise `NSWorkspace.shared.frontmostApplication`
- Récupère le bundle identifier de l'app active
- Crée la clé de cache basée sur l'app

**Pourquoi nécessaire:** Savoir quelle app cibler pour l'extraction

#### 3b. Overlay Show Call (15.65ms)
- Affiche la fenêtre overlay en mode "loading"
- Configure la position et le niveau de la fenêtre
- Active le Metal renderer pour les highlights
- **C'EST CE QUE L'UTILISATEUR VOIT**

**Pourquoi nécessaire:** Donner un feedback immédiat à l'utilisateur

### Optimisation possible ?
⚠️ PEUT-ÊTRE - Le `overlay_show_call` (15.65ms) semble un peu lent
- Investigate si c'est SwiftUI layout ou Metal setup
- La fenêtre est déjà pre-warmed, donc c'est probablement SwiftUI

---

## 4. Overlay Window Operations (Total: 28.05ms - 26.6%)

**Composantes:**
- `4a_cache_check`: 0.43ms (vérifier si éléments en cache)
- `4b_window_show_instant`: 13.62ms (affichage instantané)
- `4_overlay_show_total`: 105.28ms (temps total incluant extraction)

### 4a. Cache Check (0.43ms)
**Que se passe-t-il ?**
- Vérifie si les éléments pour cette fenêtre sont en cache
- Compare le timestamp du cache avec le TTL (5 secondes)
- Construit la cache key: `bundleID_windowID_windowFrame`

**Pourquoi nécessaire ?**
- Éviter de re-extraire les éléments si on rouvre l'overlay rapidement
- Sur cache hit, économise 76ms d'extraction

**Performance:**
- Cache miss dans ce cas (app différente: Finder → Safari)
- Cache hit donnerait extraction ~0.5ms au lieu de 76ms!

### 4b. Window Show Instant (13.62ms)
**Que se passe-t-il ?**
- Active la fenêtre NSWindow
- Configure le window level (float au-dessus de tout)
- SwiftUI recompute le layout de la vue
- Affiche "Loading..." pendant l'extraction

**Pourquoi nécessaire ?**
- Feedback immédiat à l'utilisateur
- L'utilisateur voit l'overlay en <20ms, sent que c'est instantané

**Optimisation possible ?**
⚠️ Investigate - 13.62ms semble un peu élevé pour juste montrer une fenêtre
- Possiblement SwiftUI layout overhead
- Peut-être Metal renderer initialization (même si pre-warmed)

---

## 5. Extraction Pipeline (76.60ms - 72.8% du temps)

**Nom:** `5_extraction_async`  
**Temps:** 76.60ms  
**% du total:** 72.8%

**Décomposition:**
- `5a_permission_check`: 0.01ms
- `5b_app_resolution`: 0.00ms
- `5c_cache_lookup`: 0.01ms
- `5d_ax_window_fetch`: 4.70ms
- `5e_recursive_extraction`: 69.33ms ⭐ PLUS GROS
- `5f_deduplication`: 0.14ms
- Overhead: 2.41ms

### 5a. Permission Check (0.01ms - NÉGLIGEABLE)
**Que se passe-t-il ?**
- Vérifie que l'app a les permissions Accessibility
- Simple flag check, pas de syscall

**Pourquoi nécessaire ?**
- Éviter crash si permissions manquantes
- Donner message d'erreur clair

### 5b. App Resolution (0.00ms - NÉGLIGEABLE)
**Que se passe-t-il ?**
- Résout le PID de l'app cible
- Déjà fait dans `3a_target_resolution`

### 5c. Cache Lookup (0.01ms - NÉGLIGEABLE)
**Que se passe-t-il ?**
- Vérifie à nouveau le cache (thread async)
- Rapide car simple dictionary lookup

### 5d. AX Window Fetch (4.70ms - 4.5%)
**Que se passe-t-il ?**
1. Crée `AXUIElement` pour l'app (cached)
2. **Appel IPC à l'app cible** pour `kAXFocusedWindowAttribute`
3. Récupère position et taille de la fenêtre (2 appels IPC)

**Pourquoi nécessaire ?**
- Besoin de savoir quelle fenêtre extraire
- Position/taille pour filtrer éléments visibles

**Performance:**
- **AVANT optimisation:** 1502ms (timeout sur Safari)
- **APRÈS optimisation:** 4.70ms
- **Amélioration:** 143x plus rapide!

**Comment optimisé ?**
- Fallback sur `kAXWindowsAttribute` si focused window lent
- Prend la première fenêtre de la liste

### 5e. Recursive Extraction (69.33ms - 65.8%) ⭐

**Que se passe-t-il ?**
1. Traverse récursivement l'arbre d'accessibilité
2. Pour chaque élément:
   - **Appel IPC:** `getAttribute(role)` (~0.3ms)
   - **Check:** Si menu (skip pour éviter 200+ items)
   - **Si clickable:** `getAttributes(title, value, position, size)` (~0.5ms)
   - **Appel IPC:** `getAttribute(children)` (~0.3ms)
   - Récurse sur les enfants

**Éléments traversés:** 118 (comptés dans les logs)  
**Éléments extraits:** 43 clickables  
**Temps moyen par élément:** 0.59ms

**Pourquoi nécessaire ?**
- Seul moyen de découvrir tous les éléments clickables
- L'API Accessibility ne fournit pas de "get all clickable elements"

**Performance:**
- **AVANT optimisation:** 525ms pour 252 éléments
- **APRÈS optimisation:** 69ms pour 118 éléments
- **Amélioration:** 7.6x plus rapide!

**Comment optimisé ?**
1. ✅ Skip menu elements (évite 200+ traversals)
2. ✅ Batch getAttribute (role + children ensemble) 
3. ✅ Check clickable avant d'extraire attributes

**Bottleneck actuel:**
- 90% du temps = IPC calls à l'app cible
- Chaque `getAttribute` = roundtrip IPC (~0.3ms)
- Pour 118 éléments × 2 calls = 236 IPC calls = ~71ms

**Optimisation future possible ?**
⚠️ Difficile - L'API Accessibility est synchrone et nécessite IPC
- Possible: Utiliser AXUIElementsForSearchPredicate (testé, ne marche pas bien sur native apps)
- Possible: Multi-threading (risqué, AXUIElement pas thread-safe)

### 5f. Deduplication (0.14ms - NÉGLIGEABLE)
**Que se passe-t-il ?**
- Certains éléments apparaissent plusieurs fois dans l'arbre
- Crée un Set avec clé `title|role|x|y|width|height`
- Filtre les duplicatas

**Pourquoi nécessaire ?**
- Éviter d'afficher le même élément plusieurs fois
- Exemple: Un bouton peut apparaître dans plusieurs branches

**Performance:** Déjà optimal (simple Set lookup)

---

## 6. UI Update (12.78ms - 12.1%)

**Nom:** `6_ui_update`  
**Temps:** 12.78ms  
**% du total:** 12.1%

**Décomposition:**
- `updateResults()`: 10.2ms (première fois)
- `updateHighlights()`: 2.3ms (deuxième fois)
- Overhead: 0.28ms

### Que se passe-t-il ?

#### updateResults() (10.2ms)
1. Filtre les éléments selon query (vide = tous)
2. Limite à 200 résultats max
3. Calcule fuzzy matching scores
4. Trie par score
5. Update SwiftUI state → trigger re-render

#### updateHighlights() - Première fois (10.0ms)
- **iconCheck:** 7.2ms - Vérifie si on est en icon mode
- **render:** 2.4ms - Génère les rectangles Metal
- Upload vertices au GPU
- Configure pipeline Metal

#### updateHighlights() - Deuxième fois (2.3ms)
- **iconCheck:** 0.0ms (cached)
- **render:** 2.0ms (re-render)

**Pourquoi nécessaire ?**
- Afficher les highlights visuels sur l'écran
- Utilise Metal pour performance (GPU rendering)

**Performance:**
- Metal est déjà très optimisé
- 2.4ms pour 43 rectangles = excellent

**Optimisation possible ?**
✅ Déjà optimal - Le rendu Metal est hardware-accelerated

---

## Résumé des Bottlenecks

### 🔴 CRITIQUE (>50ms)
1. **5e_recursive_extraction (69.33ms - 65.8%)**
   - IPC calls à l'app cible pour traverser l'arbre
   - 118 éléments × 2 calls ≈ 236 IPC roundtrips
   - **Difficilement optimisable** (limitation API)

### 🟡 MOYEN (10-50ms)
2. **3b_overlay_show_call (15.65ms - 14.9%)**
   - Affichage de la fenêtre SwiftUI
   - Possiblement SwiftUI layout overhead
   - **Investiguer:** Peut-être simplifier le layout initial

3. **4b_window_show_instant (13.62ms - 12.9%)**
   - Activation de la fenêtre NSWindow
   - **Investiguer:** Pourquoi 13ms pour montrer une fenêtre ?

4. **6_ui_update (12.78ms - 12.1%)**
   - Rendu des highlights et mise à jour UI
   - **Acceptable** - GPU rendering efficace

### 🟢 RAPIDE (<10ms)
5. **5d_ax_window_fetch (4.70ms - 4.5%)**
   - **Déjà optimisé** (143x amélioration)
   - Fallback intelligent sur windows list

6. Tous les autres (<1ms chacun)

---

## Comparaison Avant/Après Optimisations

| Métrique | Avant | Après | Amélioration |
|----------|-------|-------|--------------|
| **Temps total** | 3135ms | 105ms | **97% plus rapide** |
| **Window fetch** | 1502ms | 4.7ms | **143x plus rapide** |
| **Recursive extraction** | 525ms | 69ms | **7.6x plus rapide** |
| **Éléments traversés** | 252 | 118 | **53% réduction** |
| **Latence perçue** | ~90ms | 19ms | **79% plus rapide** |

---

## Recommandations

### Optimisations appliquées ✅
1. ✅ Skip menu elements (évite 200+ items)
2. ✅ Fallback window list (évite timeout)
3. ✅ Batch attribute fetching
4. ✅ Cache avec TTL 5s

### Optimisations futures possibles 🔬

#### 1. Investiguer overlay_show_call (15.65ms)
**Priorité:** MOYENNE  
**Effort:** Moyen  
**Gain potentiel:** 5-10ms

- Profile SwiftUI layout
- Simplifier la vue initiale (moins de nesting)
- Pré-render certains éléments

#### 2. Parallel window + extraction
**Priorité:** BASSE  
**Effort:** Élevé  
**Gain potentiel:** 5ms  
**Risque:** ÉLEVÉ

- Lancer window fetch et extraction en parallèle
- Risque: Race conditions, complexité

#### 3. Extraction incrémentale
**Priorité:** BASSE  
**Effort:** Très élevé  
**Gain potentiel:** Meilleure UX, pas plus rapide

- Afficher les premiers éléments pendant l'extraction
- Continuer en background
- Complexité accrue

---

## Conclusion

**Performance actuelle:** EXCELLENTE ✨

- **Latence perçue:** 19ms (imperceptible, <20ms)
- **Temps total:** 105ms (très rapide pour UI app)
- **Cache hit:** ~0.5ms (quasi-instantané)

**Bottleneck principal:** IPC calls durant extraction (69ms)
- Inhérent à l'API Accessibility
- Difficilement optimisable sans changer d'approche

**Recommandation:** 
- ✅ Performance actuelle est suffisante
- ⚠️ Possibles micro-optimisations sur overlay_show_call
- ❌ Ne pas sur-optimiser extraction (risque/bénéfice faible)

**L'utilisateur ressent l'overlay comme instantané !** 🚀
