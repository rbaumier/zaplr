import { motion } from "framer-motion";
import { Search, Navigation, Eye, Zap } from "lucide-react";

export function BentoFeatures() {
  return (
    <div className="bg-black py-24 sm:py-32 border-b border-white/5">
      <div className="mx-auto max-w-2xl px-6 lg:max-w-7xl lg:px-8">
        {/* Header - minimal white text */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="text-center"
        >
          <h2 className="text-xl font-semibold text-white">
            Built for Speed
          </h2>
          <p className="text-xl text-gray-400">
            Everything you need to navigate at ludicrous speed
          </p>
        </motion.div>

        {/* Bento Grid */}
        <div className="mt-16 grid grid-cols-1 gap-4 sm:mt-20 lg:grid-cols-6 lg:grid-rows-2">
          {/* Large Card - Fuzzy Search */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.1 }}
            className="group lg:col-span-4"
          >
            <div className="relative h-full overflow-hidden rounded-2xl bg-white/[0.02] p-8 ring-1 ring-indigo-400/30 backdrop-blur-sm transition-all duration-300 hover:ring-indigo-400/40">
              {/* Icon - only color accent */}
              <div className="relative inline-flex rounded-xl bg-indigo-500/10 p-3 ring-1 ring-inset ring-indigo-500/20">
                <Search className="h-6 w-6 text-indigo-400" />
              </div>

              {/* Content */}
              <h3 className="relative mt-6 text-sm font-semibold text-white">
                Fuzzy Search
              </h3>
              <p className="relative text-sm text-gray-400">
                Type approximations, reversed letters, missing characters - no problem. Our intelligent algorithm instantly finds what you're looking for.
              </p>
            </div>
          </motion.div>

          {/* Medium Card - Spatial Navigation */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.2 }}
            className="group lg:col-span-2"
          >
            <div className="relative h-full overflow-hidden rounded-2xl bg-white/[0.02] p-8 ring-1 ring-violet-400/30 backdrop-blur-sm transition-all duration-300 hover:ring-violet-400/40">
              <div className="relative inline-flex rounded-xl bg-violet-500/10 p-3 ring-1 ring-inset ring-violet-500/20">
                <Navigation className="h-6 w-6 text-violet-400" />
              </div>

              <h3 className="relative mt-6 text-sm font-semibold text-white">
                Spatial Navigation
              </h3>
              <p className="relative text-sm text-gray-400">
                Arrow keys for intuitive, logical movement through any interface.
              </p>
            </div>
          </motion.div>

          {/* Medium Card - Icon Recognition */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.3 }}
            className="group lg:col-span-2"
          >
            <div className="relative h-full overflow-hidden rounded-2xl bg-white/[0.02] p-8 ring-1 ring-purple-400/30 backdrop-blur-sm transition-all duration-300 hover:ring-purple-400/40">
              <div className="relative inline-flex rounded-xl bg-purple-500/10 p-3 ring-1 ring-inset ring-purple-500/20">
                <Eye className="h-6 w-6 text-purple-400" />
              </div>

              <h3 className="relative mt-6 text-sm font-semibold text-white">
                Icon Recognition
              </h3>
              <p className="relative text-sm text-gray-400">
                Descriptive labels appear automatically. No more guessing.
              </p>
            </div>
          </motion.div>

          {/* Large Card - Performance */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: 0.4 }}
            className="group lg:col-span-4"
          >
            <div className="relative h-full overflow-hidden rounded-2xl bg-white/[0.02] p-8 ring-1 ring-indigo-400/30 backdrop-blur-sm transition-all duration-300 hover:ring-indigo-400/40">
              <div className="relative inline-flex rounded-xl bg-indigo-500/10 p-3 ring-1 ring-inset ring-indigo-500/20">
                <Zap className="h-6 w-6 text-indigo-400" />
              </div>

              <h3 className="relative mt-6 text-sm font-semibold text-white">
                Lightning Performance
              </h3>
              <p className="relative text-sm text-gray-400">
                Core engine written in Rust. Sub-10ms response time. Under 50MB memory. Zero CPU when idle.
              </p>

              {/* Stats - white text only */}
              <div className="relative mt-8 grid grid-cols-3 gap-8">
                {[
                  { value: "<10ms", label: "Response Time" },
                  { value: "Rust", label: "Core Engine" },
                  { value: "50MB", label: "Memory" },
                ].map((stat, i) => (
                  <div key={i} className="text-center">
                    <div className="text-2xl font-bold text-white">
                      {stat.value}
                    </div>
                    <div className="mt-1 text-xs text-gray-500">{stat.label}</div>
                  </div>
                ))}
              </div>
            </div>
          </motion.div>
        </div>
      </div>
    </div>
  );
}
