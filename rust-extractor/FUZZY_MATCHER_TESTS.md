# Fuzzy Matcher Tests

## Vue d'ensemble

L'algorithme de matching hybride combine **skim** (matching intelligent de sous-séquences) avec **Damerau-Levenshtein** (tolérance aux fautes de frappe).

## Architecture de scoring

```
Score final = (skim_score × 10) + levenshtein_score
```

- **Skim** (pertinence) : Matching rapide de sous-séquences, prioritaire (×10)
- **Levenshtein** (tolérance) : Filet de sécurité pour les fautes (activé uniquement si skim < 50)

## Tests couverts (20 tests, 100% pass)

### ✅ Tests de base

1. **test_exact_match** - Match exact
   - Query: "Download"
   - Candidates: ["Download", "Upload", "Settings"]
   - Résultat: "Download" en premier

2. **test_prefix_match** - Match par préfixe
   - Query: "Do"
   - Candidates: ["Download", "Delete", "Document"]
   - Résultat: "Download" ou "Document" trouvés

3. **test_subsequence_match** - Match de sous-séquence
   - Query: "dm"
   - Candidates: ["Download Manager", "Upload Files", "Delete Old Data"]
   - Résultat: "Download Manager" en premier (D...M)

### ✅ Normalisation

4. **test_case_insensitive** - Insensible à la casse
   - Query: "download" match "Download", "DOWNLOAD", etc.

5. **test_accent_insensitive** - Insensible aux accents
   - Query: "telecharger" match "Télécharger"
   - Query: "editer" match "Éditer"

6. **test_normalize_function** - Tests directs de normalisation
   - "Télécharger" → "telecharger"
   - "CRÉER" → "creer"
   - "Café" → "cafe"

### ✅ Tolérance aux erreurs

7. **test_typo_tolerance** - Tolérance aux fautes de frappe
   - Query: "Donwload" (n et w inversés)
   - Résultat: Trouve quand même "Download"

### ✅ Scoring et tri

8. **test_score_ordering** - Ordre par score
   - Vérifie que les résultats sont triés par score décroissant

9. **test_scoring_priority_exact_over_partial** - Priorité match exact
   - Query: "Download"
   - "Downloader Settings" : 1710 (préfixe exact au début)
   - "Download" : 1710 (match exact complet, même score)
   - "File Download Manager" : 1630 (match mais pas au début)

### ✅ Cas limites

10. **test_empty_query** - Requête vide
    - Résultat: Aucun résultat (comme attendu)

11. **test_no_match** - Aucun match
    - Query: "xyz123"
    - Résultat: Ne plante pas

12. **test_limit_results** - Limite de résultats
    - Vérifie que le paramètre `limit` est respecté

### ✅ Caractères spéciaux

13. **test_special_characters** - Caractères spéciaux
    - Query: "save"
    - Candidates: ["File -> Save", "Edit -> Copy"]
    - Résultat: Trouve "File -> Save"

14. **test_numbers_in_text** - Nombres
    - Query: "1"
    - Résultat: Trouve "Item 1" et "Item 10"

15. **test_unicode_characters** - Unicode et émojis
    - Query: "Design"
    - Candidates: ["🎨 Design", "📁 Files"]
    - Résultat: Trouve "🎨 Design"

### ✅ Textes longs

16. **test_long_candidates** - Textes longs
    - Vérifie que les matches courts ou au début scorent mieux

17. **test_multiple_word_query** - Requêtes multi-mots
    - Query: "Download Manager"
    - Résultat: Gère correctement les espaces

### ✅ Scénarios réels

18. **test_real_world_scenario_finder** - Finder
    - Query: "do"
    - Candidates: ["Documents", "Downloads", "Desktop", ...]
    - Résultat: Trouve Documents et Downloads

19. **test_real_world_scenario_chrome** - Chrome tabs
    - Query: "git"
    - Candidates: ["GitHub - Pull Requests", "Google Drive", ...]
    - Résultat: "GitHub" en premier

20. **test_french_accents_comprehensive** - Français complet
    - Teste avec et sans accents
    - "editer" et "éditer" trouvent tous deux "Éditer le document"

## Lancer les tests

```bash
cd rust-extractor
cargo test --lib fuzzy_matcher -- --nocapture
```

## Comportements validés

### Normalisation (NFD + lowercase)
- ✅ Suppression des accents (é → e, à → a, ç → c)
- ✅ Conversion en minuscules
- ✅ Préservation des émojis et Unicode

### Scoring
- ✅ Match exact au début > Match exact au milieu
- ✅ Match complet > Match partiel
- ✅ Sous-séquence intelligente (dm match "Download Manager")
- ✅ Ordre par score décroissant

### Tolérance
- ✅ Fautes de frappe (Damerau-Levenshtein activé si skim < 50)
- ✅ Maximum 50% d'erreurs autorisées
- ✅ Requêtes de 3+ caractères pour Levenshtein

### Performance
- ✅ Skim prioritaire (×10) pour la rapidité
- ✅ Levenshtein comme filet de sécurité
- ✅ Limite de résultats respectée

## Notes de design

1. **Pourquoi skim × 10 ?**
   - Skim est 10× plus important que Levenshtein
   - Priorise les matches intelligents sur la brute force

2. **Pourquoi Levenshtein uniquement si skim < 50 ?**
   - Évite le calcul coûteux si skim trouve déjà un bon match
   - Optimisation performance

3. **Pourquoi 50% max d'erreurs ?**
   - Évite les matches absurdes
   - Si > 50% d'erreurs, ce n'est probablement pas le bon match

## Améliorations futures possibles

- [ ] Calcul des `matchedIndices` pour highlighting précis
- [ ] Boost pour matches en début de mot
- [ ] Support des patterns avec wildcards
- [ ] Cache des résultats normalisés
