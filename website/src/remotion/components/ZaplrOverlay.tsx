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
  appearFrame: number;
}

export const ZaplrOverlay = ({ visible, searchText, labels, selectedLabel, appearFrame }: ZaplrOverlayProps) => {
  const frame = useCurrentFrame();

  if (!visible) return null;

  const relativeFrame = frame - appearFrame;
  const overlayOpacity = interpolate(relativeFrame, [0, 8], [0, 1], { extrapolateRight: "clamp" });
  const overlayY = interpolate(relativeFrame, [0, 8], [-10, 0], { extrapolateRight: "clamp" });

  const getColor = (color: "yellow" | "green", isSelected: boolean) => {
    if (isSelected) return "#00c951";
    return color === "yellow" ? "#f0b100" : "#00c951";
  };

  return (
    <div style={{ opacity: overlayOpacity, transform: `translateY(${overlayY}px)` }}>
      {/* Search bar */}
      <div
        className="absolute left-1/2 -translate-x-1/2 top-[100px] w-[500px] h-[44px] rounded-lg overflow-hidden"
        style={{
          backgroundColor: "rgba(30, 30, 30, 0.95)",
          backdropFilter: "blur(20px)",
          boxShadow: "0 25px 50px -12px rgba(0, 0, 0, 0.5)",
        }}
      >
        <div className="flex items-center h-full px-5">
          <span className="text-white text-lg font-light tracking-wide">
            {searchText}
            <span className="opacity-70">|</span>
          </span>
          {!searchText && (
            <span className="text-gray-500 text-lg font-light">Search elements...</span>
          )}
        </div>
      </div>

      {/* Labels */}
      {labels.map((label, index) => {
        const isSelected = selectedLabel === label.key;
        const bgColor = getColor(label.color, isSelected);
        const labelDelay = index * 2;
        const labelOpacity = interpolate(relativeFrame, [8 + labelDelay, 12 + labelDelay], [0, 1], { extrapolateRight: "clamp" });

        return (
          <div
            key={label.id}
            className="absolute"
            style={{
              left: label.x,
              top: label.y,
              opacity: labelOpacity,
            }}
          >
            <div
              className="px-3 py-1 text-black text-xs font-bold shadow-lg"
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
