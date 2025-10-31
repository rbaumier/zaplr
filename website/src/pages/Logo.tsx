import { ZaplrLogo } from "@/components/ZaplrLogo";

export function Logo() {
  const logoSize = 180; // 3 columns x 60px

  return (
    <div className="min-h-screen bg-black flex items-center justify-center p-8">
      <div className="text-center">
        <h1 className="text-white text-2xl font-bold mb-8">Zaplr Logo</h1>

        <div className="mx-auto inline-block">
          <ZaplrLogo size={logoSize} />
        </div>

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
                canvas.width = logoSize * 2; // 2x for better quality
                canvas.height = (logoSize * 4/3 + 5) * 2; // 4 rows / 3 columns ratio + border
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
