import { AbsoluteFill, useCurrentFrame, interpolate } from "remotion";
import { BrowserMockup } from "./components/BrowserMockup";
import { WebPageContent } from "./components/WebPageContent";
import { ZaplrOverlay } from "./components/ZaplrOverlay";
import { ClickAnimation } from "./components/ClickAnimation";
import { KeyboardIndicator } from "./components/KeyboardIndicator";

// Timeline (30fps, 10 seconds = 300 frames):
// 0-30: Browser fade in
// 30-60: Show Cmd+Shift+Space, overlay appears at frame 45
// 60-150: Typing "sign" with highlights appearing
// 150-180: Selection highlight
// 180-220: Press "B", click animation
// 220-300: Success state, hold

export const ZaplrDemo = () => {
  const frame = useCurrentFrame();

  // Browser fade in
  const browserOpacity = interpolate(frame, [0, 30], [0, 1], { extrapolateRight: "clamp" });
  const browserScale = interpolate(frame, [0, 30], [0.95, 1], { extrapolateRight: "clamp" });

  // Overlay appears at frame 45
  const overlayVisible = frame >= 45;
  const overlayAppearFrame = 45;

  // Search text animation (typing "sign")
  const searchText = (() => {
    if (frame < 70) return "";
    if (frame < 85) return "s";
    if (frame < 100) return "si";
    if (frame < 115) return "sig";
    if (frame < 130) return "sign";
    return "sign";
  })();

  // Highlighted elements based on search (Sign in = 4, Sign up = 5)
  const highlightedElements = (() => {
    if (frame < 85) return [];
    if (frame < 100) return [4, 5]; // "s" matches both
    return [4, 5]; // "sign" matches both
  })();

  // Selected element (Sign up button = id 5)
  const selectedElement = frame >= 180 ? 5 : null;

  // Labels - positioned relative to browser content area
  // Browser mockup: content starts after 40px title bar
  // Sign in button: x=1180, y=20 -> label at x=1180+50=1230 (center), y=20+40+36=96 (below button)
  // Sign up button: x=1290, y=20 -> label at x=1290+45=1335 (center), y=20+40+36=96
  // Offset for browser position in viewport (centered, so ~260px from left edge of browser mockup)
  const browserOffsetX = (1920 - 1400) / 2; // 260px
  const browserOffsetY = (1080 - 900) / 2; // 90px
  const contentOffsetY = 40; // title bar height

  const labels = overlayVisible && searchText.length > 0 ? [
    { id: 1, key: "A", x: browserOffsetX + 1180 + 50, y: browserOffsetY + contentOffsetY + 20 - 28, color: "yellow" as const },
    { id: 2, key: "B", x: browserOffsetX + 1290 + 45, y: browserOffsetY + contentOffsetY + 20 - 28, color: "yellow" as const },
  ] : [];

  const selectedLabel = frame >= 170 ? "B" : null;

  // Click position for Sign up button (center of element)
  const clickX = browserOffsetX + 1290 + 45;
  const clickY = browserOffsetY + contentOffsetY + 20 + 18;

  // Final fade
  const finalOpacity = interpolate(frame, [270, 300], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ backgroundColor: "#0a1120" }} className="flex items-center justify-center">
      <div
        style={{
          opacity: browserOpacity * finalOpacity,
          transform: `scale(${browserScale})`,
        }}
      >
        <BrowserMockup url="notion.so">
          <WebPageContent
            highlightedElements={highlightedElements}
            selectedElement={selectedElement}
          />
        </BrowserMockup>
      </div>

      {/* Zaplr overlay */}
      <ZaplrOverlay
        visible={overlayVisible}
        searchText={searchText}
        labels={labels}
        selectedLabel={selectedLabel}
        appearFrame={overlayAppearFrame}
      />

      {/* Click animation */}
      {frame >= 190 && (
        <ClickAnimation x={clickX} y={clickY} startFrame={190} />
      )}

      {/* Keyboard indicators */}
      <KeyboardIndicator keys={["⌘", "⇧", "Space"]} startFrame={30} duration={40} />
      <KeyboardIndicator keys={["B"]} startFrame={165} duration={35} />
    </AbsoluteFill>
  );
};
