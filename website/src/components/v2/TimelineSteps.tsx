import { motion } from "framer-motion";
import { Keyboard, Search, Check } from "lucide-react";

export function TimelineSteps() {
  const steps = [
    {
      icon: Keyboard,
      title: "Press ⌘+K",
      description: "Activate Zaplr from anywhere with your custom keyboard shortcut. Works across all macOS applications.",
      gradient: "from-indigo-500 to-violet-600",
    },
    {
      icon: Search,
      title: "Type what you want",
      description: "Our intelligent fuzzy search instantly finds what you're looking for. No need for perfect spelling or exact matches.",
      gradient: "from-violet-400 to-purple-600",
    },
    {
      icon: Check,
      title: "Hit Enter, done",
      description: "That's it. Navigate anywhere without ever touching your mouse. Pure keyboard efficiency.",
      gradient: "from-purple-500 to-pink-600",
    },
  ];

  return (
    <div id="how-it-works" className="bg-slate-950 py-24 sm:py-32">
      <div className="mx-auto max-w-7xl px-6 lg:px-8">
        {/* Header */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="mx-auto max-w-2xl text-center"
        >
          <h2 className="text-4xl font-bold tracking-tight text-slate-50 sm:text-5xl">
            How It Works
          </h2>
          <p className="mt-6 text-lg text-slate-400">
            Three steps to keyboard mastery. It's literally that simple.
          </p>
        </motion.div>

        {/* Steps */}
        <div className="mx-auto mt-16 max-w-5xl">
          <div className="space-y-16">
            {steps.map((step, index) => (
              <motion.div
                key={index}
                initial={{ opacity: 0, y: 30 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ duration: 0.5, delay: index * 0.2 }}
                className="flex flex-col gap-8 sm:flex-row sm:items-center"
              >
                {/* Icon */}
                <div className="flex-none">
                  <div className={`w-20 h-20 rounded-2xl bg-gradient-to-br ${step.gradient} flex items-center justify-center shadow-xl`}>
                    <step.icon className="w-10 h-10 text-white" />
                  </div>
                </div>

                {/* Content */}
                <div className="flex-1">
                  <div className="inline-flex items-center gap-2 px-3 py-1 mb-4 text-sm font-semibold rounded-full bg-slate-900/50 border border-slate-700/50">
                    <span className="text-indigo-400">Step {index + 1}</span>
                  </div>
                  <h3 className="text-3xl font-bold text-slate-50">
                    {step.title}
                  </h3>
                  <p className="mt-4 text-lg text-slate-400 leading-relaxed">
                    {step.description}
                  </p>
                </div>
              </motion.div>
            ))}
          </div>

          {/* Bottom CTA */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.8 }}
            className="mt-20 text-center"
          >
            <div className="inline-block p-8 rounded-2xl border bg-slate-900/50 border-slate-700/50 backdrop-blur-sm">
              <p className="text-2xl text-slate-300">
                Most users become productive in{" "}
                <span className="font-bold text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 to-violet-400">
                  under 5 minutes
                </span>
              </p>
            </div>
          </motion.div>
        </div>
      </div>
    </div>
  );
}
