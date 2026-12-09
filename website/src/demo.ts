// Hero demo: a mock Mail window the visitor drives with the real Zaplr flow (⌥Z, type, arrows, Enter).
import "./demo.css";

type Action = "reply" | "forward" | "archive" | "delete" | "flag" | "folder" | "message" | "send" | "discard";
type Folder = "Inbox" | "Drafts" | "Sent" | "Archive" | "Trash";
type Message = { id: number; folder: Folder; from: string; subject: string; time: string; body: string[] };
// What the reading pane shows: the open message, or a reply/forward being written.
type Pane = { kind: "message" } | { kind: "compose"; mode: "reply" | "forward"; of: Message };

const prefersReducedMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;

const ICONS: Record<"reply" | "forward" | "archive" | "delete" | "flag", string> = {
  reply: '<path d="M9 17 4 12l5-5"/><path d="M20 18v-2a4 4 0 0 0-4-4H4"/>',
  forward: '<path d="m15 17 5-5-5-5"/><path d="M4 18v-2a4 4 0 0 1 4-4h12"/>',
  archive: '<rect width="20" height="5" x="2" y="3" rx="1"/><path d="M4 8v11a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8"/><path d="M10 12h4"/>',
  delete: '<path d="M3 6h18"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6"/><path d="M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
  flag: '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><path d="M4 22v-7"/>',
};
const TOOLS = [
  ["Reply", "reply"],
  ["Forward", "forward"],
  ["Archive", "archive"],
  ["Delete", "delete"],
  ["Flag", "flag"],
] as const;
const FOLDERS: Folder[] = ["Inbox", "Drafts", "Sent", "Archive", "Trash"];
const MESSAGES: Message[] = [
  { id: 1, folder: "Inbox", from: "Linear", subject: "ZAP-142 moved to In Review", time: "09:41", body: ["Camille moved “Spatial nav skips hidden rows” to In Review.", "Assigned to you · Priority: High"] },
  { id: 2, folder: "Inbox", from: "Camille Martin", subject: "Q1 roadmap draft", time: "08:12", body: ["Here’s the draft for Q1. I front-loaded the onboarding work and moved the localization pass to Q2.", "Comments welcome before Friday’s sync."] },
  { id: 3, folder: "Inbox", from: "GitHub", subject: "[zaplr] PR #24 merged", time: "Yesterday", body: ["rbaumier merged 3 commits into master from fix/audit-prompts.", "+412 −198 across 17 files."] },
  { id: 5, folder: "Inbox", from: "Notion", subject: "Camille mentioned you in Launch plan", time: "Mon", body: ["“Can you check the onboarding copy before we ship?”", "Launch plan · Marketing"] },
  { id: 6, folder: "Inbox", from: "Apple Developer", subject: "Your app is notarized", time: "Sun", body: ["Zaplr was successfully notarized.", "You can now distribute it outside the Mac App Store."] },
  { id: 4, folder: "Inbox", from: "Stripe", subject: "Your payout is on its way", time: "Mon", body: ["€1,284.00 will arrive in your account on Dec 11.", "Payout ID po_1QzX8k2eZvKYlo2C"] },
  { id: 7, folder: "Drafts", from: "To: Léa Dubois", subject: "Pricing page copy", time: "Tue", body: ["Léa, a first pass on the pricing page. I kept it to one plan: free.", "Can you check the FAQ wording?"] },
  { id: 8, folder: "Drafts", from: "To: Hugo Petit", subject: "Re: Keyboard layouts", time: "Mon", body: ["The defaults now follow the layout: on AZERTY, ⌥Z is still the key that types Z."] },
  { id: 9, folder: "Sent", from: "To: Camille Martin", subject: "Re: Onboarding flow", time: "Yesterday", body: ["Looks good. Let’s ship the permission screen first and iterate on the rest."] },
  { id: 10, folder: "Sent", from: "To: Apple Developer", subject: "Notarization question", time: "Fri", body: ["Is stapling required for a DMG distributed through Sparkle?"] },
  { id: 11, folder: "Archive", from: "Figma", subject: "Camille shared “Zaplr site”", time: "Nov 28", body: ["You can now edit “Zaplr site”.", "Open in Figma"] },
  { id: 12, folder: "Archive", from: "Vercel", subject: "Deployment ready", time: "Nov 26", body: ["zaplr.app is live.", "Build finished in 41 s."] },
];

const root = document.getElementById("demo");
if (root) mountDemo(root);

