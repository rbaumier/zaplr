# Scripts

## Font Subset Generation

### `generate-font-subsets.sh`

Génère automatiquement les subsets de la police Geist Mono en extrayant tous les caractères uniques utilisés dans `index.html`.

**Usage:**
```bash
bun run font:subset
```

**Ce que fait le script:**
1. 🔍 Extrait tous les caractères uniques de `index.html`
2. 📥 Télécharge le package `geist` depuis npm
3. ✂️ Crée deux subsets optimisés:
   - `geist-mono-400-subset.woff2` (Regular)
   - `geist-mono-600-subset.woff2` (SemiBold)
4. 🧹 Nettoie les fichiers temporaires

**Quand l'utiliser:**
- Après avoir ajouté du nouveau contenu avec des caractères spéciaux
- Si des caractères ne s'affichent pas correctement (fallback font)
- Pour optimiser la taille des polices en supprimant les caractères inutilisés

**Prérequis:**
- Python 3 avec `fonttools` installé: `pip3 install fonttools`
- npm ou bun

**Taille des subsets:**
- ~7 KB par fichier (vs ~70 KB pour la police complète)
- Réduction de ~90% de la taille
