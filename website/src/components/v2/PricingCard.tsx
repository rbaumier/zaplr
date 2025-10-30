import { motion } from "framer-motion";
import { Check, Shield, Sparkles, Zap } from "lucide-react";

export function PricingCard() {
  const features = [
    "Unlimited keyboard navigation",
    "Fuzzy search algorithm",
    "Spatial navigation",
    "Icon recognition",
    "All future updates",
    "Priority email support",
  ];

  return (
    <div className="bg-slate-950 py-24 sm:py-32">
      <div className="mx-auto max-w-7xl px-6 lg:px-8">
        {/* Header */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="mx-auto max-w-2xl text-center mb-16"
        >
          <h2 className="text-4xl font-bold tracking-tight text-slate-50 sm:text-5xl">
            Simple, Transparent Pricing
          </h2>
          <p className="mt-6 text-lg text-slate-400">
            One-time payment. Lifetime access. No subscriptions.
          </p>
        </motion.div>

        {/* Pricing Card - Single Large Card */}
        <motion.div
          initial={{ opacity: 0, scale: 0.95 }}
          whileInView={{ opacity: 1, scale: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="mx-auto max-w-4xl"
        >
          <div className="relative rounded-3xl border-2 border-indigo-500/50 bg-gradient-to-br from-slate-900 via-slate-900/95 to-slate-950 p-12 shadow-2xl shadow-indigo-500/20 outline outline-1 outline-white/5">
            {/* Animated Glow */}
            <motion.div
              className="absolute inset-0 rounded-3xl -z-10"
              style={{
                boxShadow: '0 0 80px rgba(99, 102, 241, 0.3)',
              }}
              animate={{
                opacity: [0.3, 0.5, 0.3],
              }}
              transition={{
                duration: 3,
                repeat: Infinity,
                ease: "easeInOut",
              }}
            />

            {/* Badge */}
            <div className="flex justify-center">
              <div className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-indigo-500/10 border-2 border-indigo-500/30">
                <Sparkles className="w-4 h-4 text-indigo-400" />
                <span className="text-sm font-bold uppercase tracking-wider text-indigo-400">
                  Lifetime License
                </span>
              </div>
            </div>

            {/* Main Content Grid */}
            <div className="mt-8 grid md:grid-cols-2 gap-12 items-center">
              {/* Left - Price */}
              <div className="text-center md:text-left">
                <div className="flex items-baseline justify-center md:justify-start gap-4">
                  <span className="text-8xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-violet-600 md:text-9xl">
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

                {/* CTA Button */}
                <a
                  href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                  target="_blank"
                  rel="noopener noreferrer"
                  className="mt-8 group relative w-full flex gap-3 justify-center items-center px-10 py-6 text-2xl font-bold text-white bg-gradient-to-r from-indigo-600 to-violet-600 rounded-2xl transition-all duration-300 hover:from-indigo-700 hover:to-violet-700 hover:shadow-2xl hover:shadow-indigo-500/50 hover:scale-105"
                >
                  <Zap className="w-7 h-7" />
                  Buy Now
                  <span className="opacity-0 transition-all group-hover:opacity-100 group-hover:translate-x-2">
                    →
                  </span>
                </a>
              </div>

              {/* Right - Features */}
              <div className="space-y-4">
                {features.map((feature, index) => (
                  <motion.div
                    key={index}
                    initial={{ opacity: 0, x: 20 }}
                    whileInView={{ opacity: 1, x: 0 }}
                    viewport={{ once: true }}
                    transition={{ delay: 0.1 + index * 0.05 }}
                    className="flex items-start gap-4 p-4 rounded-xl bg-white/5 border border-indigo-500/10 backdrop-blur-sm"
                  >
                    <div className="flex items-center justify-center w-6 h-6 rounded-full bg-indigo-500/20 shrink-0 mt-0.5">
                      <Check className="w-4 h-4 text-indigo-400" />
                    </div>
                    <p className="font-semibold text-slate-50 text-base">{feature}</p>
                  </motion.div>
                ))}
              </div>
            </div>

            {/* Money-back guarantee */}
            <div className="flex items-center justify-center gap-3 mt-12 pt-8 border-t border-white/5">
              <Shield className="w-5 h-5 text-indigo-400" />
              <span className="text-sm text-slate-400">
                30-day money-back guarantee • No questions asked
              </span>
            </div>
          </div>
        </motion.div>

        {/* Free Trial CTA */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.4 }}
          className="mx-auto max-w-2xl mt-12 text-center"
        >
          <div className="p-8 rounded-2xl border bg-slate-900/50 border-slate-800 backdrop-blur-xl">
            <h3 className="mb-4 text-2xl font-bold text-slate-50">
              Try It Free First
            </h3>
            <p className="mb-6 text-slate-400">
              Get 15 days of full access, no credit card required
            </p>
            <a
              href="/downloads/ZAPLR.dmg"
              download
              className="inline-flex gap-3 items-center px-8 py-4 text-lg font-semibold text-white bg-slate-800 rounded-xl transition-all duration-200 hover:bg-slate-700 hover:scale-105"
            >
              Download Free Trial
            </a>
          </div>
        </motion.div>
      </div>
    </div>
  );
}
