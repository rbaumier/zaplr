import { interpolate, useCurrentFrame } from "remotion";

interface KeyboardIndicatorProps {
  keys: string[];
  startFrame: number;
  duration?: number;
}

export const KeyboardIndicator = ({ keys, startFrame, duration = 30 }: KeyboardIndicatorProps) => {
  const frame = useCurrentFrame();
  const relativeFrame = frame - startFrame;

  if (relativeFrame < 0 || relativeFrame > duration) return null;

  const opacity = interpolate(
    relativeFrame,
    [0, 5, duration - 5, duration],
    [0, 1, 1, 0],
    { extrapolateRight: "clamp" }
  );
  const y = interpolate(relativeFrame, [0, 5], [20, 0], { extrapolateRight: "clamp" });

  return (
    <div
      className="absolute bottom-12 left-1/2 flex gap-2"
      style={{
        opacity,
        transform: `translateX(-50%) translateY(${y}px)`,
      }}
    >
      {keys.map((key, i) => (
        <div
          key={i}
          className="px-4 py-2 bg-gray-800 border border-gray-600 rounded-lg text-white text-base font-mono shadow-lg"
        >
          {key}
        </div>
      ))}
    </div>
  );
};
