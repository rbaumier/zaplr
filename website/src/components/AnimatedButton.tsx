import { motion } from "framer-motion";
import type { ReactNode } from "react";

interface AnimatedButtonProps {
  children: ReactNode;
  href?: string;
  download?: boolean;
  onClick?: () => void;
  className?: string;
  target?: string;
  rel?: string;
  style?: React.CSSProperties;
}

export function AnimatedButton({
  children,
  href,
  download,
  onClick,
  className = "",
  target,
  rel,
  style,
}: AnimatedButtonProps) {
  const Component = href ? motion.a : motion.button;

  return (
    <Component
      href={href}
      download={download}
      onClick={onClick}
      target={target}
      rel={rel}
      className={className}
      style={style}
      whileHover={{ scale: 1.05 }}
      whileTap={{ scale: 0.98 }}
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{
        duration: 0.3,
        type: "spring",
        stiffness: 400,
        damping: 17,
      }}
    >
      {children}
    </Component>
  );
}

export function MagneticButton({
  children,
  className = "",
}: {
  children: ReactNode;
  className?: string;
}) {
  return (
    <motion.div
      whileHover={{ scale: 1.1 }}
      whileTap={{ scale: 0.95 }}
      transition={{ type: "spring", stiffness: 400, damping: 17 }}
      className={className}
    >
      {children}
    </motion.div>
  );
}
