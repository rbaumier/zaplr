import { motion, useScroll, useTransform } from "framer-motion";
import { Keyboard, Search, Check, ArrowDown } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { TextReveal } from "./AnimatedText";
import { useRef } from "react";

export function HowItWorks() {
  const containerRef = useRef<HTMLDivElement>(null);
  const { scrollYProgress } = useScroll({
    target: containerRef,
    offset: ["start end", "end start"]
  });

  const steps = [
    {
      icon: Keyboard,
      title: "Press ⌘+K",
      description: "Activate Zaplr from anywhere with your custom keyboard shortcut. Works across all macOS applications.",
      color: "indigo",
      gradient: "from-indigo-500 to-violet-600",
    },
    {
      icon: Search,
      title: "Type what you want",
      description: "Our intelligent fuzzy search instantly finds what you're looking for. No need for perfect spelling or exact matches.",
      color: "violet",
      gradient: "from-violet-400 to-purple-600",
    },
    {
      icon: Check,
      title: "Hit Enter, done",
      description: "That's it. Navigate anywhere without ever touching your mouse. Pure keyboard efficiency.",
      color: "indigo",
      gradient: "from-indigo-600 to-violet-600",
    },
  ];

  return (
    <AnimatedSection className="relative px-6 py-32 bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950 overflow-hidden">
      {/* Background Pattern */}
      <div className="absolute inset-0 opacity-5">
        <div className="absolute inset-0" style={{
          backgroundImage: 'radial-gradient(circle at 2px 2px, white 1px, transparent 0)',
          backgroundSize: '40px 40px'
        }}></div>
      </div>

      <div ref={containerRef} className="relative mx-auto max-w-5xl">
        {/* Header */}
        <div className="mb-24 text-center">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
          >
            <h2 className="mb-6 text-5xl font-bold text-slate-50 md:text-6xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
              How It Works
            </h2>
            <p className="mx-auto max-w-2xl text-xl text-slate-400">
              Three steps to keyboard mastery. It's literally that simple.
            </p>
          </motion.div>
        </div>

        {/* Vertical Timeline */}
        <div className="relative">
          {/* Vertical Line */}
          <div className="absolute left-1/2 top-0 bottom-0 w-0.5 bg-gradient-to-b from-indigo-500 via-violet-500 to-purple-500 opacity-20 -translate-x-1/2"></div>

          {/* Steps */}
          <div className="space-y-32">
            {steps.map((step, index) => {
              const isEven = index % 2 === 0;

              return (
                <motion.div
                  key={index}
                  initial={{ opacity: 0, y: 50 }}
                  whileInView={{ opacity: 1, y: 0 }}
                  viewport={{ once: true, margin: "-100px" }}
                  transition={{ duration: 0.6, delay: index * 0.2 }}
                  className="relative"
                >
                  {/* Center Node */}
                  <div className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 z-10">
                    <motion.div
                      className={`relative w-20 h-20 rounded-full bg-gradient-to-br ${step.gradient} flex items-center justify-center shadow-2xl`}
                      whileHover={{ scale: 1.2, rotate: 180 }}
                      transition={{ type: "spring", stiffness: 300 }}
                    >
                      <step.icon className="w-10 h-10 text-white" />

                      {/* Glow */}
                      <motion.div
                        className={`absolute inset-0 rounded-full bg-gradient-to-br ${step.gradient} blur-xl opacity-50`}
                        animate={{
                          scale: [1, 1.3, 1],
                          opacity: [0.5, 0.8, 0.5]
                        }}
                        transition={{
                          duration: 2,
                          repeat: Infinity,
                          ease: "easeInOut"
                        }}
                      ></motion.div>
                    </motion.div>
                  </div>

                  {/* Content Card */}
                  <div className={`grid md:grid-cols-2 gap-8 items-center ${isEven ? '' : 'md:flex-row-reverse'}`}>
                    {/* Left/Right Content */}
                    <div className={`${isEven ? 'md:text-right md:pr-16' : 'md:pl-16 md:col-start-2'}`}>
                      <motion.div
                        className="inline-block"
                        whileHover={{ x: isEven ? -10 : 10 }}
                        transition={{ type: "spring", stiffness: 300 }}
                      >
                        <div className="inline-flex items-center gap-2 px-3 py-1 mb-4 text-sm font-bold tracking-wider uppercase rounded-full bg-slate-900/50 border border-slate-700/50">
                          <span className={`text-${step.color}-400`}>Step {index + 1}</span>
                        </div>

                        <h3 className="mb-4 text-4xl font-bold text-slate-50" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                          {step.title}
                        </h3>

                        <p className="text-lg text-slate-400 leading-relaxed">
                          {step.description}
                        </p>
                      </motion.div>
                    </div>

                    {/* Spacer for opposite side */}
                    <div className={`hidden md:block ${isEven ? 'md:col-start-2' : ''}`}></div>
                  </div>

                  {/* Arrow to next step */}
                  {index < steps.length - 1 && (
                    <motion.div
                      className="absolute left-1/2 -bottom-16 -translate-x-1/2"
                      animate={{ y: [0, 10, 0] }}
                      transition={{ duration: 2, repeat: Infinity, ease: "easeInOut" }}
                    >
                      <ArrowDown className="w-6 h-6 text-slate-600" />
                    </motion.div>
                  )}
                </motion.div>
              );
            })}
          </div>
        </div>

        {/* Bottom CTA */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.8, duration: 0.6 }}
          className="mt-32 text-center"
        >
          <div className="inline-block p-8 rounded-3xl border bg-slate-900/50 border-slate-700/50 backdrop-blur-sm">
            <p className="text-2xl text-slate-300">
              Most users become productive in{" "}
              <span className="font-bold text-indigo-400">under 5 minutes</span>
            </p>
          </div>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
