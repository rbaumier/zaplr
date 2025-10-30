import { motion } from "framer-motion";
import { Download, Mail, Zap } from "lucide-react";
import { AnimatedButton } from "@/components/AnimatedButton";
import { AnimatedCard } from "@/components/AnimatedCard";
import { AnimatedSection } from "@/components/AnimatedSection";
import { GradientText, TextReveal } from "@/components/AnimatedText";
import { FAQ } from "@/components/FAQ";
import { Features } from "@/components/Features";
import { FloatingIcon } from "@/components/FloatingElements";
import { HowItWorks } from "@/components/HowItWorks";
import { Pricing } from "@/components/Pricing";

export function Home() {
  return (
    <div className="min-h-screen bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950 text-white">
      {/* Hero Section - Midnight Elegance */}
      <section className="relative min-h-screen overflow-hidden bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950">
        {/* Subtle Background Gradients */}
        <div className="absolute inset-0 overflow-hidden">
          {/* Top gradient blob */}
          <motion.div
            className="absolute -top-40 -right-40 w-[600px] h-[600px] rounded-full bg-gradient-to-br from-indigo-500/10 to-violet-500/5 blur-3xl"
            animate={{
              scale: [1, 1.2, 1],
              opacity: [0.3, 0.5, 0.3],
            }}
            transition={{
              duration: 8,
              repeat: Infinity,
              ease: "easeInOut",
            }}
          />
          {/* Bottom gradient blob */}
          <motion.div
            className="absolute -bottom-40 -left-40 w-[500px] h-[500px] rounded-full bg-gradient-to-tr from-slate-800/40 to-slate-700/20 blur-3xl"
            animate={{
              scale: [1, 1.15, 1],
              opacity: [0.4, 0.6, 0.4],
            }}
            transition={{
              duration: 10,
              repeat: Infinity,
              ease: "easeInOut",
              delay: 1,
            }}
          />
          {/* Grid pattern overlay */}
          <div className="absolute inset-0 bg-[linear-gradient(to_right,#80808008_1px,transparent_1px),linear-gradient(to_bottom,#80808008_1px,transparent_1px)] bg-[size:64px_64px]"></div>
        </div>

        {/* Content - Split Layout */}
        <div className="relative z-10 grid min-h-screen lg:grid-cols-2 gap-12 items-center px-6 lg:px-12 xl:px-16 py-20 max-w-[1600px] mx-auto">
          {/* Left Side - Text Content */}
          <div className="space-y-8 max-w-2xl mx-auto lg:mx-0">
            {/* Logo Badge */}
            <motion.div
              initial={{ opacity: 0, y: -10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.5 }}
              className="inline-flex items-center gap-3 px-4 py-2.5 rounded-full bg-gradient-to-r from-slate-800/80 to-slate-800/60 border border-slate-700/50 backdrop-blur-xl shadow-lg shadow-black/20"
            >
              <img
                src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
                alt="Zaplr"
                className="w-7 h-7"
              />
              <span
                className="text-sm font-bold text-slate-100 tracking-tight"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                Zaplr
              </span>
            </motion.div>

            {/* Main Headline */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.15, duration: 0.7 }}
              className="space-y-6"
            >
              <h1
                className="text-6xl font-extrabold tracking-tight text-slate-50 md:text-7xl lg:text-[5.5rem] leading-[1.05]"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                Navigate at the{" "}
                <span className="relative inline-block">
                  <span className="relative z-10 text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-purple-400">
                    speed of thought
                  </span>
                  <motion.div
                    className="absolute -inset-2 bg-gradient-to-r from-indigo-500/20 to-violet-500/20 blur-2xl -z-10"
                    animate={{
                      opacity: [0.4, 0.6, 0.4],
                    }}
                    transition={{
                      duration: 2.5,
                      repeat: Infinity,
                      ease: "easeInOut",
                    }}
                  />
                </span>
              </h1>
            </motion.div>

            {/* Subtitle */}
            <motion.p
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.3, duration: 0.7 }}
              className="text-xl md:text-2xl text-slate-400 leading-relaxed max-w-xl"
            >
              Ditch the mouse. Navigate macOS with{" "}
              <span className="font-semibold text-slate-200">keyboard-first precision</span>{" "}
              and intuitive fuzzy search.
            </motion.p>

            {/* Feature Pills */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.45, duration: 0.7 }}
              className="flex flex-wrap gap-3 pt-2"
            >
              {[
                { icon: "⚡", text: "Instant Navigation" },
                { icon: "🧠", text: "Zero Cognitive Load" },
                { icon: "🎯", text: "Fuzzy Search" },
              ].map((feature) => (
                <span
                  key={feature.text}
                  className="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-slate-300 rounded-full bg-slate-800/60 border border-slate-700/50 backdrop-blur-sm hover:bg-slate-800/80 hover:border-slate-600/50 transition-all"
                >
                  <span className="text-base">{feature.icon}</span>
                  {feature.text}
                </span>
              ))}
            </motion.div>

            {/* CTA Buttons */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.6, duration: 0.7 }}
              className="flex flex-col sm:flex-row gap-4 pt-6"
            >
              <motion.a
                href="/downloads/ZAPLR.dmg"
                download
                whileHover={{ scale: 1.02 }}
                whileTap={{ scale: 0.98 }}
                className="group relative inline-flex items-center justify-center gap-3 px-8 py-4 text-base font-semibold text-white bg-gradient-to-r from-indigo-600 to-violet-600 rounded-xl shadow-lg shadow-indigo-500/25 transition-all duration-300 hover:shadow-xl hover:shadow-indigo-500/40 overflow-hidden"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                <div className="absolute inset-0 bg-gradient-to-r from-indigo-700 to-violet-700 opacity-0 group-hover:opacity-100 transition-opacity duration-300"></div>
                <Download className="w-5 h-5 relative z-10" />
                <span className="relative z-10">Download for macOS</span>
              </motion.a>

              <motion.a
                href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                target="_blank"
                rel="noopener noreferrer"
                whileHover={{ scale: 1.02 }}
                whileTap={{ scale: 0.98 }}
                className="inline-flex items-center justify-center gap-2 px-8 py-4 text-base font-semibold text-slate-200 rounded-xl border border-slate-700/50 bg-slate-800/40 backdrop-blur-sm hover:bg-slate-800/60 hover:border-slate-600/50 transition-all duration-300"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                Buy License
                <span className="text-lg">→</span>
              </motion.a>
            </motion.div>

            {/* Trial Info */}
            <motion.p
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ delay: 0.8, duration: 0.6 }}
              className="text-sm text-slate-500 flex items-center gap-3"
            >
              <span className="flex items-center gap-1.5">
                <span className="w-1.5 h-1.5 bg-emerald-500 rounded-full"></span>
                15-day free trial
              </span>
              <span>•</span>
              <span>macOS 13.0+</span>
              <span>•</span>
              <span>No credit card</span>
            </motion.p>
          </div>

          {/* Right Side - Video Demo */}
          <motion.div
            initial={{ opacity: 0, x: 30 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: 0.5, duration: 0.8 }}
            className="relative hidden lg:flex items-center justify-center"
          >
            {/* Video container with elegant frame */}
            <div className="relative w-full max-w-2xl">
              {/* Outer glow */}
              <div className="absolute -inset-4 bg-gradient-to-r from-indigo-500/20 to-violet-500/10 rounded-3xl blur-2xl"></div>

              {/* Frame */}
              <div className="relative rounded-2xl overflow-hidden border border-slate-700/50 bg-slate-900/50 backdrop-blur-sm shadow-2xl shadow-black/40 ring-1 ring-slate-800/50">
                {/* Video Placeholder */}
                <div className="aspect-video w-full bg-gradient-to-br from-slate-800/60 via-slate-900/80 to-slate-800/60 flex items-center justify-center">
                  <div className="text-center space-y-4">
                    <div className="w-20 h-20 mx-auto rounded-2xl bg-gradient-to-br from-indigo-500/20 to-violet-500/20 border border-indigo-500/30 flex items-center justify-center">
                      <svg className="w-10 h-10 text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z" />
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                      </svg>
                    </div>
                    <div className="text-slate-400 text-sm font-medium">Demo Video</div>
                  </div>
                </div>

                {/* Subtle gradient overlay */}
                <div className="absolute inset-0 bg-gradient-to-t from-slate-950/20 via-transparent to-slate-950/10 pointer-events-none"></div>

                {/* Inner border highlight */}
                <div className="absolute inset-0 rounded-2xl ring-1 ring-inset ring-white/5 pointer-events-none"></div>
              </div>

              {/* Ambient glow orb */}
              <motion.div
                className="absolute -top-20 -right-20 w-64 h-64 bg-gradient-to-br from-indigo-500/15 to-transparent rounded-full blur-3xl pointer-events-none"
                animate={{
                  scale: [1, 1.2, 1],
                  opacity: [0.3, 0.5, 0.3],
                }}
                transition={{
                  duration: 6,
                  repeat: Infinity,
                  ease: "easeInOut",
                }}
              />
            </div>
          </motion.div>
        </div>
      </section>

      {/* How It Works Section */}
      <HowItWorks />

      {/* Before/After Comparison - Split Screen */}
      <section className="relative min-h-screen overflow-hidden bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950">
        {/* Background gradient blobs */}
        <div className="absolute inset-0 overflow-hidden">
          <motion.div
            className="absolute top-1/4 -left-48 w-96 h-96 bg-indigo-500/5 rounded-full blur-3xl"
            animate={{ scale: [1, 1.2, 1], opacity: [0.3, 0.5, 0.3] }}
            transition={{ duration: 8, repeat: Infinity, ease: "easeInOut" }}
          />
          <motion.div
            className="absolute top-1/3 -right-48 w-96 h-96 bg-violet-500/5 rounded-full blur-3xl"
            animate={{ scale: [1, 1.15, 1], opacity: [0.3, 0.5, 0.3] }}
            transition={{ duration: 10, repeat: Infinity, ease: "easeInOut", delay: 1 }}
          />
        </div>

        {/* Header */}
        <div className="relative z-10 px-6 py-16 text-center">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
          >
            <h2
              className="mb-6 text-5xl font-bold text-slate-50 md:text-6xl"
              style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
            >
              The difference is
              <br />
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-slate-400 via-indigo-400 to-violet-400">
                night and day
              </span>
            </h2>
            <p className="mx-auto max-w-2xl text-xl text-slate-400">
              See how Zaplr eliminates cognitive load compared to traditional tools
            </p>
          </motion.div>
        </div>

        {/* Split Screen Comparison */}
        <div className="relative z-10 grid lg:grid-cols-2 min-h-[600px]">
          {/* Left Side - Traditional Tools (Bad) */}
          <motion.div
            initial={{ opacity: 0, x: -50 }}
            whileInView={{ opacity: 1, x: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.8 }}
            className="relative flex flex-col justify-center p-8 lg:p-16 bg-gradient-to-br from-slate-900/40 to-slate-800/20"
          >
            {/* Label */}
            <div className="inline-flex items-center gap-2 px-4 py-2 mb-8 text-sm font-bold tracking-wider uppercase rounded-full bg-red-500/10 border border-red-500/20 text-red-400 w-fit">
              <span className="w-2 h-2 bg-red-500 rounded-full animate-pulse"></span>
              Traditional Tools
            </div>

            {/* Video */}
            <div className="relative mb-8 rounded-2xl overflow-hidden border-2 border-red-500/20 shadow-2xl">
              {/* Video Placeholder */}
              <div className="aspect-video w-full bg-gradient-to-br from-red-900/40 via-red-950/60 to-red-900/40 flex items-center justify-center">
                <div className="text-center space-y-3">
                  <div className="w-16 h-16 mx-auto rounded-xl bg-red-500/10 border border-red-500/30 flex items-center justify-center">
                    <svg className="w-8 h-8 text-red-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z" />
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                  </div>
                  <div className="text-red-300/70 text-xs font-medium">Traditional Workflow</div>
                </div>
              </div>
              {/* Red tint */}
              <div className="absolute inset-0 bg-red-500/10 pointer-events-none"></div>
            </div>

            {/* Issues */}
            <div className="space-y-4">
              <h3
                className="text-2xl font-bold text-white mb-4"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                The Problem
              </h3>
              {[
                {
                  icon: "🔴",
                  text: "Visual scanning breaks concentration",
                  desc: "Constant searching for labels",
                },
                {
                  icon: "🔴",
                  text: "Labels change every time",
                  desc: "You can't build muscle memory",
                },
                {
                  icon: "🔴",
                  text: "Cognitive overhead",
                  desc: "Slows you down significantly",
                },
              ].map((item, i) => (
                <motion.div
                  key={item.text}
                  initial={{ opacity: 0, x: -20 }}
                  whileInView={{ opacity: 1, x: 0 }}
                  viewport={{ once: true }}
                  transition={{ delay: i * 0.1 }}
                  className="flex gap-4 items-start p-4 rounded-xl bg-red-500/5 border border-red-500/10"
                >
                  <span className="text-2xl">{item.icon}</span>
                  <div>
                    <p className="font-semibold text-gray-300">{item.text}</p>
                    <p className="text-sm text-gray-500">{item.desc}</p>
                  </div>
                </motion.div>
              ))}
            </div>

            {/* Glow effect */}
            <div className="absolute -left-32 top-1/2 w-64 h-64 bg-red-500/10 rounded-full blur-3xl pointer-events-none"></div>
          </motion.div>

          {/* Center Divider - VS */}
          <div className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 z-20 hidden lg:block">
            <motion.div
              animate={{
                scale: [1, 1.1, 1],
                rotate: [0, 5, -5, 0],
              }}
              transition={{
                duration: 4,
                repeat: Infinity,
                ease: "easeInOut",
              }}
              className="relative"
            >
              <div className="w-24 h-24 rounded-full bg-linear-to-br from-red-500 via-gray-800 to-blue-500 flex items-center justify-center shadow-2xl">
                <span
                  className="text-2xl font-bold text-white"
                  style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
                >
                  VS
                </span>
              </div>
              {/* Pulsing glow */}
              <motion.div
                animate={{
                  scale: [1, 1.5, 1],
                  opacity: [0.5, 0.8, 0.5],
                }}
                transition={{
                  duration: 2,
                  repeat: Infinity,
                  ease: "easeInOut",
                }}
                className="absolute inset-0 rounded-full bg-linear-to-br from-red-500 to-blue-500 blur-xl"
              ></motion.div>
            </motion.div>
          </div>

          {/* Vertical divider line */}
          <div className="absolute left-1/2 top-0 bottom-0 w-px bg-linear-to-b from-transparent via-gray-700 to-transparent hidden lg:block"></div>

          {/* Right Side - Zaplr (Good) */}
          <motion.div
            initial={{ opacity: 0, x: 50 }}
            whileInView={{ opacity: 1, x: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.8 }}
            className="relative flex flex-col justify-center p-8 lg:p-16 bg-gradient-to-br from-indigo-950/20 to-violet-900/10"
          >
            {/* Label */}
            <div className="inline-flex items-center gap-2 px-4 py-2 mb-8 text-sm font-bold tracking-wider uppercase rounded-full bg-indigo-500/10 border border-indigo-500/20 text-indigo-400 w-fit ml-auto">
              <span className="w-2 h-2 bg-indigo-500 rounded-full animate-pulse"></span>
              Zaplr
            </div>

            {/* Video */}
            <div className="relative mb-8 rounded-2xl overflow-hidden border-2 border-indigo-500/20 shadow-2xl">
              {/* Video Placeholder */}
              <div className="aspect-video w-full bg-gradient-to-br from-indigo-900/40 via-indigo-950/60 to-indigo-900/40 flex items-center justify-center">
                <div className="text-center space-y-3">
                  <div className="w-16 h-16 mx-auto rounded-xl bg-indigo-500/10 border border-indigo-500/30 flex items-center justify-center">
                    <svg className="w-8 h-8 text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z" />
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                  </div>
                  <div className="text-indigo-300/70 text-xs font-medium">Zaplr Workflow</div>
                </div>
              </div>
              {/* Indigo tint */}
              <div className="absolute inset-0 bg-indigo-500/10 pointer-events-none"></div>
            </div>

            {/* Benefits */}
            <div className="space-y-4">
              <h3
                className="text-2xl font-bold text-white mb-4 text-right"
                style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
              >
                The Solution
              </h3>
              {[
                {
                  icon: "🟢",
                  text: "Type what you think, instantly",
                  desc: "Natural fuzzy search",
                },
                {
                  icon: "🟢",
                  text: "Zero visual scanning",
                  desc: "Stay in the flow state",
                },
                {
                  icon: "🟢",
                  text: "Pure keyboard efficiency",
                  desc: "Lightning fast navigation",
                },
              ].map((item, i) => (
                <motion.div
                  key={item.text}
                  initial={{ opacity: 0, x: 20 }}
                  whileInView={{ opacity: 1, x: 0 }}
                  viewport={{ once: true }}
                  transition={{ delay: i * 0.1 }}
                  className="flex gap-4 items-start p-4 rounded-xl bg-indigo-500/5 border border-indigo-500/10"
                >
                  <span className="text-2xl">{item.icon}</span>
                  <div>
                    <p className="font-semibold text-gray-300">{item.text}</p>
                    <p className="text-sm text-gray-500">{item.desc}</p>
                  </div>
                </motion.div>
              ))}
            </div>

            {/* Glow effect */}
            <div className="absolute -right-32 top-1/2 w-64 h-64 bg-indigo-500/10 rounded-full blur-3xl pointer-events-none"></div>
          </motion.div>
        </div>

        {/* Bottom CTA */}
        <div className="relative z-10 px-6 py-16 text-center">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="inline-block p-8 rounded-3xl border bg-white/5 border-white/10 backdrop-blur-sm"
          >
            <p className="text-2xl text-slate-300 mb-4">
              Ready to experience the difference?
            </p>
            <motion.a
              href="/downloads/ZAPLR.dmg"
              download
              whileHover={{ scale: 1.02 }}
              whileTap={{ scale: 0.98 }}
              className="inline-flex items-center justify-center gap-3 px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-indigo-600 to-violet-600 rounded-xl shadow-lg shadow-indigo-500/25 transition-all duration-300 hover:shadow-xl hover:shadow-indigo-500/40"
              style={{ fontFamily: "Satoshi, system-ui, sans-serif" }}
            >
              <Download className="w-5 h-5" />
              Try Zaplr Free
            </motion.a>
          </motion.div>
        </div>
      </section>

      {/* Features Section - Bento Grid */}
      <Features />

      <AnimatedSection className="overflow-hidden relative px-6 py-32 bg-gradient-to-b from-slate-950 via-slate-900 to-slate-950">
        <div className="absolute inset-0">
          <motion.div
            className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] bg-indigo-500/5 rounded-full blur-3xl"
            animate={{
              scale: [1, 1.3, 1],
              opacity: [0.1, 0.2, 0.1],
            }}
            transition={{
              duration: 5,
              repeat: Infinity,
              ease: "easeInOut",
            }}
          />
        </div>

        <div className="relative z-10 mx-auto max-w-4xl text-center">
          <FloatingIcon>
            <div className="inline-flex justify-center items-center mb-8 w-20 h-20 bg-gradient-to-br from-indigo-500 to-violet-500 rounded-3xl shadow-2xl shadow-indigo-400/30">
              <Zap className="w-10 h-10 text-white" />
            </div>
          </FloatingIcon>

          <TextReveal>
            <h2 className="mb-8 text-5xl font-bold text-slate-50 md:text-6xl">
              Built for{" "}
              <GradientText className="text-transparent bg-clip-text bg-gradient-to-r from-indigo-400 via-violet-400 to-purple-400">
                Ludicrous Speed
              </GradientText>
              .
            </h2>
          </TextReveal>

          <TextReveal delay={0.2}>
            <p className="mb-12 text-xl leading-relaxed text-slate-300 md:text-2xl">
              We're obsessed with performance. That's why our filtering and
              scoring logic is written in{" "}
              <span className="font-semibold text-indigo-400">Rust</span>,
              guaranteeing near-instantaneous response. The only bottleneck is
              macOS's Accessibility API itself. Everything else is pure speed.
            </p>
          </TextReveal>

          <div className="grid gap-6 mt-16 md:grid-cols-3">
            {[
              {
                value: "<10ms",
                label: "Average response time",
                color: "indigo",
              },
              { value: "Rust", label: "Core engine language", color: "violet" },
              { value: "Zero", label: "Mental overhead", color: "indigo" },
            ].map((stat, i) => (
              <AnimatedCard
                key={stat.value}
                delay={i * 0.1}
                className="p-6 rounded-xl border border-slate-800 bg-slate-900/50"
              >
                <motion.div
                  className={`text-4xl font-bold ${
                    stat.color === "indigo"
                      ? "text-indigo-400"
                      : "text-violet-400"
                  } mb-2`}
                  initial={{ opacity: 0, scale: 0.5 }}
                  whileInView={{ opacity: 1, scale: 1 }}
                  viewport={{ once: true }}
                  transition={{
                    delay: i * 0.1 + 0.3,
                    duration: 0.5,
                    type: "spring",
                  }}
                >
                  {stat.value}
                </motion.div>
                <div className="text-slate-400">{stat.label}</div>
              </AnimatedCard>
            ))}
          </div>
        </div>
      </AnimatedSection>

      {/* Pricing Section */}
      <Pricing />

      {/* FAQ Section */}
      <FAQ />

      <AnimatedSection className="overflow-hidden relative px-6 py-32">
        <div className="relative z-10 mx-auto max-w-4xl text-center">
          <TextReveal>
            <h2 className="mb-8 text-5xl font-bold text-white md:text-6xl">
              Ready to Reclaim Your{" "}
              <span className="text-orange-500">Flow State</span>?
            </h2>
          </TextReveal>

          <TextReveal delay={0.2}>
            <p className="mb-12 text-xl leading-relaxed text-gray-300 md:text-2xl">
              Stop letting your mouse dictate your speed. Install Zaplr and
              start navigating at the speed of thought.
            </p>
          </TextReveal>

          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.4, duration: 0.6 }}
            className="flex flex-col gap-4 items-center"
          >
            <AnimatedButton
              href="/downloads/ZAPLR.dmg"
              download
              className="flex gap-4 items-center px-12 py-6 text-xl font-semibold text-white bg-orange-500 rounded-xl transition-all duration-200 group hover:bg-orange-600 hover:shadow-2xl hover:shadow-orange-500/50"
            >
              <Download className="w-7 h-7" />
              Download for macOS
              <span className="text-2xl opacity-0 transition-opacity group-hover:opacity-100">
                →
              </span>
            </AnimatedButton>

            <motion.a
              href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
              target="_blank"
              rel="noopener noreferrer"
              className="font-medium text-gray-400 underline transition-colors hover:text-orange-400"
              whileHover={{ scale: 1.05 }}
              whileTap={{ scale: 0.95 }}
            >
              Buy a license
            </motion.a>
          </motion.div>

          <TextReveal delay={0.6}>
            <p className="mt-8 text-sm text-gray-500">
              15-day free trial • macOS 13.0+ • No credit card required
            </p>
          </TextReveal>
        </div>
      </AnimatedSection>

      <motion.footer
        className="px-6 py-12 border-t border-gray-900"
        initial={{ opacity: 0 }}
        whileInView={{ opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.6 }}
      >
        <div className="mx-auto max-w-7xl">
          <div className="flex flex-col gap-6 justify-between items-center md:flex-row">
            <div className="flex gap-3 items-center">
              <motion.img
                src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
                alt="Zaplr"
                className="object-contain w-8 h-8"
                whileHover={{ rotate: 360 }}
                transition={{ duration: 0.6 }}
              />
              <span className="text-sm text-gray-400">
                © 2025 Zaplr. Browse at the speed of thought.
              </span>
            </div>

            <div className="flex gap-8 items-center">
              <motion.a
                href="mailto:support@zaplr.com"
                className="flex gap-2 items-center text-gray-400 transition-colors hover:text-orange-500"
                whileHover={{ scale: 1.1, y: -2 }}
                whileTap={{ scale: 0.95 }}
              >
                <Mail className="w-4 h-4" />
                Contact
              </motion.a>
              <motion.span className="text-gray-700">•</motion.span>
              <motion.p className="text-sm text-gray-500">
                Made with ❤️ for keyboard enthusiasts
              </motion.p>
            </div>
          </div>
        </div>
      </motion.footer>
    </div>
  );
}
