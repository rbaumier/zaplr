# Zaplr Landing Page - Documentation Complète

## Table des Matières
1. [Structure Générale](#structure-générale)
2. [Hero Section](#hero-section)
3. [How It Works Section](#how-it-works-section)
4. [Comparison Section](#comparison-section)
5. [Features Section - Bento Grid](#features-section)
6. [Performance Section](#performance-section)
7. [Pricing Section](#pricing-section)
8. [FAQ Section](#faq-section)
9. [Final CTA Section](#final-cta-section)
10. [Footer](#footer)
11. [Styles et Design System](#styles-et-design-system)

---

## Structure Générale

**Background**: `#0a0a0a` (noir très foncé)
**Text color**: Blanc par défaut
**Font principale**: Satoshi (pour les titres et éléments importants)
**Font secondaire**: Inter (pour le body text)
**Font mono**: JetBrains Mono

---

## Hero Section

### Layout
- **Type**: Full screen (min-h-screen)
- **Structure**: Split en 2 colonnes sur desktop (lg:grid-cols-2)
- **Background**: Animation Hyperspeed 3D (route animée)
- **Overlay**: Gradient noir pour assombrir le fond

### Contenu Gauche

#### Logo Badge
- **Position**: En haut à gauche
- **Style**: Badge arrondi avec backdrop blur
- **Contenu**:
  - Logo Zaplr (32x32px) - `https://i.ibb.co/spHn2DNY/logo-zaplr.png`
  - Texte "Zaplr"
- **Font**: Satoshi, text-sm, font-semibold

#### Titre Principal
- **Text**: "Ditch the mouse"
- **Taille**:
  - Mobile: text-6xl
  - Desktop md: text-7xl
  - Desktop lg: text-8xl
- **Font**: Satoshi, font-bold, tracking-tight, leading-[1.1]
- **Couleur**: Blanc pour "Ditch the"
- **Mot "mouse"**:
  - Gradient orange (from-orange-500 via-orange-400 to-orange-600)
  - Effet glow animé derrière
  - Animation: pulse (scale + opacity)

#### Sous-titre
- **Text**: "Navigate macOS at the **speed of thought** with keyboard-first precision."
- **Taille**: text-2xl
- **Couleur**: text-gray-300
- **"speed of thought"**: font-bold, text-white

#### Feature Pills
Trois badges horizontaux:
1. "Fuzzy Search"
2. "Zero Cognitive Load"
3. "Instant Navigation"

**Style**:
- Background: bg-white/5
- Border: border-white/10
- Text: text-sm, font-medium, text-gray-300
- Forme: rounded-full avec backdrop-blur-sm

#### Boutons CTA

**Bouton Principal** - "Download for macOS":
- **Couleur**: Gradient orange (from-orange-500 to-orange-600)
- **Taille**: px-8 py-4, text-lg
- **Font**: Satoshi, font-semibold
- **Icône**: Download icon (lucide-react, w-5 h-5)
- **Hover**:
  - Gradient change (to orange-600/orange-700)
  - Shadow orange glow
  - Scale 1.05
  - Glow effect (blur-xl) apparaît
- **Action**: Télécharge `/downloads/Zaplr.dmg`

**Bouton Secondaire** - "Buy License →":
- **Style**: Border blanc transparent (border-2 border-white/10)
- **Background**: backdrop-blur-sm
- **Hover**: bg-white/5, scale 1.05
- **Action**: Lien vers Polar.sh

#### Trial Info
- **Text**: "macOS 13.0+ • 15-day free trial • No credit card"
- **Style**: text-sm, text-gray-500
- **Position**: En bas des boutons

### Contenu Droit (Desktop uniquement)

#### Vidéo Démo
- **Source**: `/records/fuzzy.mp4`
- **Style**:
  - Border: border-2 border-white/10
  - Forme: rounded-3xl
  - Shadow: shadow-2xl
- **Overlay**: Gradient de glow (orange en bas, cyan en haut)

#### Floating Elements
Deux blobs animés:
1. **Top-right**: Orange (w-32 h-32, bg-orange-500/20, blur-3xl)
   - Animation: scale + opacity pulse (4s)
2. **Bottom-left**: Cyan (w-40 h-40, bg-cyan-500/20, blur-3xl)
   - Animation: scale + opacity pulse (5s, delay 1s)

---

## How It Works Section

### Header
- **Titre**: "How It Works"
- **Taille**: text-5xl md:text-6xl
- **Font**: Satoshi, font-bold
- **Sous-titre**: "Three steps to keyboard mastery. It's literally that simple."
- **Style sous-titre**: text-xl, text-gray-400, max-w-2xl

### Timeline Verticale

**Ligne centrale**:
- Position: Centre
- Style: w-0.5
- Gradient: from-orange-500 via-cyan-500 to-blue-500
- Opacity: 20%

### Les 3 Étapes

#### Step 1: Press ⌘+K
- **Icon**: Keyboard (lucide-react)
- **Couleur**: Orange
- **Gradient**: from-orange-500 to-orange-600
- **Description**: "Activate Zaplr from anywhere with your custom keyboard shortcut. Works across all macOS applications."

#### Step 2: Type what you want
- **Icon**: Search (lucide-react)
- **Couleur**: Cyan
- **Gradient**: from-cyan-400 to-cyan-600
- **Description**: "Our intelligent fuzzy search instantly finds what you're looking for. No need for perfect spelling or exact matches."

#### Step 3: Hit Enter, done
- **Icon**: Check (lucide-react)
- **Couleur**: Blue
- **Gradient**: from-blue-400 to-blue-600
- **Description**: "That's it. Navigate anywhere without ever touching your mouse. Pure keyboard efficiency."

### Style des Étapes
- **Node central**:
  - Taille: w-20 h-20
  - Forme: rounded-full
  - Gradient selon l'étape
  - Shadow: shadow-2xl
  - Hover: scale 1.2 + rotate 180°
  - Glow animé derrière

- **Carte de contenu**:
  - Badge "STEP X" en haut
  - Titre: text-4xl, font-bold, Satoshi
  - Description: text-lg, text-gray-400

- **Flèche**: ArrowDown animée entre chaque étape (bounce effect)

### Bottom CTA
- **Box**: p-8, rounded-3xl, border, bg-white/5, backdrop-blur-sm
- **Text**: "Most users become productive in **under 5 minutes**"
- **Style**: text-2xl, text-gray-300
- **"under 5 minutes"**: font-bold, text-orange-500

---

## Comparison Section

### Header
- **Titre**: "The difference is night and day"
- **Taille**: text-5xl md:text-6xl
- **Font**: Satoshi, font-bold
- **"night and day"**:
  - Gradient: from-red-500 via-gray-400 to-blue-500
  - text-transparent bg-clip-text
- **Sous-titre**: "See how Zaplr eliminates cognitive load compared to traditional tools"
- **Style**: text-xl, text-gray-400, max-w-2xl

### Split Screen Layout
Grid 2 colonnes sur desktop (lg:grid-cols-2)

#### Côté Gauche - Traditional Tools (RED)

**Background**: bg-gradient-to-br from-red-950/20 to-red-900/10

**Badge**:
- Text: "TRADITIONAL TOOLS"
- Style: uppercase, text-sm, font-bold
- Couleur: text-red-400
- Badge animé: Pulsing dot rouge

**Vidéo**: `/records/cognitive-load.mp4`
- Border: border-2 border-red-500/20
- Overlay: bg-red-500/10 (red tint)

**Titre**: "The Problem"
- text-2xl, font-bold, Satoshi

**3 Issues** (avec emoji 🔴):
1. "Visual scanning breaks concentration" - "Constant searching for labels"
2. "Labels change every time" - "You can't build muscle memory"
3. "Cognitive overhead" - "Slows you down significantly"

**Style des cartes**:
- p-4, rounded-xl
- bg-red-500/5, border border-red-500/10
- Icon: text-2xl (emoji)
- Title: font-semibold, text-gray-300
- Description: text-sm, text-gray-500

**Glow effect**: Red blob blur-3xl à gauche

#### Divider Central - VS

**Badge VS**:
- Taille: w-24 h-24, rounded-full
- Gradient: from-red-500 via-gray-800 to-blue-500
- Text: "VS", text-2xl, font-bold, Satoshi
- Animation: scale + rotate pulse
- Glow animé derrière (red to blue gradient)
- Position: Absolue, centré
- Visible: hidden lg:block

**Ligne verticale**:
- w-px, height 100%
- Gradient: from-transparent via-gray-700 to-transparent
- Position: Centre

#### Côté Droit - Zaplr (BLUE)

**Background**: bg-gradient-to-br from-blue-950/20 to-blue-900/10

**Badge**:
- Text: "Zaplr"
- Style: uppercase, text-sm, font-bold
- Couleur: text-blue-400
- Badge animé: Pulsing dot blue
- Position: ml-auto (aligné à droite)

**Vidéo**: `/records/intuitive.mp4`
- Border: border-2 border-blue-500/20
- Overlay: bg-blue-500/10 (blue tint)

**Titre**: "The Solution"
- text-2xl, font-bold, Satoshi
- text-right

**3 Benefits** (avec emoji 🟢):
1. "Type what you think, instantly" - "Natural fuzzy search"
2. "Zero visual scanning" - "Stay in the flow state"
3. "Pure keyboard efficiency" - "Lightning fast navigation"

**Style des cartes**:
- p-4, rounded-xl
- bg-blue-500/5, border border-blue-500/10
- Icon: text-2xl (emoji)
- Title: font-semibold, text-gray-300
- Description: text-sm, text-gray-500

**Glow effect**: Blue blob blur-3xl à droite

### Bottom CTA

**Container**:
- inline-block, p-8, rounded-3xl
- border, bg-white/5, border-white/10, backdrop-blur-sm

**Text**: "Ready to experience the difference?"
- text-2xl, text-gray-300

**Bouton**: "Try Zaplr Free"
- Style: inline-block relative group
- px-8 py-4, text-lg, font-semibold
- Gradient: from-orange-500 to-orange-600
- rounded-2xl
- Icône: Download (w-5 h-5)
- Hover:
  - Gradient darker
  - Shadow orange glow
  - Scale 1.05
  - Glow effect blur-xl

---

## Features Section

### Header
- **Titre**: "Superpowers for **Keyboard Warriors**"
- **"Keyboard Warriors"**: Gradient orange (from-orange-500 via-orange-400 to-orange-600)
- **Taille**: text-5xl md:text-6xl
- **Font**: Satoshi, font-bold
- **Sous-titre**: "Navigate macOS at the speed of thought with features designed for flow state"
- **Style**: text-xl, text-gray-400, max-w-2xl

### Bento Grid
Layout: grid-cols-1 md:grid-cols-2 lg:grid-cols-3
Gap: gap-6
Auto-rows: [280px]

### 5 Feature Cards

#### 1. Fuzzy Search (LARGE - 2 cols x 2 rows)
- **Icon**: Search
- **Gradient**: from-orange-500 to-orange-600
- **Description**: "Type an approximation, we find it. Typos, reversed letters, missing characters - no problem."
- **Video**: `/records/fuzzy.mp4`

#### 2. Spatial Navigation (MEDIUM - 1 col x 1 row)
- **Icon**: Navigation
- **Gradient**: from-cyan-400 to-cyan-600
- **Description**: "Move logically and intuitively through your interface with arrow keys."
- **Video**: `/records/spatial.mp4`

#### 3. Icon Recognition (MEDIUM - 1 col x 1 row)
- **Icon**: Eye
- **Gradient**: from-purple-500 to-pink-500
- **Description**: "Descriptive labels appear on icons when you activate Zaplr."
- **Video**: `/records/icons.mp4`

#### 4. Zero Cognitive Load (LARGE - 2 cols x 2 rows)
- **Icon**: Brain
- **Gradient**: from-blue-400 to-blue-600
- **Description**: "Stay in flow state. No visual scanning, no context switching, pure focus."
- **Video**: `/records/cognitive-load.mp4`

#### 5. Lightning Fast (SMALL - 1 col x 1 row)
- **Icon**: Zap
- **Gradient**: from-amber-500 to-orange-600
- **Description**: "Built in Rust with <10ms response time."
- **Video**: `/records/intuitive.mp4`

### Style des Cartes

**Container**:
- rounded-3xl, overflow-hidden
- border-2 border-transparent
- bg-gradient-to-br from-gray-900/90 to-gray-800/90
- backdrop-blur-xl

**Video Background**:
- Position: absolute, inset-0
- opacity-30
- Hover: opacity-50
- Gradient overlay selon la couleur de la feature (opacity-20)

**Border animé au hover**:
- Gradient selon la feature
- opacity-0 → opacity-100 au hover
- Technique: WebKit mask

**Grain texture**: opacity-40

**Icon**:
- w-14 h-14, rounded-2xl
- Gradient selon la feature
- Hover: rotate 360° + scale 1.1
- Shadow-lg

**Titre**:
- text-2xl, font-bold, Satoshi
- text-white

**Description**:
- text-gray-300, leading-relaxed

**Glow effect au hover**:
- Gradient selon la feature
- opacity-0 → opacity-10
- Animation pulse (scale)

**Shine effect au hover**:
- Linear gradient 45deg
- opacity-0 → opacity-20
- Animation sliding

### Bottom Stats
Grid: grid-cols-2 md:grid-cols-4, gap-6

4 stats:
1. **Response Time**: "<10ms"
2. **Written In**: "Rust"
3. **Cognitive Load**: "Zero"
4. **Muscle Memory**: "100%"

**Style**:
- p-6, rounded-2xl
- bg-white/5, border border-white/10, backdrop-blur-sm
- Value: text-3xl, font-bold, gradient orange (from-orange-400 to-orange-600)
- Label: text-sm, text-gray-400

---

## Performance Section

### Background
- Blob animé bleu: bg-blue-400/5, blur-3xl (w-[600px] h-[600px])
- Animation: scale + opacity pulse (5s)

### Icon Container
- w-20 h-20, rounded-3xl
- Gradient: from-blue-400 to-blue-500
- Shadow: shadow-2xl shadow-blue-400/30
- Icon: Zap (w-10 h-10)

### Titre
"Built for **Ludicrous Speed**"
- text-5xl md:text-6xl, font-bold
- "Ludicrous Speed": Gradient from-blue-400 via-orange-500 to-orange-400

### Paragraphe
"We're obsessed with performance. That's why our filtering and scoring logic is written in **Rust**, guaranteeing near-instantaneous response. The only bottleneck is macOS's Accessibility API itself. Everything else is pure speed."
- text-xl md:text-2xl
- text-gray-300
- **Rust**: font-semibold, text-orange-500

### 3 Stats Cards
Grid: md:grid-cols-3, gap-6

1. **<10ms** - "Average response time" (orange)
2. **Rust** - "Core engine language" (blue)
3. **Zero** - "Mental overhead" (orange)

**Style**:
- p-6, rounded-xl
- border border-gray-800, bg-gray-900/50
- Value: text-4xl, font-bold (orange-500 ou blue-400)
- Label: text-gray-400

---

## Pricing Section

### Header
- **Titre**: "Simple, Transparent Pricing"
- **Taille**: text-5xl md:text-6xl
- **Font**: Satoshi, font-bold
- **Sous-titre**: "One-time payment. Lifetime access. No subscriptions."
- **Style**: text-xl, text-gray-400, max-w-2xl

### Main Pricing Card

**Container**:
- max-w-4xl, mx-auto
- p-12 md:p-16, rounded-3xl
- border-2 border-orange-500
- shadow-2xl shadow-orange-500/30
- bg-gradient-to-br from-gray-900 via-gray-800 to-black

**Animated Effects**:
- Glow animé: boxShadow orange pulse
- Shine effect: diagonal gradient sliding
- Grain texture: opacity-40

**Badge "Most Popular"**:
- uppercase, text-sm, font-bold
- bg-orange-500/20, border-2 border-orange-500
- Icon: Sparkles (orange-400)
- Glow animé

### Layout Grid (md:grid-cols-2)

#### Colonne Gauche - Prix

**Titre**: "Lifetime License"
- text-4xl md:text-5xl, font-bold, Satoshi

**Prix**:
- **Montant**: "$29"
- **Taille**: text-8xl md:text-9xl
- **Gradient**: from-orange-400 via-orange-500 to-orange-600
- **Font**: Satoshi, font-bold
- **USD**: text-2xl, text-gray-500
- **"one-time"**: text-sm, text-gray-600

**Sous-texte**: "Pay once, use forever"
- text-lg, text-gray-400

**Bouton CTA** - "Buy Now":
- w-full, px-10 py-6
- text-2xl, font-bold, Satoshi
- Gradient: from-orange-500 to-orange-600
- Icon: Zap (w-7 h-7)
- Arrow animée au hover (→)
- Hover: scale 1.05, shadow glow
- Lien: Polar.sh

#### Colonne Droite - Features

**6 Features incluses**:
1. "Unlimited keyboard navigation"
2. "Fuzzy search algorithm"
3. "Spatial navigation"
4. "Icon recognition"
5. "All future updates"
6. "Priority email support"

**Style des cartes**:
- p-4, rounded-xl
- bg-white/5, border border-orange-500/20, backdrop-blur-sm
- Icon: Check (w-5 h-5, text-orange-400) dans circle orange/20
- Text: font-semibold, text-white, text-lg

**Additional Benefits Box**:
- p-4, rounded-xl
- bg-gradient-to-br from-orange-500/10 to-orange-600/5
- border border-orange-500/20
- Badge: Star icon + "PLUS:"
- 3 items:
  - "✓ Works across all macOS apps"
  - "✓ <10ms response time"
  - "✓ Written in Rust"

### Money-back Guarantee
- Border-top: border-white/10
- Icon: Shield (blue-400)
- Text: "30-day money-back guarantee • No questions asked"
- Style: text-sm, text-gray-400

### Free Trial Card

**Container**:
- max-w-2xl, mx-auto
- p-8, rounded-2xl
- border bg-gray-900/50 border-gray-800
- backdrop-blur-xl

**Titre**: "Try It Free First"
- text-2xl, font-bold, Satoshi

**Sous-titre**: "Get 15 days of full access, no credit card required"
- text-gray-400

**Bouton** - "Download Free Trial":
- px-8 py-4, text-lg, font-semibold
- bg-gray-800
- Icon: Download
- Hover: bg-gray-700, scale 1.05
- Action: Télécharge `/downloads/Zaplr.dmg`

---

## FAQ Section

(Section importée via composant `<FAQ />`)

### Structure
- Background: gradient from-[#0a0a0a] via-[#0f0f0f] to-[#0a0a0a]
- Header: "Frequently Asked Questions"
- Sous-titre: "Everything you need to know about Zaplr"

### Questions (expandable)
6 questions principales avec réponses détaillées

### Bottom Text
"Still have questions? **Email us** - we're here to help!"
- Lien email cliquable

---

## Final CTA Section

### Background
- Blob animé bleu: bg-blue-400/5

### Titre
"Ready to Reclaim Your **Flow State**?"
- text-5xl md:text-6xl, font-bold
- "Flow State": text-orange-500

### Paragraphe
"Stop letting your mouse dictate your speed. Install Zaplr and start navigating at the speed of thought."
- text-xl md:text-2xl, text-gray-300

### Boutons

**Bouton Principal** - "Download for macOS":
- px-12 py-6, text-xl, font-semibold
- bg-orange-500
- Icon: Download (w-7 h-7)
- Arrow animée au hover (→)
- Hover: bg-orange-600, shadow glow
- Action: Télécharge `/downloads/Zaplr.dmg`

**Lien secondaire** - "Buy a license":
- text-gray-400, underline
- Hover: text-orange-400, scale 1.05
- Lien: Polar.sh

### Trial Info
"15-day free trial • macOS 13.0+ • No credit card required"
- text-sm, text-gray-500

---

## Footer

### Layout
- px-6 py-12
- border-top: border-gray-900
- Grid flex-col md:flex-row, items-center

### Colonne Gauche

**Logo + Copyright**:
- Logo Zaplr (w-8 h-8)
- Hover sur logo: rotate 360° (0.6s)
- Text: "© 2025 Zaplr. Browse at the speed of thought."
- Style: text-sm, text-gray-400

### Colonne Droite

**Contact**:
- Icon: Mail (w-4 h-4)
- Text: "Contact"
- Email: support@zaplr.com
- Hover: text-orange-500, scale 1.1, y: -2

**Divider**: "•" (text-gray-700)

**Made with**:
"Made with ❤️ for keyboard enthusiasts"
- text-sm, text-gray-500

---

## Styles et Design System

### Palette de Couleurs

#### Couleurs Principales
- **Orange**: #ff7b00 (primary brand color)
  - orange-500: Base
  - orange-400: Lighter
  - orange-600: Darker
  - orange-700: Hover states

- **Blue**: Remplace le vert dans toute l'application
  - blue-400: Lighter blue
  - blue-500: Base blue
  - blue-600: Darker blue
  - blue-950: Very dark blue for backgrounds

- **Cyan**: #03b3c3 (accent color)
  - cyan-400: Lighter
  - cyan-500: Base
  - cyan-600: Darker

#### Couleurs Secondaires
- **Purple**: purple-500 to pink-500 (gradient)
- **Red**: red-500, red-950 (for comparison "bad" side)
- **Amber**: amber-500 (variation of orange)

#### Couleurs Neutres
- **Background**: #0a0a0a, #0f0f0f
- **Surfaces**: gray-900, gray-800
- **Borders**: white/10, white/5, gray-800, gray-700
- **Text**:
  - white (primary)
  - gray-300 (secondary)
  - gray-400 (tertiary)
  - gray-500 (quaternary)

### Typographie

#### Font Families
- **Satoshi**: Titres, headings, boutons importants
- **Inter**: Body text, descriptions
- **JetBrains Mono**: Code (si nécessaire)

#### Font Sizes
- **text-9xl**: 128px (prix uniquement)
- **text-8xl**: 96px (hero title lg)
- **text-7xl**: 72px (hero title md)
- **text-6xl**: 60px (section headers)
- **text-5xl**: 48px (section headers mobile)
- **text-4xl**: 36px (step titles)
- **text-3xl**: 30px (stats)
- **text-2xl**: 24px (subtitles)
- **text-xl**: 20px (body large)
- **text-lg**: 18px (body)
- **text-sm**: 14px (small text)

#### Font Weights
- **font-bold**: 700 (titres)
- **font-semibold**: 600 (boutons, labels)
- **font-medium**: 500 (pills, badges)

### Spacing
- **px-6**: 24px (section padding mobile)
- **py-32**: 128px (section padding vertical)
- **px-8**: 32px (button padding horizontal)
- **py-4**: 16px (button padding vertical)
- **gap-6**: 24px (grid gap)
- **mb-8**: 32px (margin bottom entre éléments)

### Border Radius
- **rounded-full**: 9999px (pills, badges)
- **rounded-3xl**: 24px (grandes cartes)
- **rounded-2xl**: 16px (boutons, cartes moyennes)
- **rounded-xl**: 12px (petites cartes)

### Shadows
- **shadow-2xl**: Large shadow
- **shadow-{color}-500/30**: Colored glow shadows

### Animations

#### Hover Effects
- **scale-1.05**: Légère augmentation de taille
- **scale-1.1**: Augmentation moyenne (icons)
- **scale-1.2**: Grande augmentation (nodes timeline)
- **rotate-360**: Rotation complète (icons)

#### Pulse Animations
- **scale + opacity**: Blobs de fond
- **glow pulse**: Effets de lueur
- **bounce**: Flèches animées

#### Transitions
- **duration-300**: 300ms (standard)
- **duration-200**: 200ms (rapide)
- **duration-600**: 600ms (lente)
- **ease-easeInOut**: Courbe d'animation fluide

### Backdrop Effects
- **backdrop-blur-sm**: Léger flou
- **backdrop-blur-xl**: Fort flou (hero badge)
- **bg-white/5**: Background semi-transparent

### Gradients

#### Linear Gradients
- **Orange buttons**: from-orange-500 to-orange-600
- **Hero title**: from-orange-500 via-orange-400 to-orange-600
- **Blue feature**: from-blue-400 to-blue-600
- **Cyan feature**: from-cyan-400 to-cyan-600
- **Purple feature**: from-purple-500 to-pink-500

#### Radial Gradients (blobs)
- Utilisés pour les effets de glow animés
- Opacity: 5-20%
- Blur: 3xl (120px)

### Grid Layouts

#### Bento Grid (Features)
- Base: grid-cols-1
- Medium: md:grid-cols-2
- Large: lg:grid-cols-3
- Auto-rows: 280px
- Large cards: lg:col-span-2 lg:row-span-2

#### Stats Grid
- Base: grid-cols-2
- Medium: md:grid-cols-3
- Large: md:grid-cols-4

#### Split Screen (Comparison)
- Base: Single column
- Large: lg:grid-cols-2

### Z-Index System
- Background: z-0 (default)
- Content: z-10 (relative)
- Center divider (VS): z-20
- Overlays: z-30+

### Responsive Breakpoints
- **sm**: 640px
- **md**: 768px
- **lg**: 1024px
- **xl**: 1280px

### Performance Optimizations
- Videos: autoPlay, loop, muted, playsInline
- Images: lazy loading where applicable
- Animations: Framer Motion avec viewport detection
- Backdrop filters: utilisés avec modération

---

## Fichiers et Assets

### Vidéos
- `/records/fuzzy.mp4` - Fuzzy search demo
- `/records/spatial.mp4` - Spatial navigation demo
- `/records/icons.mp4` - Icon recognition demo
- `/records/cognitive-load.mp4` - Cognitive load problem demo
- `/records/intuitive.mp4` - Zaplr solution demo

### Images
- Logo: `https://i.ibb.co/spHn2DNY/logo-zaplr.png` (32x32px)

### Liens
- Download: `/downloads/Zaplr.dmg`
- Buy License: `https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW`
- Email: `support@zaplr.com`

### Icons (Lucide React)
- Download, Mail, Zap, Search, Navigation, Eye, Brain, Check, Keyboard, ArrowDown, Shield, Sparkles, Star

---

## Sections Supprimées

### Testimonials
- **Statut**: Complètement supprimée
- **Raison**: Simplification du site
- **Emplacement précédent**: Entre Performance Section et Pricing Section

---

## Notes de Design

### Changements Majeurs Récents
1. **Vert → Bleu**: Toutes les couleurs vertes ont été remplacées par du bleu
   - Comparison section: blue au lieu de green
   - Features: Zero Cognitive Load en bleu
   - HowItWorks: Step 3 en bleu
   - Timeline: gradient termine en bleu
   - Alert component: success variant en bleu

2. **CTA Button Fix**: Ajout de `inline-block` pour corriger l'effet de glow cassé

3. **Suppression Testimonials**: Section entière retirée pour alléger la page

### Principes de Design
- **Immersif**: Sections full-screen avec animations
- **Premium**: Effets de glow, gradients, animations subtiles
- **Performance-focused**: Animations optimisées, video backgrounds
- **Clarity**: Hiérarchie claire, espacements généreux
- **Dark Theme**: Fond très sombre avec accents colorés
- **Brand Colors**: Orange (primary), Blue (accent), Cyan (secondary)
