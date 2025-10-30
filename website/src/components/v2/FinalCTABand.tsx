import { motion } from "framer-motion";
import { Download } from "lucide-react";

export function FinalCTABand() {
  return (
    <section className="relative py-32 px-6 overflow-hidden bg-slate-950">
      {/* Gradient Background */}
      <div className="absolute inset-0">
        <div className="absolute top-1/2 left-1/4 w-96 h-96 bg-indigo-500/10 rounded-full blur-3xl" />
        <div className="absolute top-1/2 right-1/4 w-96 h-96 bg-violet-500/10 rounded-full blur-3xl" />
      </div>

      <div className="relative z-10 max-w-4xl mx-auto text-center">
        <motion.h2
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="text-5xl md:text-6xl font-bold text-slate-50 mb-8"
          style={{ letterSpacing: '-0.02em' }}
        >
          Ready to Reclaim Your{" "}
          <span className="text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-purple-400">
            Flow State
          </span>
          ?
        </motion.h2>

        <motion.p
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.1 }}
          className="text-xl md:text-2xl text-slate-300 mb-12 leading-relaxed"
        >
          Stop letting your mouse dictate your speed. Install Zaplr and start navigating at the speed of thought.
        </motion.p>

        <motion.a
          href="/downloads/ZAPLR.dmg"
          download
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.2 }}
          className="group inline-flex items-center gap-4 bg-gradient-to-r from-indigo-600 to-violet-600 hover:from-indigo-700 hover:to-violet-700 text-white px-12 py-6 rounded-xl text-xl font-semibold transition-all duration-200 hover:scale-105 hover:shadow-2xl hover:shadow-indigo-500/50 mx-auto"
        >
          <Download className="w-7 h-7" />
          Download for macOS
          <span className="opacity-0 group-hover:opacity-100 transition-opacity text-2xl">→</span>
        </motion.a>

        <motion.p
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ delay: 0.3 }}
          className="text-slate-500 text-sm mt-8"
        >
          15-day free trial • macOS 13.0+ • No credit card required
        </motion.p>
      </div>
    </section>
  );
}
