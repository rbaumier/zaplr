# FFI Memory Leak - Problème Détaillé

**Date**: 2025-11-04
**Contexte**: Interface FFI Rust-Swift pour l'extraction d'éléments d'accessibilité
**Impact**: ~2 MB/jour de mémoire leakée de façon permanente

## Architecture

### Stack
```
Swift (Zaplr app)
    ↓ FFI calls
Rust (libzaplr_ax.dylib) - chargé UNE FOIS au démarrage, reste en mémoire
```

### Flux de données actuel

1. Swift appelle `zaplr_extract_elements(pid, windowId)`
2. Rust extrait les éléments UI et retourne un pointeur `*mut ExtractionResult`
3. Swift lit les données depuis ce pointeur
4. Swift appelle `zaplr_free_result()` pour cleanup
5. **Le problème est dans les étapes 2-4**

## Le Code Problématique

### Rust : Conversion vers FFI (lib.rs:117-133)

```rust
// Convert to C types
// Leak strings to keep them valid for Swift across FFI boundary
let c_elements: Vec<UIElementC> = elements.into_iter().map(|e| {
    // Box::leak() converts owned String to 'static &str
    // This intentionally leaks memory but keeps strings valid
    let title_str = Box::leak(e.title.into_boxed_str());
    let role_str = Box::leak(e.role.into_boxed_str());

    UIElementC {
        title_ptr: title_str.as_ptr(),
        title_len: title_str.len(),
        role_ptr: role_str.as_ptr(),
        role_len: role_str.len(),
        frame_x: e.frame_x,
        frame_y: e.frame_y,
        frame_width: e.frame_width,
        frame_height: e.frame_height,
    }
}).collect();
```

**Ce que fait `Box::leak()`** :
- Prend ownership d'une String
- La place sur le heap
- **Abandonne complètement l'ownership** - Rust ne peut plus la libérer
- Retourne un pointeur `&'static str` (= "cette mémoire vit pour toujours")

### Swift : Lecture des données (RustBridge.swift:134-157)

```swift
// Convert C elements to Swift
let elements = UnsafeBufferPointer(start: result.elements, count: result.count)
let uiElements = elements.map { elementC in
    // Swift COPIE les strings depuis la mémoire Rust
    let title = String(
        bytes: UnsafeBufferPointer(start: elementC.titlePtr, count: elementC.titleLen),
        encoding: .utf8
    ) ?? ""

    let role = String(
        bytes: UnsafeBufferPointer(start: elementC.rolePtr, count: elementC.roleLen),
        encoding: .utf8
    ) ?? ""

    let frame = CGRect(
        x: elementC.frameX,
        y: elementC.frameY,
        width: elementC.frameWidth,
        height: elementC.frameHeight
    )

    return UIElement(title: title, role: role, frame: frame, axElement: nil, isFromMainContent: false)
}
```

**Ce que fait Swift** :
- Lit les bytes depuis les pointeurs Rust
- **Copie** les strings dans sa propre mémoire
- Retourne des `UIElement` Swift avec les strings copiées

### Rust : Cleanup (lib.rs:196-220)

```rust
pub extern "C" fn zaplr_free_result(result: *mut ExtractionResult) {
    if result.is_null() {
        return;
    }
    unsafe {
        let result = Box::from_raw(result);

        // Free element array
        // Note: Strings inside elements were leaked with Box::leak() to keep them
        // valid across FFI boundary. We intentionally do NOT free them here.
        if !result.elements.is_null() {
            let _ = Vec::from_raw_parts(result.elements, result.count, result.count);
        }

        // Free error message if present
        if !result.error_message.is_null() {
            let _ = CString::from_raw(result.error_message as *mut c_char);
        }

        // Free error details if present
        if !result.error_details.is_null() {
            let _ = CString::from_raw(result.error_details as *mut c_char);
        }
    }
}
```

**Ce que fait le cleanup** :
- Libère le `Vec<UIElementC>` (la structure contenant les pointeurs)
- Libère les error messages (CString)
- **NE LIBÈRE PAS** les strings title/role (commentaire : "intentionally do NOT free them")

## Le Problème

### Timeline d'un appel

