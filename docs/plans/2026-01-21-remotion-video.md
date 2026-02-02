# Remotion Video Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Create a ~10 second animated mockup video showing Zaplr's workflow: open overlay, search, click.

**Architecture:** Remotion project inside website folder. Animated React components recreating Zaplr UI. Sequence: fade-in browser window → hotkey trigger → overlay appears → typing animation → element highlights → click animation.

**Tech Stack:** Remotion 4.0, React, TypeScript, Tailwind CSS (reuse website styles)

---

### Task 1: Install Remotion

**Files:**
- Modify: `website/package.json`
- Create: `website/remotion.config.ts`
- Create: `website/src/remotion/Root.tsx`

**Step 1: Install Remotion packages**

Run: `cd /Users/rbaumier/www/zaplr/website && pnpm add remotion @remotion/cli @remotion/tailwind`

Expected: packages added to package.json

**Step 2: Create Remotion config**

Create `website/remotion.config.ts`:

```ts
import { Config } from "@remotion/cli/config";
import { enableTailwind } from "@remotion/tailwind";

Config.overrideWebpackConfig((config) => {
  return enableTailwind(config);
});
```

**Step 3: Create Root composition**

Create `website/src/remotion/Root.tsx`:

```tsx
import { Composition } from "remotion";
import { ZaplrDemo } from "./ZaplrDemo";

export const RemotionRoot = () => {
  return (
    <Composition
      id="ZaplrDemo"
      component={ZaplrDemo}
      durationInFrames={300}
      fps={30}
      width={1920}
      height={1080}
    />
  );
};
```

**Step 4: Create placeholder demo component**

Create `website/src/remotion/ZaplrDemo.tsx`:

```tsx
import { AbsoluteFill } from "remotion";

export const ZaplrDemo = () => {
  return (
    <AbsoluteFill className="bg-slate-925 flex items-center justify-center">
      <span className="text-white text-4xl">Zaplr Demo</span>
    </AbsoluteFill>
  );
};
```

**Step 5: Add Remotion scripts to package.json**

Add to scripts in `website/package.json`:

```json
"remotion:dev": "remotion studio src/remotion/Root.tsx",
"remotion:render": "remotion render src/remotion/Root.tsx ZaplrDemo public/records/demo.mp4"
```

**Step 6: Verify Remotion runs**

Run: `cd /Users/rbaumier/www/zaplr/website && pnpm remotion:dev`

Expected: Remotion Studio opens at localhost:3000, shows "Zaplr Demo" text

**Step 7: Commit**

```bash
git add website/package.json website/pnpm-lock.yaml website/remotion.config.ts website/src/remotion/
git commit -m "feat(website): add Remotion setup for demo video"
```

---

### Task 2: Create Browser Mockup Component

**Files:**
- Create: `website/src/remotion/components/BrowserMockup.tsx`

**Step 1: Create browser mockup**

Create `website/src/remotion/components/BrowserMockup.tsx`:

```tsx
import { ReactNode } from "react";

interface BrowserMockupProps {
  children: ReactNode;
  url?: string;
}

export const BrowserMockup = ({ children, url = "figma.com" }: BrowserMockupProps) => {
  return (
    <div className="w-[1400px] h-[900px] bg-[#1e1e1e] rounded-xl overflow-hidden shadow-2xl flex flex-col">
      {/* Title bar */}
      <div className="h-10 bg-[#323232] flex items-center px-4 gap-2 shrink-0">
        {/* Traffic lights */}
        <div className="flex gap-2">
          <div className="w-3 h-3 rounded-full bg-[#ff5f57]" />
          <div className="w-3 h-3 rounded-full bg-[#febc2e]" />
          <div className="w-3 h-3 rounded-full bg-[#28c840]" />
        </div>
        {/* URL bar */}
        <div className="flex-1 flex justify-center">
          <div className="bg-[#1e1e1e] rounded-md px-4 py-1 text-gray-400 text-sm">
            {url}
          </div>
        </div>
        <div className="w-16" /> {/* Spacer for symmetry */}
      </div>
      {/* Content */}
      <div className="flex-1 relative bg-[#0d0d0d]">
        {children}
      </div>
    </div>
  );
};
```

**Step 2: Commit**

```bash
git add website/src/remotion/components/
git commit -m "feat(website): add BrowserMockup component for Remotion"
```