export function mountDemo(root: HTMLElement) {
  const window_ = root.querySelector<HTMLElement>("[data-demo-window]")!;
  const counter = root.querySelector<HTMLElement>("[data-demo-count]")!;
  const messages = MESSAGES.map((m) => ({ ...m }));
  const flagged = new Set<number>();
  let folder: Folder = "Inbox";
  let currentId: number | undefined = 2;
  let pane: Pane = { kind: "message" };
  let nextId = 100;
  let query = "";
  let selected: HTMLElement | null = null;
  let matches: HTMLElement[] = [];
  let actionCount = 0;

  const icon = (name: keyof typeof ICONS) =>
    `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${ICONS[name]}</svg>`;
  window_.innerHTML = `
    <div class="mac-bar">
      <div class="mac-dots"><i></i><i></i><i></i></div>
      <div class="mac-title"><span></span><small></small></div>
      <div class="mac-tools">${TOOLS.map(([title, action]) => `<div class="mac-tool" data-target="${title}" data-action="${action}" data-icon>${icon(action)}</div>`).join("")}</div>
    </div>
    <div class="mac-body"><div class="mac-side"></div><ul class="mac-list"></ul><div class="mac-read"></div></div>
    <div class="zp">
      <div class="zp-boxes"></div>
      <svg class="zp-arrows"></svg>
      <div class="zp-labels"></div>
      <div class="zp-panel">
        <input name="demo-search" placeholder="Search elements..." aria-label="Search elements in the demo window" spellcheck="false" autocomplete="off" />
      </div>
    </div>
    <button type="button" class="mac-prompt"><span>Press <kbd class="cap">⌥</kbd><kbd class="cap">Z</kbd> to try it</span></button>`;
  const $ = <T extends HTMLElement>(selector: string) => window_.querySelector<T>(selector)!;
  const overlay = $(".zp");
  const boxes = $(".zp-boxes");
  const labels = $(".zp-labels");
  const arrows = window_.querySelector<SVGSVGElement>(".zp-arrows")!;
  const input = $<HTMLInputElement>("input");
  const prompt = $<HTMLButtonElement>(".mac-prompt");
  const isOpen = () => overlay.hasAttribute("data-open");

  const inFolder = (name: Folder) => messages.filter((m) => m.folder === name);

  function render() {
    const list = inFolder(folder);
    const current = list.find((m) => m.id === currentId);
    $(".mac-title span").textContent = folder;
    $(".mac-title small").textContent = `${list.length} message${list.length === 1 ? "" : "s"}`;
    $(".mac-side").innerHTML =
      `<h6>Favorites</h6>` +
      FOLDERS.map((name) => {
        const count = name === "Inbox" || name === "Drafts" ? inFolder(name).length || "" : "";
        return `<div class="mac-folder" data-target="${name}" data-action="folder" data-id="${name}" ${name === folder ? "data-on" : ""}><span>${name}</span><span>${count}</span></div>`;
      }).join("");
    $(".mac-list").innerHTML = list
      .map(
        (m) => `
      <li class="mac-msg" data-target="${m.from} ${m.subject}" data-action="message" data-id="${m.id}" ${m.id === currentId ? "data-on" : ""}>
        <b><span>${flagged.has(m.id) ? '<span class="mac-flag">⚑</span> ' : ""}${m.from}</span><span class="mac-time">${m.time}</span></b>
        <span class="mac-subj">${m.subject}</span><span class="mac-prev">${m.body[0]}</span>
      </li>`,
      )
      .join("");
    $(".mac-read").innerHTML =
      pane.kind === "compose"
        ? composeView(pane.mode, pane.of)
        : current
          ? `<h4>${flagged.has(current.id) ? '<span class="mac-flag">⚑</span> ' : ""}${current.subject}</h4><div class="mac-from">${current.from} · ${current.time}</div>${current.body.map((p) => `<p>${p}</p>`).join("")}`
          : `<div class="mac-empty">${folder === "Inbox" ? "Inbox zero." : `No messages in ${folder}.`}</div>`;
  }

  function composeView(mode: "reply" | "forward", of: Message) {
    const to = mode === "reply" ? of.from.replace(/^To: /, "") : "";
    const subject = `${mode === "reply" ? "Re" : "Fwd"}: ${of.subject}`;
    return `
      <div class="mac-compose">
        <div class="mac-field"><span>To:</span>${to || '<i class="mac-caret"></i>'}</div>
        <div class="mac-field"><span>Subject:</span>${subject}</div>
        <p>${mode === "reply" ? 'Thanks, looks good to me.<i class="mac-caret"></i>' : ""}</p>
        <blockquote>${of.from.replace(/^To: /, "")} wrote:<br>${of.body[0]}</blockquote>
        <div class="mac-compose-actions">
          <span class="mac-button" data-target="Discard" data-action="discard">Discard</span>
          <span class="mac-button primary" data-target="Send" data-action="send">Send</span>
        </div>
      </div>`;
  }

  function draw() {
    if (!isOpen()) return;
    matches = [...window_.querySelectorAll<HTMLElement>("[data-target]")]
      .map((element, index) => ({ element, index, score: matchScore(query, element.dataset.target!) }))
      .filter((m) => m.score > 0)
      .sort((a, b) => b.score - a.score || a.index - b.index)
      .map((m) => m.element);
    if (!selected || !matches.includes(selected)) selected = matches[0] ?? null;
    // Drawn like Zaplr's HighlightOverlay: 1 px box filled at 30 %, yellow or green when selected, and a bold label
    // centered on the element: "title ⌘N" for the first five results, the title alone for icon-only elements.
    const origin = window_.getBoundingClientRect();
    const frames = matches.map((element) => {
      const rect = element.getBoundingClientRect();
      return { x: rect.left - origin.left, y: rect.top - origin.top, width: rect.width, height: rect.height };
    });
    boxes.innerHTML = matches
      .map((element, index) => {
        const { x, y, width, height } = frames[index];
        return `<div class="zp-box${element === selected ? " sel" : ""}" style="left:${x}px;top:${y}px;width:${width}px;height:${height}px"></div>`;
      })
      .join("");
    const texts = matches.map((element, index) => {
      const title = element.dataset.target!.slice(0, 10);
      if (index < 5) return `${title} ⌘${index + 1}`;
      return element.hasAttribute("data-icon") ? title : null;
    });
    const requests = texts.flatMap((text, index) => (text ? [{ index, text, width: measureLabel(text) + 12, height: LABEL_HEIGHT }] : []));
    const positions = placeLabels(origin.width, origin.height, requests.map(({ index, width, height }) => ({ icon: frames[index], width, height })));
    labels.innerHTML = requests
      .map(({ index, text }, i) => `<span class="zp-label${matches[index] === selected ? " sel" : ""}" style="left:${positions[i].x}px;top:${positions[i].y}px">${text}</span>`)
      .join("");
    arrows.innerHTML = requests
      .map(({ index, width, height }, i) => {
        if (positions[i].isDefault) return "";
        const f = frames[index];
        const color = matches[index] === selected ? "#00c951" : "#f0b100";
        return `<path d="${arrowPath({ x: positions[i].x, y: positions[i].y, width, height }, { x: f.x + f.width / 2, y: f.y + f.height / 2 })}" stroke="${color}" />`;
      })
      .join("");
  }

  function open() {
    prompt.hidden = true;
    if (!isOpen()) {
      setQuery("");
      overlay.setAttribute("data-open", "");
      draw();
    }
    input.focus();
  }

  function close() {
    overlay.removeAttribute("data-open");
    input.blur();
  }

  function setQuery(value: string) {
    query = value;
    input.value = value;
    selected = null;
    draw();
  }

  // Spatial navigation: nearest match in the arrow's direction, off-axis distance weighted double.
  function move(key: string) {
    if (!selected) return;
    const center = (element: HTMLElement) => {
      const r = element.getBoundingClientRect();
      return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
    };
    const from = center(selected);
    let best: HTMLElement | null = null;
    let bestScore = Infinity;
    for (const element of matches) {
      if (element === selected) continue;
      const to = center(element);
      const dx = to.x - from.x;
      const dy = to.y - from.y;
      const [along, across] = key === "ArrowRight" ? [dx, dy] : key === "ArrowLeft" ? [-dx, dy] : key === "ArrowDown" ? [dy, dx] : [-dy, dx];
      if (along <= 2) continue;
      const score = along + Math.abs(across) * 2;
      if (score < bestScore) {
        bestScore = score;
        best = element;
      }
    }
    if (best) {
      selected = best;
      draw();
    }
  }

  function activate() {
    const target = selected;
    if (!target) return;
    // Like the app: the overlay hides at once, then the click lands.
    close();
    perform(target.dataset.action as Action, target.dataset.id);
  }

  // Every action changes what the window shows, like the real app would: no notification stands in for it.
  function perform(action: Action, id: string | undefined) {
    actionCount++;
    counter.textContent = `${actionCount} action${actionCount > 1 ? "s" : ""} · 0 mouse clicks`;
    const current = messages.find((m) => m.id === currentId && m.folder === folder);
    switch (action) {
      case "folder":
        folder = id as Folder;
        currentId = inFolder(folder)[0]?.id;
        pane = { kind: "message" };
        return render();
      case "message":
        currentId = Number(id);
        pane = { kind: "message" };
        return render();
      case "send":
      case "discard":
        if (pane.kind === "compose" && action === "send") {
          const { mode, of } = pane;
          messages.unshift({
            id: nextId++, folder: "Sent", from: `To: ${of.from.replace(/^To: /, "")}`, time: "Now",
            subject: `${mode === "reply" ? "Re" : "Fwd"}: ${of.subject}`, body: [mode === "reply" ? "Thanks, looks good to me." : of.body[0]],
          });
        }
        pane = { kind: "message" };
        return render();
    }
    if (!current) return;
    switch (action) {
      case "archive":
      case "delete": {
        const list = inFolder(folder);
        const index = list.indexOf(current);
        window_.querySelector(`.mac-msg[data-id="${current.id}"]`)?.classList.add("leaving");
        setTimeout(() => {
          current.folder = action === "archive" ? "Archive" : "Trash";
          currentId = (list[index + 1] ?? list[index - 1])?.id;
          pane = { kind: "message" };
          render();
        }, prefersReducedMotion ? 0 : 150);
        return;
      }
      case "flag":
        if (flagged.has(current.id)) flagged.delete(current.id);
        else flagged.add(current.id);
        return render();
      case "reply":
      case "forward":
        pane = { kind: "compose", mode: action, of: current };
        return render();
    }
  }

  input.addEventListener("input", () => setQuery(input.value));
  input.addEventListener("keydown", (event) => {
    if (event.key.startsWith("Arrow")) {
      event.preventDefault();
      move(event.key);
    } else if (event.key === "Enter") {
      event.preventDefault();
      activate();
    } else if (event.key === "Escape") close();
  });
  window_.addEventListener("click", () => {
    if (!isOpen()) open();
  });
  root.querySelectorAll<HTMLButtonElement>("[data-try]").forEach((button) =>
    button.addEventListener("click", () => {
      open();
      setQuery(button.dataset.try!);
    }),
  );
  addEventListener("resize", draw);

  // ⌥ changes event.key on macOS, so match the physical key that types "z" on the visitor's layout (KeyW on AZERTY).
  let zKeyCode = "KeyZ";
  const keyboard = (navigator as Navigator & { keyboard?: { getLayoutMap(): Promise<Map<string, string>> } }).keyboard;
  keyboard?.getLayoutMap().then((layout) => {
    for (const [code, key] of layout) if (key === "z") zKeyCode = code;
  });
  document.addEventListener("keydown", (event) => {
    // A re-rendered page (prototype variant switch) may have dropped this demo: only the one on screen answers ⌥Z.
    if (!window_.isConnected) return;
    if (!event.altKey || event.metaKey || event.ctrlKey || event.code !== zKeyCode) return;
    event.preventDefault();
    if (isOpen()) close();
    else open();
  });

  render();
}

