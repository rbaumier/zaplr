import { motion } from "framer-motion";
import { Check, Download, Shield } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { TextReveal } from "./AnimatedText";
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
    <AnimatedSection className="px-6 py-32 bg-gradient-to-b from-[#0f0f0f] to-[#0a0a0a]">
      <div className="mx-auto max-w-5xl">
        {/* Header */}
        <div className="mb-16 text-center">
          <TextReveal>
            <h2 className="mb-4 text-4xl font-bold text-white md:text-5xl">
              Simple, Transparent Pricing
            </h2>
          </TextReveal>
          <TextReveal delay={0.2}>
            <p className="mx-auto max-w-2xl text-xl text-gray-400">
              One-time payment. Lifetime access. No subscriptions.
            </p>
          </TextReveal>
        </div>

        {/* Pricing Cards */}
        <div className="grid gap-8 md:grid-cols-2">
          {/* Free Trial Card */}
          <motion.div
            initial={{ opacity: 0, y: 30 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.2, duration: 0.6 }}
            className="flex flex-col p-8 rounded-2xl border bg-gray-900/50 border-gray-800"
          >
            <div className="mb-6">
              <h3 className="mb-2 text-2xl font-bold text-white">
                Free Trial
              </h3>
              <div className="flex gap-2 items-baseline">
                <span className="text-5xl font-bold text-white">$0</span>
                <span className="text-gray-500">for 15 days</span>
              </div>
            </div>

            <ul className="flex-1 mb-8 space-y-3">
              <li className="flex gap-3 items-start text-gray-300">
                <Check className="mt-1 w-5 h-5 text-green-500 shrink-0" />
                <span>Full access to all features</span>
              </li>
              <li className="flex gap-3 items-start text-gray-300">
                <Check className="mt-1 w-5 h-5 text-green-500 shrink-0" />
                <span>No credit card required</span>
              </li>
              <li className="flex gap-3 items-start text-gray-300">
                <Check className="mt-1 w-5 h-5 text-green-500 shrink-0" />
                <span>Email support</span>
              </li>
            </ul>

            <AnimatedButton
              href="/downloads/ZAPLR.dmg"
              download
              className="flex gap-3 justify-center items-center px-8 py-4 text-lg font-semibold text-white bg-gray-800 rounded-xl transition-all duration-200 group hover:bg-gray-700"
            >
              <Download className="w-5 h-5" />
              Try for Free
            </AnimatedButton>
          </motion.div>

          {/* License Card (Highlighted) */}
          <motion.div
            initial={{ opacity: 0, y: 30 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.3, duration: 0.6 }}
            className="relative flex flex-col p-8 rounded-2xl border-2 shadow-2xl bg-gradient-to-br from-orange-500/10 to-orange-600/5 border-orange-500 shadow-orange-500/20"
          >
            {/* Popular badge */}
            <div className="absolute -top-4 left-1/2 -translate-x-1/2 px-4 py-1 text-sm font-semibold text-white bg-orange-500 rounded-full">
              Most Popular
            </div>

            <div className="mb-6">
              <h3 className="mb-2 text-2xl font-bold text-white">
                Lifetime License
              </h3>
              <div className="flex gap-2 items-baseline">
                <span className="text-5xl font-bold text-white">$29</span>
                <span className="text-gray-500">one-time</span>
              </div>
              <p className="mt-2 text-sm text-gray-400">
                Pay once, use forever
              </p>
            </div>

            <ul className="flex-1 mb-8 space-y-3">
              {features.map((feature, index) => (
                <motion.li
                  key={index}
                  initial={{ opacity: 0, x: -10 }}
                  whileInView={{ opacity: 1, x: 0 }}
                  viewport={{ once: true }}
                  transition={{ delay: 0.4 + index * 0.05 }}
                  className="flex gap-3 items-start text-gray-300"
                >
                  <Check className="mt-1 w-5 h-5 text-orange-500 shrink-0" />
                  <span>{feature}</span>
                </motion.li>
              ))}
            </ul>

            <AnimatedButton
              href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
              target="_blank"
              rel="noopener noreferrer"
              className="flex gap-3 justify-center items-center px-8 py-4 text-lg font-semibold text-white bg-orange-500 rounded-xl transition-all duration-200 group hover:bg-orange-600 hover:shadow-2xl hover:shadow-orange-500/50"
            >
              Buy License
              <span className="opacity-0 transition-opacity group-hover:opacity-100">
                →
              </span>
            </AnimatedButton>
          </motion.div>
        </div>

        {/* Money-back guarantee */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.6, duration: 0.6 }}
          className="flex flex-col gap-4 justify-center items-center mt-12 text-center md:flex-row"
        >
          <div className="flex gap-2 items-center px-6 py-3 text-sm font-semibold text-gray-400 bg-gray-900/50 rounded-full border border-gray-800">
            <Shield className="w-4 h-4 text-green-500" />
            <span>30-day money-back guarantee</span>
          </div>
          <p className="text-sm text-gray-500">
            Not happy? Get a full refund, no questions asked
          </p>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
