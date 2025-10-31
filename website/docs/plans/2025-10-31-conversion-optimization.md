# Zaplr Website Conversion Optimization - Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Optimize Zaplr landing page for conversion by implementing prioritized recommendations from expert review: demo video, benefit-focused copy, testimonials strategy, varied CTAs, use cases, and competitive positioning.

**Architecture:** Progressive enhancement approach - maintain existing design system, add conversion elements incrementally, ensure no-JS compatibility where applicable.

**Tech Stack:** Vanilla HTML/CSS/JS, Tailwind CSS v4, Vite build system, ImageMagick for asset optimization

**Current Conversion Score:** 6.5/10
**Target Conversion Score:** 8-8.5/10

---

### Task 1: Transform Features to Benefit-Focused Copy

**Goal:** Rewrite feature descriptions to emphasize user benefits over technical specs

**Files:**
- Modify: `index.html:225-308` (Features section)

**Step 1: Update Hero subtitle for directness**

Replace line 170 in `index.html`:

```html
<p class="text-lg text-gray-500 max-w-2xl mx-auto" data-animate="fade-up" style="animation-delay: 0.1s">
  Stop reaching for your mouse. Control any app with a few keystrokes.
</p>
```

**Step 2: Update Fuzzy Search feature (line 235-240)**

```html
<div class="flex items-start gap-3 mb-4">
  <div class="w-10 h-10 rounded-lg bg-indigo-500/10 border border-indigo-500/20 flex items-center justify-center flex-shrink-0">
    <!-- Icon SVG unchanged -->
  </div>
  <div>
    <h3 class="text-xl font-semibold text-white mb-2">Find Anything</h3>
    <p class="text-gray-400">
      Spend less time thinking about what to type and more time doing. Our intelligent search finds exactly what you need, even when you don't type it perfectly.
    </p>
  </div>
</div>
```

**Step 3: Update Lightning Performance feature (line 290-308)**

```html
<div class="flex items-start gap-3 mb-4">
  <div class="w-10 h-10 rounded-lg bg-indigo-500/10 border border-indigo-500/20 flex items-center justify-center flex-shrink-0">
    <!-- Icon SVG unchanged -->
  </div>
  <div>
    <h3 class="text-xl font-semibold text-white mb-2">Instant and Invisible</h3>
    <p class="text-gray-400 mb-4">
      Built with Rust for performance. It never gets in your way. Launches instantly, responds immediately, vanishes when you don't need it.
    </p>
    <!-- Metrics remain as technical proof -->
    <div class="grid grid-cols-3 gap-3">
      <!-- Existing metrics unchanged -->
    </div>
  </div>
</div>
```

**Step 4: Verify in browser**

Run: `npm run dev` and review features section
Expected: Copy focuses on user benefits first, specs as supporting evidence

**Step 5: Commit**

```bash
git add index.html
git commit -m "feat: transform features to benefit-focused copy

- Update hero subtitle for directness
- Rewrite Fuzzy Search emphasizing productivity gain
- Rewrite Lightning Performance emphasizing user experience
- Keep technical metrics as supporting proof"
```

---


### Task 5: Add Use Cases Section

**Goal:** Show specific user profiles how Zaplr improves their workflow

**Files:**
- Modify: `index.html` (insert after Features section, before How It Works)

**Step 1: Add Use Cases section after line 308**

Insert after Features section closing tag:

```html
<!-- Use Cases Section -->
<section class="py-20 px-6">
  <div class="max-w-6xl mx-auto">
    <!-- Section Header -->
    <div class="text-center mb-16" data-animate="fade-up">
      <h2 class="text-3xl md:text-4xl font-semibold text-white mb-4">
        Built for Your Workflow
      </h2>
      <p class="text-lg text-gray-400 max-w-2xl mx-auto">
        No matter your role, Zaplr adapts to how you work
      </p>
    </div>

    <!-- Use Cases Grid -->
    <div class="grid md:grid-cols-3 gap-6">

      <!-- Developer -->
      <div class="p-6 bg-white/5 backdrop-blur-sm border border-white/10 rounded-lg" data-animate="fade-up">
        <div class="w-12 h-12 rounded-lg bg-indigo-500/10 border border-indigo-500/20 flex items-center justify-center mb-4">
          <svg class="w-6 h-6 text-indigo-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"/>
          </svg>
        </div>
        <h3 class="text-xl font-semibold text-white mb-3">For Developers</h3>
        <p class="text-gray-400">
          Switch between your terminal, VS Code, and browser without touching the mouse. Navigate code, docs, and DevTools with pure keyboard control.
        </p>
      </div>

      <!-- Designer -->
      <div class="p-6 bg-white/5 backdrop-blur-sm border border-white/10 rounded-lg" data-animate="fade-up" style="animation-delay: 0.1s">
        <div class="w-12 h-12 rounded-lg bg-violet-500/10 border border-violet-500/20 flex items-center justify-center mb-4">
          <svg class="w-6 h-6 text-violet-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 21a4 4 0 01-4-4V5a2 2 0 012-2h4a2 2 0 012 2v12a4 4 0 01-4 4zm0 0h12a2 2 0 002-2v-4a2 2 0 00-2-2h-2.343M11 7.343l1.657-1.657a2 2 0 012.828 0l2.829 2.829a2 2 0 010 2.828l-8.486 8.485M7 17h.01"/>
          </svg>
        </div>
        <h3 class="text-xl font-semibold text-white mb-3">For Designers</h3>
        <p class="text-gray-400">
          Navigate complex Figma or Sketch files with keyboard precision. Access tools, layers, and properties without breaking your creative flow.
        </p>
      </div>

      <!-- Power User -->
      <div class="p-6 bg-white/5 backdrop-blur-sm border border-white/10 rounded-lg" data-animate="fade-up" style="animation-delay: 0.2s">
        <div class="w-12 h-12 rounded-lg bg-purple-500/10 border border-purple-500/20 flex items-center justify-center mb-4">
          <svg class="w-6 h-6 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z"/>
          </svg>
        </div>
        <h3 class="text-xl font-semibold text-white mb-3">For Power Users</h3>
        <p class="text-gray-400">
          Manage windows, tabs, and apps with a unified keyboard interface. Take control of your entire macOS experience without context switching.
        </p>
      </div>

    </div>
  </div>
</section>
```