// A small stand-in for the app's Rust fuzzy search: prefix > word prefix > substring > one typo on a word prefix > subsequence.
function matchScore(rawQuery: string, text: string): number {
  const query = rawQuery.trim().toLowerCase();
  const haystack = text.toLowerCase();
  if (!query) return 1;
  const words = haystack.split(/[\s\-[\]#“”"]+/).filter(Boolean);
  if (haystack.startsWith(query)) return 6;
  if (words.some((w) => w.startsWith(query))) return 5;
  if (haystack.includes(query)) return 4;
  if (query.length >= 3 && words.some((w) => [-1, 0, 1].some((k) => editDistance(query, w.slice(0, query.length + k)) <= 1))) return 3;
  let next = 0;
  for (const char of haystack) if (char === query[next]) next++;
  return next === query.length ? 2 : 0;
}

// Optimal string alignment distance (Damerau-Levenshtein with adjacent transpositions).
function editDistance(a: string, b: string): number {
  const d = Array.from({ length: a.length + 1 }, (_, i) => [i, ...Array<number>(b.length).fill(0)]);
  for (let j = 1; j <= b.length; j++) d[0][j] = j;
  for (let i = 1; i <= a.length; i++) {
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost);
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d[i][j] = Math.min(d[i][j], d[i - 2][j - 2] + 1);
    }
  }
  return d[a.length][b.length];
}

