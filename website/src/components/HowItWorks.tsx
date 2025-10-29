import { motion } from "framer-motion";
import { Keyboard, Search, Check } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { TextReveal } from "./AnimatedText";

export function HowItWorks() {
  const steps = [
    {
      icon: Keyboard,
      title: "Press ⌘+K",
      description: "Activate Zaplr with your keyboard shortcut",
      color: "from-orange-500 to-orange-600",
    },
    {
      icon: Search,
      title: "Type what you want",
      description: "Fuzzy search finds it instantly",
      color: "from-blue-400 to-blue-500",
    },
    {
      icon: Check,
      title: "Hit Enter, done",
      description: "Navigate without touching your mouse",
      color: "from-green-400 to-green-500",
    },
  ];

  return (
    <AnimatedSection className="px-6 py-24 bg-gradient-to-b from-[#0a0a0a] via-[#0f0f0f] to-[#0a0a0a]">
      <div className="mx-auto max-w-6xl">
        <div className="mb-16 text-center">
          <TextReveal>
            <h2 className="mb-4 text-4xl font-bold text-white md:text-5xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
              How It Works
            </h2>
          </TextReveal>
          <TextReveal delay={0.2}>
            <p className="mx-auto max-w-2xl text-xl text-gray-400">
              Three simple steps to keyboard mastery
            </p>
          </TextReveal>
        </div>

        <div className="grid gap-8 md:grid-cols-3">
          {steps.map((step, index) => (
            <motion.div
              key={index}
              initial={{ opacity: 0, y: 30 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ delay: index * 0.2, duration: 0.6 }}
              className="relative"
            >
              {/* Connector line (except for last step) */}
              {index < steps.length - 1 && (
                <div className="hidden absolute top-16 left-1/2 w-full h-0.5 bg-gradient-to-r from-gray-700 to-transparent md:block" />
              )}

              {/* Step card with 3D tilt */}
              <motion.div
                className="relative flex flex-col items-center p-8 text-center rounded-2xl border bg-gray-900/50 border-gray-800 backdrop-blur-sm grain overflow-hidden group"
                whileHover={{
                  y: -10,
                  rotateX: 5,
                  rotateY: 5,
                  scale: 1.02,
                }}
                transition={{
                  type: "spring",
                  stiffness: 300,
                  damping: 20
                }}
                style={{ transformStyle: "preserve-3d" }}
              >
                {/* Step number */}
                <div className="absolute -top-4 left-1/2 -translate-x-1/2 flex justify-center items-center w-8 h-8 text-sm font-bold text-white bg-gray-900 rounded-full border-2 border-gray-700">
                  {index + 1}
                </div>

                {/* Glow effect on hover */}
                <div className={`absolute inset-0 opacity-0 group-hover:opacity-20 transition-opacity duration-300 rounded-2xl bg-gradient-to-br ${step.color} blur-xl`}></div>

                {/* Icon */}
                <motion.div
                  className={`relative z-10 mb-6 inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-gradient-to-br ${step.color} shadow-lg`}
                  whileHover={{ scale: 1.15, rotate: 10 }}
                  transition={{ type: "spring", stiffness: 400 }}
                >
                  <step.icon className="w-8 h-8 text-white" />
                </motion.div>

                {/* Title */}
                <h3 className="relative z-10 mb-3 text-2xl font-bold text-white" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                  {step.title}
                </h3>

                {/* Description */}
                <p className="relative z-10 text-gray-400">{step.description}</p>
              </motion.div>
            </motion.div>
          ))}
        </div>

        {/* Bottom CTA */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.8, duration: 0.6 }}
          className="mt-12 text-center"
        >
          <p className="text-lg text-gray-400">
            Most users become productive in{" "}
            <span className="font-bold text-orange-500">under 5 minutes</span>
          </p>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
