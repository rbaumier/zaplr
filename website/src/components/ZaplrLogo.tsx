interface ZaplrLogoProps {
  size?: number;
  showBorder?: boolean;
}

export function ZaplrLogo({ size = 32, showBorder = true }: ZaplrLogoProps) {
  // Calculate pixel size based on total size (3 columns)
  const pixelSize = size / 3;
  const borderSize = showBorder ? Math.max(2, Math.floor(size / 32)) : 0;

  // Define which pixels are active for the Z shape (4 rows x 3 columns)
  const zPattern = [
    [1, 1, 1],
    [0, 0, 1],
    [1, 0, 0],
    [1, 1, 1],
  ];

  const height = pixelSize * 4 + borderSize;

  return (
    <svg
      width={size}
      height={height}
      viewBox={`0 0 ${size} ${height}`}
      xmlns="http://www.w3.org/2000/svg"
      className="inline-block"
      aria-label="Zaplr Logo"
      role="img"
    >
      <title>Zaplr Logo</title>
      {/* Background */}
      <rect x="0" y="0" width={size} height={pixelSize * 4} fill="black" />

      {/* Render each pixel of the Z */}
      {zPattern.map((row, rowIndex) =>
        row.map((isActive, colIndex) => {
          if (!isActive) return null;

          const x = colIndex * pixelSize;
          const y = rowIndex * pixelSize;

          return (
            <g key={`${rowIndex}-${colIndex}`}>
              {/* White pixel */}
              <rect
                x={x}
                y={y}
                width={pixelSize}
                height={pixelSize}
                fill="white"
              />

              {/* Bottom border per pixel */}
              {showBorder && (
                <rect
                  x={x}
                  y={y + pixelSize}
                  width={pixelSize}
                  height={borderSize}
                  fill="#9ca3af"
                  opacity="1"
                />
              )}
            </g>
          );
        })
      )}

      {/* Global bottom border */}
      {showBorder && (
        <rect
          x="0"
          y={pixelSize * 4}
          width={size}
          height={borderSize}
          fill="#9ca3af"
          opacity="1"
        />
      )}
    </svg>
  );
}
