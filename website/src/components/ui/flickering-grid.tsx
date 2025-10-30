import { useEffect, useRef, useState } from "react";

interface FlickeringGridProps {
  squareSize?: number;
  gridGap?: number;
  flickerChance?: number;
  color?: string;
  width?: number;
  height?: number;
  className?: string;
  maxOpacity?: number;
}

export function FlickeringGrid({
  squareSize = 4,
  gridGap = 6,
  flickerChance = 0.3,
  color = "rgb(99, 102, 241)",
  width,
  height,
  className,
  maxOpacity = 0.3,
}: FlickeringGridProps) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [dimensions, setDimensions] = useState({ width: 0, height: 0 });

  useEffect(() => {
    const updateDimensions = () => {
      if (canvasRef.current) {
        const parent = canvasRef.current.parentElement;
        if (parent) {
          setDimensions({
            width: width || parent.clientWidth,
            height: height || parent.clientHeight,
          });
        }
      }
    };

    updateDimensions();
    window.addEventListener("resize", updateDimensions);
    return () => window.removeEventListener("resize", updateDimensions);
  }, [width, height]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;

    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    const cols = Math.floor(dimensions.width / (squareSize + gridGap));
    const rows = Math.floor(dimensions.height / (squareSize + gridGap));

    const squares: { opacity: number; targetOpacity: number; flickering: boolean }[][] = [];

    for (let i = 0; i < rows; i++) {
      squares[i] = [];
      for (let j = 0; j < cols; j++) {
        squares[i][j] = {
          opacity: Math.random() * maxOpacity,
          targetOpacity: 0,
          flickering: false,
        };
      }
    }

    let animationFrameId: number;

    const render = () => {
      ctx.clearRect(0, 0, dimensions.width, dimensions.height);

      for (let i = 0; i < rows; i++) {
        for (let j = 0; j < cols; j++) {
          const square = squares[i][j];

          if (!square.flickering && Math.random() < flickerChance) {
            square.flickering = true;
            square.targetOpacity = Math.random() * maxOpacity;
          }

          if (square.flickering) {
            const diff = square.targetOpacity - square.opacity;
            square.opacity += diff * 0.1;

            if (Math.abs(diff) < 0.01) {
              square.opacity = square.targetOpacity;
              square.flickering = false;
              square.targetOpacity = 0;
            }
          } else {
            square.opacity *= 0.95;
          }

          if (square.opacity > 0.01) {
            ctx.fillStyle = color.replace("rgb", "rgba").replace(")", `, ${square.opacity})`);
            ctx.fillRect(
              j * (squareSize + gridGap),
              i * (squareSize + gridGap),
              squareSize,
              squareSize
            );
          }
        }
      }

      animationFrameId = requestAnimationFrame(render);
    };

    render();

    return () => {
      cancelAnimationFrame(animationFrameId);
    };
  }, [dimensions, squareSize, gridGap, flickerChance, color, maxOpacity]);

  return (
    <canvas
      ref={canvasRef}
      width={dimensions.width}
      height={dimensions.height}
      className={className}
    />
  );
}