// Label size, as HighlightOverlay measures it: bold 12 pt system text, 12 px wider and 2 px taller than the text.
const LABEL_HEIGHT = 17;
const measureContext = document.createElement("canvas").getContext("2d")!;
function measureLabel(text: string): number {
  measureContext.font = "700 12px -apple-system, BlinkMacSystemFont, sans-serif";
  return measureContext.measureText(text).width;
}

type Rect = { x: number; y: number; width: number; height: number };
type Placement = { x: number; y: number; isDefault: boolean };

// Port of Rust/src/label_placement.rs: each label centered on its element; on a collision, the closest free spot
// scanning up then down in 5 px steps, preferring spots off other elements unless they are more than 50 px away.
function placeLabels(areaWidth: number, areaHeight: number, inputs: { icon: Rect; width: number; height: number }[]): Placement[] {
  const margin = 2;
  const step = 5;
  const closeMax = 35;
  const freeDistanceMax = 50;
  const overlaps = (a: Rect, b: Rect, pad: number) =>
    a.x < b.x + b.width + pad && b.x < a.x + a.width + pad && a.y < b.y + b.height + pad && b.y < a.y + a.height + pad;
  const placed: Rect[] = [];
  return inputs.map(({ icon, width, height }) => {
    const x = Math.max(0, Math.min(icon.x + icon.width / 2 - width / 2, areaWidth - width));
    const centeredY = icon.y + icon.height / 2 - height / 2;
    const rectAt = (y: number): Rect => ({ x, y, width, height });
    // undefined: unusable; true: free of labels but over an element; false: free.
    const probe = (y: number) =>
      y >= 0 && y + height <= areaHeight && !placed.some((r) => overlaps(rectAt(y), r, margin))
        ? inputs.some((other) => overlaps(rectAt(y), other.icon, 0))
        : undefined;
    let position: Placement = { x, y: centeredY, isDefault: true };
    if (probe(centeredY) === undefined) {
      let free: number | undefined;
      let overIcon: number | undefined;
      for (const direction of [-1, 1]) {
        if (direction === 1 && free !== undefined && Math.abs(free - centeredY) <= closeMax) break;
        for (let k = 1; k <= 20; k++) {
          const y = centeredY + direction * k * step;
          const result = probe(y);
          if (result === false) {
            if (free === undefined || k * step < Math.abs(free - centeredY)) free = y;
            break;
          }
          if (result === true && k * step <= closeMax && overIcon === undefined) overIcon = y;
        }
      }
      const y = free !== undefined && overIcon !== undefined ? (Math.abs(free - centeredY) > freeDistanceMax ? overIcon : free) : (free ?? overIcon);
      if (y !== undefined) position = { x, y, isDefault: false };
    }
    position.y = Math.max(0, Math.min(position.y, areaHeight - height));
    placed.push(rectAt(position.y));
    return position;
  });
}