**Step 2: Verify section displays correctly**

Run: `npm run dev` and check new section between Features and How It Works
Expected: 3-column grid with user profile cards, proper animations

**Step 3: Commit**

```bash
git add index.html
git commit -m "feat: add use cases section showing role-specific benefits

- Developer: terminal, VS Code, browser workflow
- Designer: Figma/Sketch navigation
- Power User: unified macOS control
- Responsive 3-column grid with animations"
```

---

### Task 7: Add Testimonials Section Placeholder

**Goal:** Create section structure for testimonials (to be populated from beta program)

**Files:**
- Modify: `index.html` (insert after Use Cases, before How It Works)

**Step 1: Add testimonials section structure**

Insert after Use Cases section:

```html
<!-- Testimonials Section -->
<!-- Will be populated with real testimonials from beta program -->
<!-- See docs/beta-program-strategy.md for collection process -->
<section class="py-20 px-6 hidden" id="testimonials-section" data-testimonials-ready="false">
  <div class="max-w-6xl mx-auto">

    <!-- Section Header -->
    <div class="text-center mb-16" data-animate="fade-up">
      <h2 class="text-3xl md:text-4xl font-semibold text-white mb-4">
        Loved by Keyboard Enthusiasts
      </h2>
      <p class="text-lg text-gray-400">
        Real feedback from real users
      </p>
    </div>

    <!-- Testimonials Grid -->
    <div class="grid md:grid-cols-3 gap-6" id="testimonials-container">

      <!-- Testimonial Template (hidden, clone for each real testimonial) -->
      <template id="testimonial-template">
        <div class="p-6 bg-white/5 backdrop-blur-sm border border-white/10 rounded-lg" data-animate="fade-up">
          <!-- Quote -->
          <p class="text-gray-300 mb-4 italic testimonial-quote">
            "Quote text here"
          </p>
          <!-- Author -->
          <div class="flex items-center gap-3">
            <img
              class="w-12 h-12 rounded-full testimonial-avatar"
              src=""
              alt=""
              loading="lazy"
            >
            <div>
              <div class="font-semibold text-white testimonial-name">Name</div>
              <div class="text-sm text-gray-400 testimonial-title">Title @ Company</div>
            </div>
          </div>
        </div>
      </template>

      <!-- Testimonials will be inserted here via JS when available -->

    </div>
  </div>
</section>
```

**Step 2: Add testimonials data structure to main.ts**

Add at end of `src/main.ts`:

```typescript
// Testimonials Management
// Populate this array when beta program completes
// See docs/beta-program-strategy.md for collection process

interface Testimonial {
  quote: string;
  name: string;
  title: string;
  company: string;
  avatar: string;
}

const testimonials: Testimonial[] = [
  // Example structure (remove when adding real testimonials):
  // {
  //   quote: "Zaplr cut my navigation time in half. I can't imagine coding without it anymore.",
  //   name: "Sarah Chen",
  //   title: "Senior Developer",
  //   company: "TechCorp",
  //   avatar: "/testimonials/sarah-chen.jpg"
  // }
];

// Render testimonials if available
function renderTestimonials() {
  if (testimonials.length === 0) return;

  const section = document.getElementById('testimonials-section');
  const container = document.getElementById('testimonials-container');
  const template = document.getElementById('testimonial-template') as HTMLTemplateElement;

  if (!section || !container || !template) return;

  // Show section
  section.classList.remove('hidden');
  section.setAttribute('data-testimonials-ready', 'true');

  // Render each testimonial
  testimonials.forEach((testimonial, index) => {
    const clone = template.content.cloneNode(true) as DocumentFragment;

    const card = clone.querySelector('[data-animate]') as HTMLElement;
    if (card) card.style.animationDelay = `${index * 0.1}s`;

    const quote = clone.querySelector('.testimonial-quote');
    if (quote) quote.textContent = `"${testimonial.quote}"`;

    const avatar = clone.querySelector('.testimonial-avatar') as HTMLImageElement;
    if (avatar) {
      avatar.src = testimonial.avatar;
      avatar.alt = testimonial.name;
    }

    const name = clone.querySelector('.testimonial-name');
    if (name) name.textContent = testimonial.name;

    const title = clone.querySelector('.testimonial-title');
    if (title) title.textContent = `${testimonial.title} @ ${testimonial.company}`;

    container.appendChild(clone);
  });
}

// Call after DOM ready
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', renderTestimonials);
} else {
  renderTestimonials();
}
```

**Step 3: Verify section is hidden by default**

Run: `npm run dev`
Expected: Section not visible (hidden class), will appear when testimonials array populated

**Step 4: Commit**

```bash
git add index.html src/main.ts
git commit -m "feat: add testimonials section placeholder structure

- Hidden by default until beta program completes
- Template-based rendering for easy population
- TypeScript interface for type safety
- Linked to beta-program-strategy.md for process
- Will show automatically when testimonials added"
```

---

### Task 8: Create Post-Launch Wall of Love Documentation

**Goal:** Document how to collect and display testimonials after launch

**Files:**
- Create: `docs/post-launch-testimonials.md`
