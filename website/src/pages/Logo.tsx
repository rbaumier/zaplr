export function Logo() {
  // Pixel size for the 3-column grid
  const pixelSize = 60;
  const borderSize = 5;

  // Define which pixels are active for the Z shape (4 rows x 3 columns)
  const zPattern = [
    [1, 1, 1],
    [0, 0, 1],
    [1, 0, 0],
    [1, 1, 1],
  ];

  return (
    <div className="min-h-screen bg-black flex items-center justify-center p-8">
      <div className="text-center">
        <h1 className="text-white text-2xl font-bold mb-8">Zaplr Logo</h1>

        <svg
          width={pixelSize * 3}
          height={pixelSize * 4 + borderSize}
          viewBox={`0 0 ${pixelSize * 3} ${pixelSize * 4 + borderSize}`}
          xmlns="http://www.w3.org/2000/svg"
          className="mx-auto"
        >
          {/* Background */}
          <rect
            x="0"
            y="0"
            width={pixelSize * 3}
            height={pixelSize * 4}
            fill="black"
          />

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

                  {/* Bottom border (dropshadow effect like the button) */}
                  <rect
                    x={x}
                    y={y + pixelSize}
                    width={pixelSize}
                    height={borderSize}
                    fill="#9ca3af"
                    opacity="1"
                  />
                </g>
              );
            })
          )}

          {/* Global bottom border for entire logo */}
          <rect
            x="0"
            y={pixelSize * 4}
            width={pixelSize * 3}
            height={borderSize}
            fill="#9ca3af"
            opacity="1"
          />
        </svg>

        <div className="mt-12 space-y-4">
          <p className="text-gray-400 text-sm">
            3-column pixelated Z with bottom border effect
          </p>

          {/* Download buttons */}
          <div className="flex gap-4 justify-center">
            <button
              onClick={() => {
                const svg = document.querySelector("svg");
                if (!svg) return;
                const svgData = new XMLSerializer().serializeToString(svg);
                const blob = new Blob([svgData], { type: "image/svg+xml" });
                const url = URL.createObjectURL(blob);
                const link = document.createElement("a");
                link.href = url;
                link.download = "zaplr-logo.svg";
                link.click();
                URL.revokeObjectURL(url);
              }}
              className="px-4 py-2 bg-white text-black text-sm font-semibold hover:bg-gray-200 transition-all border-b-[3px] border-gray-400 active:border-b-0 active:translate-y-[3px] active:pb-[calc(0.5rem+3px)]"
            >
              Download SVG
            </button>

            <button
              onClick={() => {
                const svg = document.querySelector("svg");
                if (!svg) return;
                const canvas = document.createElement("canvas");
                canvas.width = pixelSize * 3 * 2; // 2x for better quality
                canvas.height = (pixelSize * 4 + borderSize) * 2;
                const ctx = canvas.getContext("2d");
                if (!ctx) return;
                const svgData = new XMLSerializer().serializeToString(svg);
                const img = new Image();
                const blob = new Blob([svgData], { type: "image/svg+xml" });
                const url = URL.createObjectURL(blob);
                img.onload = () => {
                  ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
                  canvas.toBlob((pngBlob) => {
                    if (!pngBlob) return;
                    const pngUrl = URL.createObjectURL(pngBlob);
                    const link = document.createElement("a");
                    link.href = pngUrl;
                    link.download = "zaplr-logo.png";
                    link.click();
                    URL.revokeObjectURL(pngUrl);
                  });
                  URL.revokeObjectURL(url);
                };
                img.src = url;
              }}
              className="px-4 py-2 bg-white/10 text-white text-sm font-semibold hover:bg-white/20 transition-all border-b-[3px] border-gray-700 active:border-b-0 active:translate-y-[3px] active:pb-[calc(0.5rem+3px)]"
            >
              Download PNG
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