// HighlightOverlay.arrow: a curve from the label edge facing the target to the target center, with a 30° head.
function arrowPath(label: Rect, target: { x: number; y: number }): string {
  const cx = label.x + label.width / 2;
  const cy = label.y + label.height / 2;
  const dx = target.x - cx;
  const dy = target.y - cy;
  const start = Math.abs(dx) > Math.abs(dy) ? { x: dx > 0 ? label.x + label.width : label.x, y: cy } : { x: cx, y: dy > 0 ? label.y + label.height : label.y };
  const normal = { x: -(target.y - start.y), y: target.x - start.x };
  const length = Math.hypot(normal.x, normal.y);
  if (length < 0.001) return `M${start.x} ${start.y}L${target.x} ${target.y}`;
  const control = { x: (start.x + target.x) / 2 + (normal.x / length) * 20, y: (start.y + target.y) / 2 + (normal.y / length) * 20 };
  const angle = Math.atan2(target.y - control.y, target.x - control.x);
  const head = [-Math.PI / 6, Math.PI / 6]
    .map((side) => `M${target.x - 8 * Math.cos(angle + side)} ${target.y - 8 * Math.sin(angle + side)}L${target.x} ${target.y}`)
    .join("");
  return `M${start.x} ${start.y}Q${control.x} ${control.y} ${target.x} ${target.y}${head}`;
}
