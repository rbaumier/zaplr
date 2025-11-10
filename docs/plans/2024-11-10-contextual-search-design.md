# Design: Recherche Contextuelle Parent-Enfant

## Contexte
Zaplr est une application macOS d'accessibilité qui permet de naviguer et cliquer sur n'importe quel élément d'interface via recherche fuzzy et raccourcis clavier.

## Problème
Actuellement, quand on cherche "comments" sur une page avec plusieurs articles (ex: HackerNews), tous les liens "XX comments" matchent. Impossible de cibler facilement les commentaires d'un article spécifique.

## Solution
Permettre une recherche contextuelle avec espace comme séparateur : `"zombies comments"` trouve d'abord "zombies", puis cherche "comments" proche de cet élément parent.

## Architecture

### SearchContext (nouveau module Rust)
```rust
struct SearchContext {
    segments: Vec<SearchSegment>,
    all_elements: Vec<UIElement>,
}

struct SearchSegment {
    query: String,
    focused_element: Option<UIElement>,
    focused_index: usize,
}
```

### Flux de recherche
1. **Sans espace** : `"zombies"` → FuzzyMatcher classique (inchangé)
2. **Avec espace(s)** : `"zombies comments"` →
   - FuzzyMatcher sur "zombies"
   - Verrouiller l'élément focus comme parent
   - FuzzyMatcher sur "comments" + scoring par proximité du parent
   - Multi-niveaux supportés : `"list zombies comments reply"`

### Calcul de proximité
```rust
score_final = 0.5 * score_fuzzy +
              0.3 * (1.0 / (1.0 + distance_pixels/100)) +
              0.2 * (1.0 / (1.0 + distance_arbre))
```

### Interface FFI
```rust
search_with_context(
    query: String,
    elements: Vec<UIElement>,
    focused_indices: Vec<usize>
) -> SearchResults
```

### Changements UI minimaux
- Parent highlight rouge
- Enfants candidats en vert
- Flèche rouge parent→enfant (réutiliser DrawingUtils existant)
- Raccourcis Cmd+1-5 actifs sur enfants quand contextuel

### Transitions d'état
- Tape espace → mode contextuel, verrouille parent
- Continue taper → filtre enfants
- Backspace efface texte enfant puis espace → retour niveau précédent
- Nouvel espace → ajoute niveau supplémentaire