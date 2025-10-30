import { motion } from "framer-motion";
import { Check, Download, Shield, Sparkles, Zap, Star } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { AnimatedButton } from "./AnimatedButton";

export function Pricing() {
  const features = [
    "Unlimited keyboard navigation",
    "Fuzzy search algorithm",
    "Spatial navigation",
    "Icon recognition",
    "All future updates",
    "Priority email support",
  ];

  return (
    <AnimatedSection className="relative px-6 py-32 bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950 overflow-hidden">
      {/* Background Effects */}
      <div className="absolute inset-0 opacity-20">
        <motion.div
          className="absolute top-1/4 left-1/4 w-[500px] h-[500px] bg-indigo-500/10 rounded-full blur-[150px]"
          animate={{
            x: [0, 100, 0],
            y: [0, 50, 0],
            scale: [1, 1.2, 1],
          }}
          transition={{
            duration: 8,
            repeat: Infinity,
            ease: "easeInOut",
          }}
        />
        <motion.div
          className="absolute bottom-1/4 right-1/4 w-[400px] h-[400px] bg-violet-500/10 rounded-full blur-[150px]"
          animate={{
            x: [0, -80, 0],
            y: [0, -60, 0],
            scale: [1, 1.3, 1],
          }}
          transition={{
            duration: 10,
            repeat: Infinity,
            ease: "easeInOut",
          }}
        />
      </div>

      <div className="relative z-10 mx-auto max-w-6xl">
        {/* Header */}
        <div className="mb-20 text-center">
          <motion.h2
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="mb-6 text-5xl font-bold text-slate-50 md:text-6xl"
            style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
          >
            Simple, Transparent Pricing
          </motion.h2>
          <motion.p
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.1 }}
            className="mx-auto max-w-2xl text-xl text-slate-400"
          >
            One-time payment. Lifetime access. No subscriptions.
          </motion.p>
        </div>

        {/* Main Pricing Card - HUGE and Spectacular */}
        <motion.div
          initial={{ opacity: 0, scale: 0.95 }}
          whileInView={{ opacity: 1, scale: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="relative mx-auto max-w-4xl mb-16"
        >
          <motion.div
            whileHover={{ y: -10, scale: 1.02 }}
            transition={{ type: "spring", stiffness: 300, damping: 20 }}
            className="relative p-12 md:p-16 rounded-3xl border-2 border-indigo-500 shadow-2xl shadow-indigo-500/30 overflow-hidden bg-gradient-to-br from-slate-900 via-slate-800 to-slate-950"
          >
            {/* Animated Glow Effect */}
            <motion.div
              className="absolute inset-0 rounded-3xl"
              style={{
                boxShadow: '0 0 80px rgba(99, 102, 241, 0.4)',
              }}
              animate={{
                opacity: [0.3, 0.6, 0.3],
              }}
              transition={{
                duration: 2,
                repeat: Infinity,
              }}
            />

            {/* Animated Shine Effect */}
            <motion.div
              className="absolute inset-0 opacity-20"
              style={{
                background: "linear-gradient(45deg, transparent 30%, rgba(99, 102, 241, 0.4) 50%, transparent 70%)",
                backgroundSize: "200% 200%",
              }}
              animate={{
                backgroundPosition: ["0% 0%", "100% 100%"],
              }}
              transition={{
                duration: 3,
                repeat: Infinity,
                repeatType: "reverse",
              }}
            />

            {/* Grain */}
            <div className="absolute inset-0 grain opacity-40" />

            {/* Content */}
            <div className="relative z-10">
              {/* Badge */}
              <motion.div
                className="inline-flex items-center gap-2 px-4 py-2 mb-8 text-sm font-bold uppercase tracking-wider rounded-full bg-indigo-500/20 border-2 border-indigo-500"
                animate={{
                  boxShadow: [
                    "0 0 20px rgba(99, 102, 241, 0.3)",
                    "0 0 40px rgba(99, 102, 241, 0.6)",
                    "0 0 20px rgba(99, 102, 241, 0.3)",
                  ],
                }}
                transition={{
                  duration: 2,
                  repeat: Infinity,
                }}
              >
                <Sparkles className="w-4 h-4 text-indigo-400" />
                <span className="text-indigo-400">Most Popular</span>
              </motion.div>

              {/* Grid Layout */}
              <div className="grid md:grid-cols-2 gap-12 items-center">
                {/* Left Side - Price */}
                <div>
                  <h3 className="mb-6 text-4xl font-bold text-slate-50 md:text-5xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                    Lifetime License
                  </h3>

                  {/* Price - MASSIVE */}
                  <div className="mb-8">
                    <div className="flex items-baseline gap-3">
                      <span className="text-8xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-violet-600 md:text-9xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                        $29
                      </span>
                      <div className="flex flex-col">
                        <span className="text-2xl text-slate-500">USD</span>
                        <span className="text-sm text-slate-600">one-time</span>
                      </div>
                    </div>
                    <p className="mt-4 text-lg text-slate-400">
                      Pay once, use forever
                    </p>
                  </div>

                  {/* CTA Button - HUGE */}
                  <AnimatedButton
                    href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                    target="_blank"
                    rel="noopener noreferrer"
                    className="relative w-full flex gap-3 justify-center items-center px-10 py-6 text-2xl font-bold text-white bg-gradient-to-r from-indigo-600 to-violet-600 rounded-2xl transition-all duration-300 group hover:from-indigo-700 hover:to-violet-700 hover:shadow-2xl hover:shadow-indigo-500/50 hover:scale-105"
                    style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
                  >
                    <Zap className="w-7 h-7" />
                    Buy Now
                    <span className="opacity-0 transition-all group-hover:opacity-100 group-hover:translate-x-2">
                      →
                    </span>
                  </AnimatedButton>
                </div>

                {/* Right Side - Features */}
                <div className="space-y-4">
                  {features.map((feature, index) => (
                    <motion.div
                      key={index}
                      initial={{ opacity: 0, x: 20 }}
                      whileInView={{ opacity: 1, x: 0 }}
                      viewport={{ once: true }}
                      transition={{ delay: 0.3 + index * 0.1 }}
                      className="flex items-start gap-4 p-4 rounded-xl bg-white/5 border border-indigo-500/20 backdrop-blur-sm"
                    >
                      <div className="flex items-center justify-center w-8 h-8 rounded-full bg-indigo-500/20 shrink-0">
                        <Check className="w-5 h-5 text-indigo-400" />
                      </div>
                      <div>
                        <p className="font-semibold text-slate-50 text-lg">{feature}</p>
                      </div>
                    </motion.div>
                  ))}

                  {/* Additional Benefits */}
                  <motion.div
                    initial={{ opacity: 0, y: 20 }}
                    whileInView={{ opacity: 1, y: 0 }}
                    viewport={{ once: true }}
                    transition={{ delay: 0.9 }}
                    className="p-4 mt-4 rounded-xl bg-gradient-to-br from-indigo-500/10 to-violet-600/5 border border-indigo-500/20"
                  >
                    <div className="flex items-center gap-2 mb-2">
                      <Star className="w-4 h-4 text-indigo-400 fill-indigo-400" />
                      <h4 className="text-sm font-bold text-indigo-400 uppercase tracking-wider">Plus:</h4>
                    </div>
                    <ul className="space-y-1 text-sm text-slate-300">
                      <li>✓ Works across all macOS apps</li>
                      <li>✓ &lt;10ms response time</li>
                      <li>✓ Written in Rust</li>
                    </ul>
                  </motion.div>
                </div>
              </div>

              {/* Money-back guarantee - Inline */}
              <motion.div
                initial={{ opacity: 0 }}
                whileInView={{ opacity: 1 }}
                viewport={{ once: true }}
                transition={{ delay: 1 }}
                className="flex items-center justify-center gap-3 mt-8 pt-8 border-t border-white/10"
              >
                <Shield className="w-5 h-5 text-indigo-400" />
                <span className="text-sm text-slate-400">
                  30-day money-back guarantee • No questions asked
                </span>
              </motion.div>
            </div>

            {/* Corner Decorations */}
            <div className="absolute top-0 right-0 w-40 h-40 bg-gradient-to-br from-indigo-500/20 to-transparent blur-3xl" />
            <div className="absolute bottom-0 left-0 w-40 h-40 bg-gradient-to-tr from-violet-500/20 to-transparent blur-3xl" />
          </motion.div>
        </motion.div>

        {/* Free Trial CTA */}
        <motion.div
          initial={{ opacity: 0, y: 30 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.4 }}
          className="mx-auto max-w-2xl text-center"
        >
          <div className="p-8 rounded-2xl border bg-slate-900/50 border-slate-800 backdrop-blur-xl">
            <h3 className="mb-4 text-2xl font-bold text-slate-50" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
              Try It Free First
            </h3>
            <p className="mb-6 text-slate-400">
              Get 15 days of full access, no credit card required
            </p>

            <AnimatedButton
              href="/downloads/ZAPLR.dmg"
              download
              className="inline-flex gap-3 items-center px-8 py-4 text-lg font-semibold text-white bg-slate-800 rounded-xl transition-all duration-200 hover:bg-slate-700 hover:scale-105"
              style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
            >
              <Download className="w-5 h-5" />
              Download Free Trial
            </AnimatedButton>
          </div>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
