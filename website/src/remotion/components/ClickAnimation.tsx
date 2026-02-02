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
      className="absolute rounded-full border-4 pointer-events-none"
      style={{
        left: x,
        top: y,
        width: 40,
        height: 40,
        borderColor: "#00c951",
        transform: `translate(-50%, -50%) scale(${scale})`,
        opacity,
      }}
    />
  );
};
