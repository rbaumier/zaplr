import { HeroSplit } from "@/components/v2/HeroSplit";
import { BentoFeatures } from "@/components/v2/BentoFeatures";
import { Header } from "@/components/v2/Header";
import Footer from "@/components/Footer";
import { motion } from "framer-motion";
import { Keyboard, Target, Zap, Check, ChevronDown } from "lucide-react";
import { useState } from "react";

export function HomeV2() {
  const [openFaq, setOpenFaq] = useState<number | null>(null);
  return (
    <div className="min-h-screen bg-slate-900">
      <Header />
      <HeroSplit />
      <BentoFeatures />

      {/* How It Works - Simplified */}
      <div className="bg-slate-900 py-24 sm:py-32 border-b border-white/5">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="text-center"
          >
            <h2 className="text-xl font-semibold text-white">
              Three Simple Steps
            </h2>
            <p className="text-xl text-gray-400">
              Keyboard mastery in minutes
            </p>
          </motion.div>

          <div className="mx-auto mt-16 grid max-w-5xl grid-cols-1 gap-8 sm:grid-cols-3">
            {[
              {
                icon: Keyboard,
                title: "Press ⌥+Z",
                description: "Activate anywhere with a simple shortcut",
              },
              {
                icon: Target,
                title: "Type what you want",
                description: "Fuzzy search finds it, typos and all",
              },
              {
                icon: Zap,
                title: "Hit Enter",
                description: "Navigate instantly, never touch your mouse",
              },
            ].map((step, index) => (
              <motion.div
                key={index}
                initial={{ opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ duration: 0.5, delay: index * 0.1 }}
                className="text-center"
              >
                <div className="mx-auto inline-flex bg-white/5 p-4 ring-1 ring-white/10">
                  <step.icon className="h-6 w-6 text-gray-400" />
                </div>
                <h3 className="mt-6 text-sm font-semibold text-white">
                  {step.title}
                </h3>
                <p className="text-sm text-gray-400">{step.description}</p>
              </motion.div>
            ))}
          </div>
        </div>
      </div>

      {/* Pricing - Minimal */}
      <div id="pricing" className="bg-slate-900 py-24 sm:py-32 border-b border-white/5">
        <div className="mx-auto max-w-7xl px-6 lg:px-8">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="mx-auto max-w-2xl text-center"
          >
            <h2 className="text-xl font-semibold text-white">
              Simple Pricing
            </h2>
            <p className="text-xl text-gray-400">
              One price. Lifetime access. No subscription.
            </p>
          </motion.div>

          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.2 }}
            className="mx-auto mt-16 max-w-md bg-white/[0.02] p-8 ring-1 ring-white/10 backdrop-blur-sm"
          >

            <div className="relative">
              <div className="flex items-baseline gap-x-2">
                <span className="text-5xl font-bold tracking-tight text-white">
                  $29<sup className="text-xl -top-4">99</sup>
                </span>
              </div>

              <ul className="mt-8 space-y-3">
                {[
                  "Lifetime license with all updates",
                  "Works on all your Macs",
                  "15-day free trial",
                  "30-day money-back guarantee",
                  "Priority email support",
                ].map((feature, i) => (
                  <li key={i} className="flex items-center gap-x-3 text-sm text-gray-300">
                    <Check className="h-5 w-5 flex-none text-indigo-400" />
                    {feature}
                  </li>
                ))}
              </ul>

              <a
                href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                target="_blank"
                rel="noopener noreferrer"
                className="mt-8 flex items-center justify-center gap-2 w-full bg-white px-3 py-2 pb-1 text-sm font-semibold text-black hover:bg-gray-100 transition-all border-b-4 border-gray-300 active:border-b-0 active:pb-2"
              >
                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 16 16" className="w-4 h-4">
                  <path fill="currentColor" d="M12.665 15.358c-.905.844-1.893.711-2.843.311-1.006-.409-1.93-.427-2.991 0-1.33.551-2.03.391-2.825-.31C-.498 10.886.166 4.078 5.28 3.83c1.246.062 2.114.657 2.843.71 1.09-.213 2.133-.826 3.296-.746 1.393.107 2.446.64 3.138 1.6-2.88 1.662-2.197 5.315.443 6.337-.526 1.333-1.21 2.657-2.345 3.635zM8.03 3.778C7.892 1.794 9.563.16 11.483 0c.268 2.293-2.16 4-3.452 3.777"></path>
                </svg>
                Download for Mac
              </a>
            </div>
          </motion.div>
        </div>
      </div>

      {/* FAQ - Minimal */}
      <div id="faq" className="bg-slate-900 py-24 sm:py-32 border-b border-white/5">
        <div className="mx-auto max-w-4xl px-6 lg:px-8">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="text-center"
          >
            <h2 className="text-xl font-semibold text-white">
              Questions?
            </h2>
            <p className="text-xl text-gray-400">
              Everything you need to know
            </p>
          </motion.div>

          <div className="mt-16 space-y-4">
            {[
              {
                q: "Which apps does Zaplr work with?",
                a: "All macOS applications that support the Accessibility API - Safari, Chrome, VS Code, Figma, Slack, and virtually every native app.",
              },
              {
                q: "Is there a learning curve?",
                a: "Most users become productive within 5 minutes. Press your hotkey, type what you want, hit Enter. The fuzzy search is very forgiving.",
              },
              {
                q: "What's your refund policy?",
                a: "30-day money-back guarantee, no questions asked. If Zaplr doesn't work for you, we'll refund you immediately.",
              },
              {
                q: "Does it slow down my Mac?",
                a: "No! Written in Rust for maximum performance. Under 50MB memory, near-zero CPU when idle, sub-10ms response time.",
              },
            ].map((faq, index) => (
              <motion.div
                key={index}
                initial={{ opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ delay: index * 0.1 }}
                className="bg-white/[0.02] ring-1 ring-white/10 overflow-hidden"
              >
                <button
                  onClick={() => setOpenFaq(openFaq === index ? null : index)}
                  className="w-full p-6 text-left flex items-center justify-between hover:bg-white/[0.02] transition-colors cursor-pointer"
                >
                  <h3 className="text-base font-semibold text-white">{faq.q}</h3>
                  <ChevronDown
                    className={`h-5 w-5 text-gray-400 transition-transform ${
                      openFaq === index ? "" : "-rotate-90"
                    }`}
                  />
                </button>
                <motion.div
                  initial={false}
                  animate={{
                    height: openFaq === index ? "auto" : 0,
                    opacity: openFaq === index ? 1 : 0,
                  }}
                  transition={{ duration: 0.3 }}
                  className="overflow-hidden"
                >
                  <p className="px-6 pb-6 text-sm text-gray-400">{faq.a}</p>
                </motion.div>
              </motion.div>
            ))}
          </div>

          <motion.div
            initial={{ opacity: 0 }}
            whileInView={{ opacity: 1 }}
            viewport={{ once: true }}
            className="mt-12 text-center"
          >
            <p className="text-sm text-gray-500">
              Still have questions?{" "}
              <a
                href="mailto:support@zaplr.com"
                className="font-semibold text-white hover:text-gray-300"
              >
                Email us
              </a>
            </p>
          </motion.div>
        </div>
      </div>

      {/* Final CTA */}
      <div className="bg-slate-900 py-24 sm:py-32 border-t border-white/10">
        <div className="mx-auto max-w-7xl px-6 lg:px-8 text-center">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
          >
            <h2 className="text-xl font-semibold text-white">
              Ready to Navigate at the Speed of Thought?
            </h2>
            <p className="mx-auto max-w-xl text-xl text-gray-400">
              Download Zaplr today. 15-day free trial, no credit card required.
            </p>
            <div className="mt-10 flex items-center justify-center gap-x-6">
              <a
                href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-2 bg-white px-3 py-2 pb-1 text-sm font-semibold text-black hover:bg-gray-100 transition-all border-b-4 border-gray-300 active:border-b-0 active:pb-2"
              >
                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 16 16" className="w-4 h-4">
                  <path fill="currentColor" d="M12.665 15.358c-.905.844-1.893.711-2.843.311-1.006-.409-1.93-.427-2.991 0-1.33.551-2.03.391-2.825-.31C-.498 10.886.166 4.078 5.28 3.83c1.246.062 2.114.657 2.843.71 1.09-.213 2.133-.826 3.296-.746 1.393.107 2.446.64 3.138 1.6-2.88 1.662-2.197 5.315.443 6.337-.526 1.333-1.21 2.657-2.345 3.635zM8.03 3.778C7.892 1.794 9.563.16 11.483 0c.268 2.293-2.16 4-3.452 3.777"></path>
                </svg>
                Download for Mac
              </a>
            </div>
          </motion.div>
        </div>
      </div>

      <Footer />
    </div>
  );
}
