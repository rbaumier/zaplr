import { useEffect, useRef } from 'react';
import { motion } from 'framer-motion';

interface Star {
  x: number;
  y: number;
  z: number;
  px: number;
  py: number;
}

export function HyperspeedBackground() {
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    // Set canvas size
    const setCanvasSize = () => {
      canvas.width = window.innerWidth;
      canvas.height = window.innerHeight;
    };
    setCanvasSize();
    window.addEventListener('resize', setCanvasSize);

    // Stars configuration
    const numStars = 800;
    const stars: Star[] = [];
    const centerX = canvas.width / 2;
    const centerY = canvas.height / 2;
    const speed = 0.015;

    // Initialize stars
    for (let i = 0; i < numStars; i++) {
      stars.push({
        x: Math.random() * canvas.width - centerX,
        y: Math.random() * canvas.height - centerY,
        z: Math.random() * canvas.width,
        px: 0,
        py: 0
      });
    }

    // Animation loop
    let animationId: number;
    const animate = () => {
      ctx.fillStyle = 'rgba(10, 10, 10, 0.1)';
      ctx.fillRect(0, 0, canvas.width, canvas.height);

      stars.forEach((star) => {
        star.z -= speed * 100;

        if (star.z <= 0) {
          star.z = canvas.width;
          star.x = Math.random() * canvas.width - centerX;
          star.y = Math.random() * canvas.height - centerY;
        }

        const k = 128 / star.z;
        const px = star.x * k + centerX;
        const py = star.y * k + centerY;

        if (
          star.px !== 0 &&
          (px >= 0 && px <= canvas.width && py >= 0 && py <= canvas.height)
        ) {
          const size = (1 - star.z / canvas.width) * 2;
          const opacity = 1 - star.z / canvas.width;

          // Create gradient for trail effect
          const gradient = ctx.createLinearGradient(star.px, star.py, px, py);
          gradient.addColorStop(0, `rgba(251, 146, 60, ${opacity * 0.1})`);
          gradient.addColorStop(0.5, `rgba(251, 146, 60, ${opacity * 0.5})`);
          gradient.addColorStop(1, `rgba(251, 146, 60, ${opacity})`);

          ctx.strokeStyle = gradient;
          ctx.lineWidth = size;
          ctx.lineCap = 'round';

          ctx.beginPath();
          ctx.moveTo(star.px, star.py);
          ctx.lineTo(px, py);
          ctx.stroke();

          // Add glow effect for close stars
          if (star.z < canvas.width * 0.3) {
            ctx.fillStyle = `rgba(251, 146, 60, ${opacity * 0.8})`;
            ctx.beginPath();
            ctx.arc(px, py, size, 0, Math.PI * 2);
            ctx.fill();
          }
        }

        star.px = px;
        star.py = py;
      });

      animationId = requestAnimationFrame(animate);
    };

    animate();

    return () => {
      window.removeEventListener('resize', setCanvasSize);
      cancelAnimationFrame(animationId);
    };
  }, []);

  return (
    <motion.canvas
      ref={canvasRef}
      className="absolute inset-0 w-full h-full"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      transition={{ duration: 1 }}
      style={{ background: 'transparent' }}
    />
  );
}

// Alternative: CSS-based Hyperspeed (lighter weight)
export function HyperspeedCSS() {
  const lines = Array.from({ length: 50 }, (_, i) => i);

  return (
    <div className="absolute inset-0 overflow-hidden">
      {lines.map((i) => {
        const angle = (Math.PI * 2 * i) / lines.length;
        const delay = Math.random() * 2;
        const duration = 1 + Math.random() * 2;

        return (
          <motion.div
            key={i}
            className="absolute top-1/2 left-1/2 origin-left"
            style={{
              width: '2px',
              height: `${Math.random() * 100 + 50}px`,
              background: 'linear-gradient(90deg, transparent, rgba(251, 146, 60, 0.8), transparent)',
              transform: `rotate(${angle}rad)`,
            }}
            initial={{
              scaleX: 0,
              opacity: 0,
            }}
            animate={{
              scaleX: [0, 1, 1, 0],
              opacity: [0, 1, 1, 0],
              x: [0, Math.cos(angle) * 800],
              y: [0, Math.sin(angle) * 800],
            }}
            transition={{
              duration: duration,
              repeat: Infinity,
              delay: delay,
              ease: 'easeOut',
            }}
          />
        );
      })}
    </div>
  );
}
