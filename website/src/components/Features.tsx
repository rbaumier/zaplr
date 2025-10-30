import { motion } from "framer-motion";
import { Search, Navigation, Eye, Zap, Brain } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";

export function Features() {
  const features = [
    {
      icon: Search,
      title: "Fuzzy Search",
      description: "Type an approximation, we find it. Typos, reversed letters, missing characters - no problem.",
      video: "/records/fuzzy.mp4",
      gradient: "from-indigo-500 to-violet-600",
      size: "large", // Takes 2 columns
    },
    {
      icon: Navigation,
      title: "Spatial Navigation",
      description: "Move logically and intuitively through your interface with arrow keys.",
      video: "/records/spatial.mp4",
      gradient: "from-indigo-400 to-indigo-600",
      size: "medium",
    },
    {
      icon: Eye,
      title: "Icon Recognition",
      description: "Descriptive labels appear on icons when you activate Zaplr.",
      video: "/records/icons.mp4",
      gradient: "from-violet-500 to-purple-500",
      size: "medium",
    },
    {
      icon: Brain,
      title: "Zero Cognitive Load",
      description: "Stay in flow state. No visual scanning, no context switching, pure focus.",
      video: "/records/cognitive-load.mp4",
      gradient: "from-indigo-600 to-violet-600",
      size: "large", // Takes 2 columns
    },
    {
      icon: Zap,
      title: "Lightning Fast",
      description: "Built in Rust with <10ms response time.",
      video: "/records/intuitive.mp4",
      gradient: "from-violet-500 to-violet-600",
      size: "small",
    },
  ];

  return (
    <AnimatedSection className="relative px-6 py-32 bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950 overflow-hidden">
      {/* Background Glow */}
      <div className="absolute inset-0 opacity-20">
        <motion.div
          className="absolute top-1/4 right-1/4 w-[500px] h-[500px] bg-indigo-500/10 rounded-full blur-[120px]"
          animate={{
            x: [0, 100, 0],
            y: [0, 50, 0],
            scale: [1, 1.2, 1],
          }}
          transition={{
            duration: 10,
            repeat: Infinity,
            ease: "easeInOut",
          }}
        />
        <motion.div
          className="absolute bottom-1/4 left-1/4 w-[400px] h-[400px] bg-violet-500/10 rounded-full blur-[120px]"
          animate={{
            x: [0, -80, 0],
            y: [0, -60, 0],
            scale: [1, 1.3, 1],
          }}
          transition={{
            duration: 12,
            repeat: Infinity,
            ease: "easeInOut",
          }}
        />
      </div>

      <div className="relative z-10 mx-auto max-w-7xl">
        {/* Header */}
        <div className="mb-20 text-center">
          <motion.h2
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="mb-6 text-5xl font-bold text-slate-50 md:text-6xl"
            style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
          >
            Superpowers for{" "}
            <span className="text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-purple-400">
              Keyboard Warriors
            </span>
          </motion.h2>
          <motion.p
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.1 }}
            className="mx-auto max-w-2xl text-xl text-slate-400"
          >
            Navigate macOS at the speed of thought with features designed for flow state
          </motion.p>
        </div>

        {/* Bento Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 auto-rows-[280px]">
          {features.map((feature, index) => {
            const Icon = feature.icon;
            const colSpan = feature.size === "large" ? "lg:col-span-2" :
                           feature.size === "small" ? "lg:col-span-1" :
                           "lg:col-span-1";
            const rowSpan = feature.size === "large" ? "lg:row-span-2" : "lg:row-span-1";

            return (
              <motion.div
                key={index}
                initial={{ opacity: 0, y: 30 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ delay: index * 0.1, duration: 0.6 }}
                className={`${colSpan} ${rowSpan} group`}
              >
                <motion.div
                  whileHover={{
                    scale: 1.02,
                    rotateX: 2,
                    rotateY: 2,
                  }}
                  transition={{
                    type: "spring",
                    stiffness: 300,
                    damping: 20,
                  }}
                  className="relative h-full rounded-3xl overflow-hidden border-2 border-transparent bg-gradient-to-br from-slate-900/90 to-slate-800/90 backdrop-blur-xl"
                  style={{
                    transformStyle: "preserve-3d",
                  }}
                >
                  {/* Video Background */}
                  <div className="absolute inset-0 opacity-30 group-hover:opacity-50 transition-opacity duration-500">
                    <video
                      autoPlay
                      loop
                      muted
                      playsInline
                      className="w-full h-full object-cover"
                    >
                      <source src={feature.video} type="video/mp4" />
                    </video>
                    {/* Gradient overlay on video */}
                    <div className={`absolute inset-0 bg-gradient-to-br ${feature.gradient} opacity-20`}></div>
                  </div>

                  {/* Animated Border Gradient */}
                  <motion.div
                    className={`absolute inset-0 rounded-3xl bg-gradient-to-r ${feature.gradient} opacity-0 group-hover:opacity-100 transition-opacity duration-300`}
                    style={{
                      padding: "2px",
                      WebkitMask: "linear-gradient(#fff 0 0) content-box, linear-gradient(#fff 0 0)",
                      WebkitMaskComposite: "xor",
                      maskComposite: "exclude",
                    }}
                  />

                  {/* Grain texture */}
                  <div className="absolute inset-0 grain opacity-40" />

                  {/* Content */}
                  <div className="relative z-10 h-full p-8 flex flex-col justify-end">
                    {/* Icon */}
                    <motion.div
                      className={`inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-gradient-to-br ${feature.gradient} mb-4 shadow-lg`}
                      whileHover={{
                        rotate: 360,
                        scale: 1.1,
                      }}
                      transition={{
                        type: "spring",
                        stiffness: 200,
                        damping: 10,
                      }}
                    >
                      <Icon className="w-7 h-7 text-white" />
                    </motion.div>

                    {/* Title */}
                    <h3
                      className="text-2xl font-bold text-slate-50 mb-2"
                      style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
                    >
                      {feature.title}
                    </h3>

                    {/* Description */}
                    <p className="text-slate-300 leading-relaxed">
                      {feature.description}
                    </p>

                    {/* Hover glow effect */}
                    <motion.div
                      className={`absolute inset-0 bg-gradient-to-br ${feature.gradient} opacity-0 group-hover:opacity-10 transition-opacity duration-300 rounded-3xl`}
                      animate={{
                        scale: [1, 1.05, 1],
                      }}
                      transition={{
                        duration: 3,
                        repeat: Infinity,
                        ease: "easeInOut",
                      }}
                    />
                  </div>

                  {/* Shine effect on hover */}
                  <motion.div
                    className="absolute inset-0 opacity-0 group-hover:opacity-20 transition-opacity duration-500"
                    style={{
                      background: "linear-gradient(45deg, transparent 30%, rgba(255, 255, 255, 0.3) 50%, transparent 70%)",
                      backgroundSize: "200% 200%",
                    }}
                    animate={{
                      backgroundPosition: ["0% 0%", "100% 100%"],
                    }}
                    transition={{
                      duration: 2,
                      repeat: Infinity,
                      repeatType: "reverse",
                    }}
                  />
                </motion.div>
              </motion.div>
            );
          })}
        </div>

        {/* Bottom Stats */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.8 }}
          className="mt-20 grid grid-cols-2 md:grid-cols-4 gap-6"
        >
          {[
            { label: "Response Time", value: "<10ms" },
            { label: "Written In", value: "Rust" },
            { label: "Cognitive Load", value: "Zero" },
            { label: "Muscle Memory", value: "100%" },
          ].map((stat, i) => (
            <motion.div
              key={i}
              initial={{ opacity: 0, scale: 0.8 }}
              whileInView={{ opacity: 1, scale: 1 }}
              viewport={{ once: true }}
              transition={{ delay: 0.9 + i * 0.1 }}
              className="p-6 rounded-2xl bg-slate-900/50 border border-slate-800/50 backdrop-blur-sm text-center"
            >
              <div className="text-3xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 to-violet-400 mb-2">
                {stat.value}
              </div>
              <div className="text-sm text-slate-400">{stat.label}</div>
            </motion.div>
          ))}
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