---

### Task 3: Create Figma-like App Content

**Files:**
- Create: `website/src/remotion/components/FigmaContent.tsx`

**Step 1: Create fake Figma content with clickable elements**

Create `website/src/remotion/components/FigmaContent.tsx`:

```tsx
interface FigmaContentProps {
  highlightedElements?: number[];
  selectedElement?: number | null;
}

export const FigmaContent = ({ highlightedElements = [], selectedElement }: FigmaContentProps) => {
  const elements = [
    { id: 1, x: 100, y: 80, w: 200, h: 40, label: "Share", type: "button" },
    { id: 2, x: 320, y: 80, w: 180, h: 40, label: "Export", type: "button" },
    { id: 3, x: 520, y: 80, w: 40, h: 40, label: "", type: "icon" },
    { id: 4, x: 100, y: 200, w: 300, h: 200, label: "Card Component", type: "frame" },
    { id: 5, x: 450, y: 200, w: 300, h: 200, label: "Button Group", type: "frame" },
    { id: 6, x: 800, y: 200, w: 200, h: 40, label: "Publish", type: "button" },
  ];

  const getHighlightColor = (id: number) => {
    if (selectedElement === id) return "rgba(0, 201, 81, 0.3)";
    if (highlightedElements.includes(id)) return "rgba(240, 177, 0, 0.3)";
    return "transparent";
  };

  const getBorderColor = (id: number) => {
    if (selectedElement === id) return "#00c951";
    if (highlightedElements.includes(id)) return "#f0b100";
    return "transparent";
  };

  return (
    <div className="w-full h-full relative">
      {/* Sidebar */}
      <div className="absolute left-0 top-0 w-[60px] h-full bg-[#2c2c2c] border-r border-[#3c3c3c]" />

      {/* Top toolbar */}
      <div className="absolute left-[60px] top-0 right-0 h-[60px] bg-[#2c2c2c] border-b border-[#3c3c3c]" />

      {/* Canvas area */}
      <div className="absolute left-[60px] top-[60px] right-0 bottom-0 bg-[#1a1a1a]">
        {elements.map((el) => (
          <div
            key={el.id}
            className="absolute flex items-center justify-center text-white text-sm transition-all duration-150"
            style={{
              left: el.x,
              top: el.y,
              width: el.w,
              height: el.h,
              backgroundColor: el.type === "button" ? "#5c5cff" : el.type === "frame" ? "#2a2a2a" : "#3c3c3c",
              borderRadius: el.type === "button" ? 8 : 4,
              border: `3px solid ${getBorderColor(el.id)}`,
              boxShadow: highlightedElements.includes(el.id) || selectedElement === el.id
                ? `inset 0 0 0 100px ${getHighlightColor(el.id)}`
                : "none",
            }}
          >
            {el.label}
          </div>
        ))}
      </div>
    </div>
  );
};
```

**Step 2: Commit**

```bash
git add website/src/remotion/components/FigmaContent.tsx
git commit -m "feat(website): add FigmaContent mockup component"
```

---

### Task 4: Create Zaplr Overlay Component

**Files:**
- Create: `website/src/remotion/components/ZaplrOverlay.tsx`

**Step 1: Create overlay with search bar and labels**

Create `website/src/remotion/components/ZaplrOverlay.tsx`:

```tsx
import { interpolate, useCurrentFrame } from "remotion";

interface Label {
  id: number;
  key: string;
  x: number;
  y: number;
  color: "yellow" | "green";
}

interface ZaplrOverlayProps {
  visible: boolean;
  searchText: string;
  labels: Label[];
  selectedLabel?: string | null;
}

export const ZaplrOverlay = ({ visible, searchText, labels, selectedLabel }: ZaplrOverlayProps) => {
  const frame = useCurrentFrame();

  if (!visible) return null;

  const overlayOpacity = interpolate(frame, [0, 8], [0, 1], { extrapolateRight: "clamp" });

  const getColor = (color: "yellow" | "green", isSelected: boolean) => {
    if (isSelected) return "#00c951";
    return color === "yellow" ? "#f0b100" : "#00c951";
  };

  return (
    <div style={{ opacity: overlayOpacity }}>
      {/* Search bar */}
      <div
        className="absolute left-1/2 -translate-x-1/2 top-[100px] w-[500px] h-[44px] rounded-lg overflow-hidden"
        style={{
          backgroundColor: "rgba(30, 30, 30, 0.9)",
          backdropFilter: "blur(20px)",
          boxShadow: "0 25px 50px -12px rgba(0, 0, 0, 0.5)",
        }}
      >
        <div className="flex items-center h-full px-5">
          <span className="text-white text-lg font-light">
            {searchText}
            <span className="animate-pulse">|</span>
          </span>
        </div>
      </div>

      {/* Labels */}
      {labels.map((label) => {
        const isSelected = selectedLabel === label.key;
        const bgColor = getColor(label.color, isSelected);

        return (
          <div
            key={label.id}
            className="absolute flex items-center"
            style={{
              left: label.x,
              top: label.y,
            }}
          >
            <div
              className="px-3 py-1 text-black text-xs font-bold"
              style={{
                backgroundColor: bgColor,
              }}
            >
              {label.key}
            </div>
          </div>
        );
      })}
    </div>
  );
};
```