```
T0: Rust alloue strings pour "File" (title) et "AXButton" (role)
    → Heap Rust: [allocated: 4 bytes + 8 bytes = 12 bytes]

T1: Box::leak() abandonne l'ownership
    → Heap Rust: [leaked: 12 bytes - PLUS JAMAIS LIBÉRABLE]

T2: Swift copie "File" et "AXButton" dans sa propre mémoire
    → Heap Swift: [allocated: 12 bytes]
    → Heap Rust: [leaked: 12 bytes - TOUJOURS LÀ]

T3: zaplr_free_result() libère ExtractionResult
    → Heap Swift: [allocated: 12 bytes]
    → Heap Rust: [leaked: 12 bytes - TOUJOURS LÀ]

T4: Swift utilise les strings copiées, puis les libère
    → Heap Swift: [freed]
    → Heap Rust: [leaked: 12 bytes - TOUJOURS LÀ POUR TOUJOURS]
```

### Pourquoi les strings restent

Une fois `Box::leak()` appelé :
- Rust n'a **plus aucun handle** pour récupérer cette mémoire
- C'est comme si on avait fait `malloc()` en C sans jamais faire `free()`
- La seule façon de libérer cette mémoire : **redémarrer l'application**

### Pourquoi c'est inutile

Swift **copie immédiatement** les strings dans son `.map()`.
Donc les strings leakées en Rust sont :
1. Utilisées pendant ~0.001 seconde (le temps de la copie)
2. Puis **plus jamais utilisées**
3. Mais **restent en mémoire pour toujours**

## Impact Mesuré

### Par extraction

**Taille moyenne** :
- title: ~20 caractères
- role: ~10 caractères
- Total: ~30 bytes par élément

**Éléments extraits** :
- Browser (Chrome): ~200 éléments → **6 KB leaked**
- Simple app (Finder): ~40 éléments → **1.2 KB leaked**

### Usage intensif (500 appels/jour)

**Répartition** :
- 300 appels browser × 6 KB = 1.8 MB
- 200 appels simple app × 1.2 KB = 0.24 MB

**Total : ~2 MB/jour de leak permanent**

### Sur une semaine (sans restart)

5 jours × 2 MB = **~10 MB** de mémoire perdue à jamais

## Preuve que c'est un Leak

### Le commentaire dans le code

```rust
// Note: Strings inside elements were leaked with Box::leak() to keep them
// valid across FFI boundary. We intentionally do NOT free them here.
```

Le développeur **savait** qu'il leakait et l'a fait **volontairement**.

### Pourquoi c'était fait comme ça

Raisonnement (incorrect) :
1. "Je dois retourner des pointeurs vers des strings"
2. "Les strings doivent rester valides après le retour de la fonction"
3. "Box::leak() les garde valides pour toujours = sûr !"

**Mais** :
- Swift copie **immédiatement** les strings
- Après la copie, les strings Rust ne servent **plus à rien**
- Donc le leak est **inutile**

## Structures de Données

### UIElementC (struct passée via FFI)

```rust
#[repr(C)]
pub struct UIElementC {
    pub title_ptr: *const u8,      // Pointe vers mémoire leakée
    pub title_len: usize,
    pub role_ptr: *const u8,       // Pointe vers mémoire leakée
    pub role_len: usize,
    pub frame_x: f64,
    pub frame_y: f64,
    pub frame_width: f64,
    pub frame_height: f64,
}
```

### ExtractionResult (wrapper retourné)

```rust
#[repr(C)]
pub struct ExtractionResult {
    pub elements: *mut UIElementC,  // Array de UIElementC
    pub count: usize,
    pub metrics: PerformanceMetrics,
    pub error: ExtractionError,
    pub error_message: *const c_char,
    pub error_severity: ErrorSeverity,
    pub is_recoverable: bool,
    pub error_details: *const c_char,
    // PAS de référence aux strings leakées - on ne peut pas les libérer !
}
```

## Fichiers Concernés

### Rust
- `/Users/rbaumier/www/zaplr/rust-extractor/src/lib.rs`
  - Lignes 104-220 : FFI functions (extract + free)
  - Ligne 120-121 : `Box::leak()` appels
  - Ligne 204-205 : Commentaire expliquant le leak intentionnel

### Swift
- `/Users/rbaumier/www/zaplr/Zaplr/Rust/RustBridge.swift`
  - Lignes 97-163 : Fonction `extract()` qui lit les données
  - Lignes 134-157 : Copie des strings depuis Rust vers Swift

## Question pour une LLM

**Comment fixer ce memory leak FFI Rust-Swift où `Box::leak()` abandonne l'ownership des strings qui sont ensuite copiées par Swift puis jamais libérées ?**

Contraintes :
- Swift doit pouvoir copier les strings (comportement actuel à préserver)
- Pas de changement à l'interface Swift si possible
- Respect des best practices FFI ("who allocates, frees")
- Performances identiques ou meilleures
