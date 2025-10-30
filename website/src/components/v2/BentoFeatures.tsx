import { motion } from "framer-motion";
import { Search, Navigation, Eye, Zap } from "lucide-react";

export function BentoFeatures() {
  return (
    <div className="bg-slate-950 py-24 sm:py-32">
      <div className="mx-auto max-w-2xl px-6 lg:max-w-7xl lg:px-8">
        {/* Header */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
        >
          <h2 className="text-base/7 font-semibold text-indigo-400">
            Keyboard Superpowers
          </h2>
          <p className="mt-2 max-w-lg text-4xl font-bold tracking-tight text-pretty text-slate-50 sm:text-5xl">
            Everything you need to navigate at ludicrous speed
          </p>
        </motion.div>

        {/* Bento Grid */}
        <div className="mt-10 grid grid-cols-1 gap-4 sm:mt-16 lg:grid-cols-6 lg:grid-rows-2">
          {/* Large Card - Fuzzy Search (4 cols, 1 row) */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.1 }}
            className="flex p-px lg:col-span-4"
          >
            <div className="w-full overflow-hidden rounded-lg bg-slate-900 shadow-sm outline outline-1 outline-white/10 hover:outline-white/20 transition-all duration-300 max-lg:rounded-t-[2rem] lg:rounded-tl-[2rem]">
              {/* Image/Video Placeholder */}
              <div className="h-80 bg-gradient-to-br from-slate-800 via-slate-900 to-slate-800 flex items-center justify-center">
                <div className="text-center space-y-4">
                  <div className="w-16 h-16 mx-auto rounded-2xl bg-gradient-to-br from-indigo-500/20 to-violet-500/20 border border-indigo-500/30 flex items-center justify-center">
                    <Search className="w-8 h-8 text-indigo-400" />
                  </div>
                  <div className="text-slate-500 text-sm font-medium">Fuzzy Search Demo</div>
                </div>
              </div>

              {/* Content */}
              <div className="p-10">
                <h3 className="text-sm/4 font-semibold text-indigo-400">Fuzzy Search</h3>
                <p className="mt-2 text-2xl font-bold tracking-tight text-slate-50">
                  Type approximations, we find it
                </p>
                <p className="mt-2 max-w-lg text-sm/6 text-slate-400">
                  Typos, reversed letters, missing characters - no problem. Our intelligent fuzzy search algorithm instantly finds what you're looking for, no matter how you spell it.
                </p>
              </div>
            </div>
          </motion.div>

          {/* Medium Card - Spatial Navigation (2 cols, 1 row) */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.2 }}
            className="flex p-px lg:col-span-2"
          >
            <div className="w-full overflow-hidden rounded-lg bg-slate-900 shadow-sm outline outline-1 outline-white/10 hover:outline-white/20 transition-all duration-300 lg:rounded-tr-[2rem]">
              <div className="h-80 bg-gradient-to-br from-slate-800 via-slate-900 to-slate-800 flex items-center justify-center">
                <div className="text-center space-y-4">
                  <div className="w-16 h-16 mx-auto rounded-2xl bg-gradient-to-br from-violet-500/20 to-purple-500/20 border border-violet-500/30 flex items-center justify-center">
                    <Navigation className="w-8 h-8 text-violet-400" />
                  </div>
                  <div className="text-slate-500 text-sm font-medium">Navigation Demo</div>
                </div>
              </div>
              <div className="p-10">
                <h3 className="text-sm/4 font-semibold text-violet-400">Spatial Navigation</h3>
                <p className="mt-2 text-lg font-bold tracking-tight text-slate-50">
                  Arrow keys. Intuitive. Fast.
                </p>
                <p className="mt-2 max-w-lg text-sm/6 text-slate-400">
                  Move logically through your interface with arrow keys. Natural spatial awareness.
                </p>
              </div>
            </div>
          </motion.div>

          {/* Medium Card - Icon Recognition (2 cols, 1 row) */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.3 }}
            className="flex p-px lg:col-span-2"
          >
            <div className="w-full overflow-hidden rounded-lg bg-slate-900 shadow-sm outline outline-1 outline-white/10 hover:outline-white/20 transition-all duration-300 lg:rounded-bl-[2rem]">
              <div className="h-80 bg-gradient-to-br from-slate-800 via-slate-900 to-slate-800 flex items-center justify-center">
                <div className="text-center space-y-4">
                  <div className="w-16 h-16 mx-auto rounded-2xl bg-gradient-to-br from-purple-500/20 to-pink-500/20 border border-purple-500/30 flex items-center justify-center">
                    <Eye className="w-8 h-8 text-purple-400" />
                  </div>
                  <div className="text-slate-500 text-sm font-medium">Icon Recognition</div>
                </div>
              </div>
              <div className="p-10">
                <h3 className="text-sm/4 font-semibold text-purple-400">Icon Recognition</h3>
                <p className="mt-2 text-lg font-bold tracking-tight text-slate-50">
                  Descriptive labels on demand
                </p>
                <p className="mt-2 max-w-lg text-sm/6 text-slate-400">
                  Icons get descriptive labels when you activate Zaplr. No more guessing.
                </p>
              </div>
            </div>
          </motion.div>

          {/* Large Card - Performance (4 cols, 1 row) */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.4 }}
            className="flex p-px lg:col-span-4"
          >
            <div className="w-full overflow-hidden rounded-lg bg-slate-900 shadow-sm outline outline-1 outline-white/10 hover:outline-white/20 transition-all duration-300 max-lg:rounded-b-[2rem] lg:rounded-br-[2rem]">
              <div className="h-80 bg-gradient-to-br from-slate-800 via-slate-900 to-slate-800 flex items-center justify-center">
                <div className="grid grid-cols-3 gap-8 px-16">
                  {[
                    { value: "<10ms", label: "Response Time", color: "indigo" },
                    { value: "Rust", label: "Core Engine", color: "violet" },
                    { value: "Zero", label: "Cognitive Load", color: "purple" },
                  ].map((stat, i) => (
                    <div key={i} className="text-center">
                      <div className={`text-4xl font-bold ${stat.color === "indigo" ? "text-indigo-400" : stat.color === "violet" ? "text-violet-400" : "text-purple-400"} mb-2`}>
                        {stat.value}
                      </div>
                      <div className="text-sm text-slate-500">{stat.label}</div>
                    </div>
                  ))}
                </div>
              </div>
              <div className="p-10">
                <div className="flex items-center gap-3 mb-2">
                  <Zap className="w-5 h-5 text-indigo-400" />
                  <h3 className="text-sm/4 font-semibold text-indigo-400">Lightning Performance</h3>
                </div>
                <p className="mt-2 text-2xl font-bold tracking-tight text-slate-50">
                  Built for ludicrous speed
                </p>
                <p className="mt-2 max-w-lg text-sm/6 text-slate-400">
                  Core engine written in Rust for maximum performance. Less than 10ms average response time. Under 50MB memory footprint. Zero CPU usage when idle. Stay in flow state.
                </p>
              </div>
            </div>
          </motion.div>
        </div>
      </div>
    </div>
  );
}