**Step 2: Commit**

```bash
git add website/src/remotion/components/ZaplrOverlay.tsx
git commit -m "feat(website): add ZaplrOverlay component with search and labels"
```

---

### Task 5: Create Click Animation Component

**Files:**
- Create: `website/src/remotion/components/ClickAnimation.tsx`

**Step 1: Create click ripple animation**

Create `website/src/remotion/components/ClickAnimation.tsx`:

```tsx
import { interpolate, useCurrentFrame } from "remotion";

interface ClickAnimationProps {
  x: number;
  y: number;
  startFrame: number;
}

export const ClickAnimation = ({ x, y, startFrame }: ClickAnimationProps) => {
  const frame = useCurrentFrame();
  const relativeFrame = frame - startFrame;

  if (relativeFrame < 0 || relativeFrame > 20) return null;

  const scale = interpolate(relativeFrame, [0, 20], [0.5, 2], { extrapolateRight: "clamp" });
  const opacity = interpolate(relativeFrame, [0, 20], [1, 0], { extrapolateRight: "clamp" });

  return (
    <div
      className="absolute rounded-full border-4 border-green-400 pointer-events-none"
      style={{
        left: x,
        top: y,
        width: 40,
        height: 40,
        transform: `translate(-50%, -50%) scale(${scale})`,
        opacity,
      }}
    />
  );
};
```

**Step 2: Commit**

```bash
git add website/src/remotion/components/ClickAnimation.tsx
git commit -m "feat(website): add ClickAnimation ripple component"
```

---

### Task 6: Create Keyboard Indicator Component

**Files:**
- Create: `website/src/remotion/components/KeyboardIndicator.tsx`

**Step 1: Create keyboard shortcut display**

Create `website/src/remotion/components/KeyboardIndicator.tsx`:

```tsx
import { interpolate, useCurrentFrame } from "remotion";

interface KeyboardIndicatorProps {
  keys: string[];
  visible: boolean;
  startFrame: number;
}

export const KeyboardIndicator = ({ keys, visible, startFrame }: KeyboardIndicatorProps) => {
  const frame = useCurrentFrame();
  const relativeFrame = frame - startFrame;

  if (!visible || relativeFrame < 0) return null;

  const opacity = interpolate(relativeFrame, [0, 5, 25, 30], [0, 1, 1, 0], { extrapolateRight: "clamp" });
  const y = interpolate(relativeFrame, [0, 5], [20, 0], { extrapolateRight: "clamp" });

  return (
    <div
      className="absolute bottom-8 left-1/2 -translate-x-1/2 flex gap-2"
      style={{ opacity, transform: `translateX(-50%) translateY(${y}px)` }}
    >
      {keys.map((key, i) => (
        <div
          key={i}
          className="px-3 py-2 bg-gray-800 border border-gray-600 rounded-lg text-white text-sm font-mono shadow-lg"
        >
          {key}
        </div>
      ))}
    </div>
  );
};
```

**Step 2: Commit**

```bash
git add website/src/remotion/components/KeyboardIndicator.tsx
git commit -m "feat(website): add KeyboardIndicator component"
```

---

### Task 7: Compose Full Demo Sequence

**Files:**
- Modify: `website/src/remotion/ZaplrDemo.tsx`

**Step 1: Compose full animation sequence**

Replace `website/src/remotion/ZaplrDemo.tsx`:

```tsx
import { AbsoluteFill, Sequence, useCurrentFrame, interpolate } from "remotion";
import { BrowserMockup } from "./components/BrowserMockup";
import { FigmaContent } from "./components/FigmaContent";
import { ZaplrOverlay } from "./components/ZaplrOverlay";
import { ClickAnimation } from "./components/ClickAnimation";
import { KeyboardIndicator } from "./components/KeyboardIndicator";

// Timeline (30fps, 10 seconds = 300 frames):
// 0-30: Browser fade in
// 30-60: Show Cmd+Shift+Space, overlay appears
// 60-150: Typing "pub" with highlights appearing
// 150-180: Highlight selection animation
// 180-220: Press "A", click animation
// 220-300: Success state, fade out

export const ZaplrDemo = () => {
  const frame = useCurrentFrame();

  // Browser fade in
  const browserOpacity = interpolate(frame, [0, 30], [0, 1], { extrapolateRight: "clamp" });

  // Overlay visibility
  const overlayVisible = frame >= 45;

  // Search text animation (typing "pub")
  const searchText = (() => {
    if (frame < 70) return "";
    if (frame < 90) return "p";
    if (frame < 110) return "pu";
    if (frame < 130) return "pub";
    return "pub";
  })();

  // Highlighted elements based on search
  const highlightedElements = (() => {
    if (frame < 90) return [];
    if (frame < 110) return [6]; // "Publish" partially matches "p"
    return [6]; // "Publish" matches "pub"
  })();

  // Selected element
  const selectedElement = frame >= 180 ? 6 : null;

  // Labels
  const labels = overlayVisible && searchText.length > 0 ? [
    { id: 1, key: "A", x: 860, y: 175, color: "yellow" as const },
  ] : [];

  const selectedLabel = frame >= 170 ? "A" : null;

  // Click position (Publish button)
  const clickX = 900;
  const clickY = 220;

  return (
    <AbsoluteFill className="bg-slate-925 flex items-center justify-center">
      <div style={{ opacity: browserOpacity }}>
        <BrowserMockup url="figma.com/design/project">
          <FigmaContent
            highlightedElements={highlightedElements}
            selectedElement={selectedElement}
          />
          <ZaplrOverlay
            visible={overlayVisible}
            searchText={searchText}
            labels={labels}
            selectedLabel={selectedLabel}
          />
          {frame >= 190 && (
            <ClickAnimation x={clickX} y={clickY} startFrame={190} />
          )}
        </BrowserMockup>
      </div>

      {/* Keyboard indicators */}
      <Sequence from={30} durationInFrames={40}>
        <KeyboardIndicator keys={["⌘", "⇧", "Space"]} visible startFrame={30} />
      </Sequence>

      <Sequence from={165} durationInFrames={35}>
        <KeyboardIndicator keys={["A"]} visible startFrame={165} />
      </Sequence>
    </AbsoluteFill>
  );
};
```

**Step 2: Verify in Remotion Studio**

Run: `cd /Users/rbaumier/www/zaplr/website && pnpm remotion:dev`

Expected: Full animation plays - browser fades in, overlay appears, typing animation, label selection, click

**Step 3: Commit**

```bash
git add website/src/remotion/ZaplrDemo.tsx
git commit -m "feat(website): compose full Zaplr demo animation sequence"
```

---

### Task 8: Render Final Video

**Files:**
- Output: `website/public/records/demo.mp4`

**Step 1: Render video**

Run: `cd /Users/rbaumier/www/zaplr/website && pnpm remotion:render`

Expected: Video rendered to `public/records/demo.mp4`

**Step 2: Verify video plays**

Run: `open /Users/rbaumier/www/zaplr/website/public/records/demo.mp4`

Expected: 10 second video showing full Zaplr workflow

**Step 3: Commit rendered video**

```bash
git add website/public/records/demo.mp4
git commit -m "feat(website): add rendered Zaplr demo video"
```

---

## Unresolved Questions

1. **Couleur de fond exacte** - J'utilise le slate-925 (#0a1120) du website, ok?
2. **Contenu mockup** - J'ai choisi Figma comme exemple d'app. Tu préfères une autre app (VS Code, navigateur, etc.)?
3. **Durée exacte** - 10s (300 frames @ 30fps) convient?
4. **Format final** - MP4 ou WebM pour le site?
