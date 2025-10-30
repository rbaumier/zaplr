import { motion } from "framer-motion";

export function StatsBar() {
  return (
    <div className="bg-gradient-to-r from-indigo-950/50 to-violet-950/50 border-y border-white/5">
      <div className="mx-auto max-w-7xl px-6 py-12 lg:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="grid grid-cols-1 gap-8 sm:grid-cols-3 text-center"
        >
          <div>
            <div className="text-4xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 to-violet-400">
              &lt;10ms
            </div>
            <div className="mt-2 text-sm text-slate-400">Average response time</div>
          </div>
          <div>
            <div className="text-4xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-violet-400 to-purple-400">
              Rust
            </div>
            <div className="mt-2 text-sm text-slate-400">Core engine language</div>
          </div>
          <div>
            <div className="text-4xl font-bold text-transparent bg-clip-text bg-gradient-to-r from-purple-400 to-pink-400">
              Zero
            </div>
            <div className="mt-2 text-sm text-slate-400">Mental overhead</div>
          </div>
        </motion.div>
      </div>
    </div>
  );
}
