import type { CSSProperties } from "react";

export function VideoWithGradient({
  src,
  className = "",
  style,
}: {
  src: string;
  className?: string;
  style?: CSSProperties;
}) {
  return (
    <div
      className={`relative flex justify-center items-center  ${className}`}
      style={style}
    >
      <video
        src={src}
        className="w-full rounded-xl border border-gray-700 bg-gray-900/50"
        autoPlay
        muted
        loop
      />
    </div>
  );
}
