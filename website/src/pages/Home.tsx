import { motion } from "framer-motion";
import {
  Download,
  Eye,
  Mail,
  Navigation,
  Search,
  Twitter,
  Zap,
} from "lucide-react";
import { AnimatedButton } from "@/components/AnimatedButton";
import { AnimatedCard } from "@/components/AnimatedCard";
import {
  AnimatedSection,
  AnimatedSlideIn,
  Stagger,
  StaggerItem,
} from "@/components/AnimatedSection";
import { GradientText, TextReveal } from "@/components/AnimatedText";
import { Aurora } from "@/components/Aurora";
import { FloatingIcon } from "@/components/FloatingElements";
import { Hyperspeed } from "@/components/Hyperspeed";
import { VideoWithGradient } from "@/components/VideoWithGradient";
import { HowItWorks } from "@/components/HowItWorks";
import { Testimonials } from "@/components/Testimonials";
import { Pricing } from "@/components/Pricing";
import { FAQ } from "@/components/FAQ";

export function Home() {
  return (
    <div className="min-h-screen bg-[#0a0a0a] text-white">
      {/* Hero Section - Full Screen Immersive */}
      <section className="relative min-h-screen overflow-hidden">
        {/* Animated Background */}
        <div className="absolute inset-0">
          <Hyperspeed
            effectOptions={{
              onSpeedUp: () => {},
              onSlowDown: () => {},
              distortion: "turbulentDistortion",
              length: 400,
              roadWidth: 10,
              islandWidth: 2,
              lanesPerRoad: 4,
              fov: 90,
              fovSpeedUp: 150,
              speedUp: 2,
              carLightsFade: 0.4,
              totalSideLightSticks: 20,
              lightPairsPerRoadWay: 60,
              shoulderLinesWidthPercentage: 0.05,
              brokenLinesWidthPercentage: 0.1,
              brokenLinesLengthPercentage: 0.5,
              lightStickWidth: [0.12, 0.5],
              lightStickHeight: [1.3, 1.7],
              movingAwaySpeed: [60, 80],
              movingCloserSpeed: [-120, -160],
              carLightsLength: [400 * 0.03, 400 * 0.2],
              carLightsRadius: [0.05, 0.14],
              carWidthPercentage: [0.3, 0.5],
              carShiftX: [-0.8, 0.8],
              carFloorSeparation: [0, 5],
              colors: {
                roadColor: 0x080808,
                islandColor: 0x0a0a0a,
                background: 0x000000,
                shoulderLines: 0xffffff,
                brokenLines: 0xffffff,
                leftCars: [0xff7b00, 0xff6600, 0xffa500],
                rightCars: [0x03b3c3, 0x0e5ea5, 0x324555],
                sticks: 0x03b3c3,
              },
            }}
          />
          {/* Gradient overlay */}
          <div className="absolute inset-0 bg-gradient-to-b from-transparent via-[#0a0a0a]/40 to-[#0a0a0a]"></div>
        </div>

        {/* Content - Split Layout */}
        <div className="relative z-10 grid min-h-screen lg:grid-cols-2 gap-8 items-center px-6 py-20">
          {/* Left Side - Text Content */}
          <div className="space-y-8 max-w-2xl mx-auto lg:mx-0">
            {/* Logo Badge */}
            <motion.div
              initial={{ opacity: 0, scale: 0.8 }}
              animate={{ opacity: 1, scale: 1 }}
              transition={{ duration: 0.6 }}
              className="inline-flex items-center gap-3 px-4 py-2 rounded-full border bg-white/5 border-white/10 backdrop-blur-xl"
            >
              <img
                src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
                alt="Zaplr"
                className="w-8 h-8"
              />
              <span className="text-sm font-semibold text-white" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                Zaplr
              </span>
            </motion.div>

            {/* Main Headline */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.2, duration: 0.6 }}
            >
              <h1 className="text-6xl font-bold tracking-tight text-white md:text-7xl lg:text-8xl leading-[1.1]" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                Ditch the
                <br />
                <span className="relative inline-block">
                  <span className="relative z-10 text-transparent bg-clip-text bg-gradient-to-r from-orange-500 via-orange-400 to-orange-600">
                    mouse
                  </span>
                  <motion.div
                    className="absolute inset-0 bg-gradient-to-r from-orange-500/20 to-orange-600/20 blur-3xl"
                    animate={{
                      scale: [1, 1.2, 1],
                      opacity: [0.3, 0.6, 0.3],
                    }}
                    transition={{
                      duration: 3,
                      repeat: Infinity,
                      ease: "easeInOut"
                    }}
                  />
                </span>
              </h1>
            </motion.div>

            {/* Subtitle */}
            <motion.p
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.4, duration: 0.6 }}
              className="text-2xl text-gray-300 leading-relaxed"
            >
              Navigate macOS at the <span className="font-bold text-white">speed of thought</span> with keyboard-first precision.
            </motion.p>

            {/* Feature Pills */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.6, duration: 0.6 }}
              className="flex flex-wrap gap-3"
            >
              {['Fuzzy Search', 'Zero Cognitive Load', 'Instant Navigation'].map((feature, i) => (
                <span
                  key={i}
                  className="px-4 py-2 text-sm font-medium text-gray-300 rounded-full bg-white/5 border border-white/10 backdrop-blur-sm"
                >
                  {feature}
                </span>
              ))}
            </motion.div>

            {/* CTA Buttons */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.8, duration: 0.6 }}
              className="flex flex-col sm:flex-row gap-4 pt-4"
            >
              <AnimatedButton
                href="/downloads/ZAPLR.dmg"
                download
                className="relative group px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-orange-500 to-orange-600 rounded-2xl transition-all duration-300 hover:from-orange-600 hover:to-orange-700 hover:shadow-2xl hover:shadow-orange-500/50 hover:scale-105"
                style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
              >
                <span className="flex items-center gap-3">
                  <Download className="w-5 h-5" />
                  Download for macOS
                </span>
                <div className="absolute inset-0 rounded-2xl bg-gradient-to-r from-orange-500 to-orange-600 opacity-0 blur-xl transition-opacity group-hover:opacity-60 -z-10"></div>
              </AnimatedButton>

              <motion.a
                href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                target="_blank"
                rel="noopener noreferrer"
                whileHover={{ scale: 1.05 }}
                whileTap={{ scale: 0.95 }}
                className="px-8 py-4 text-lg font-semibold text-white rounded-2xl border-2 border-white/10 backdrop-blur-sm hover:bg-white/5 transition-all"
                style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
              >
                Buy License →
              </motion.a>
            </motion.div>

            {/* Trial Info */}
            <motion.p
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ delay: 1, duration: 0.6 }}
              className="text-sm text-gray-500"
            >
              macOS 13.0+ • 15-day free trial • No credit card
            </motion.p>
          </div>

          {/* Right Side - Video Demo */}
          <motion.div
            initial={{ opacity: 0, x: 50 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: 0.4, duration: 0.8 }}
            className="relative hidden lg:block"
          >
            <div className="relative rounded-3xl overflow-hidden border-2 border-white/10 shadow-2xl">
              <VideoWithGradient
                src="/records/fuzzy.mp4"
                className="w-full"
              />
              {/* Glow effect */}
              <div className="absolute inset-0 bg-gradient-to-t from-orange-500/20 via-transparent to-cyan-500/20 pointer-events-none"></div>
            </div>

            {/* Floating Elements */}
            <motion.div
              className="absolute -top-8 -right-8 w-32 h-32 bg-orange-500/20 rounded-full blur-3xl"
              animate={{
                scale: [1, 1.3, 1],
                opacity: [0.3, 0.6, 0.3],
              }}
              transition={{
                duration: 4,
                repeat: Infinity,
                ease: "easeInOut"
              }}
            />
            <motion.div
              className="absolute -bottom-8 -left-8 w-40 h-40 bg-cyan-500/20 rounded-full blur-3xl"
              animate={{
                scale: [1, 1.2, 1],
                opacity: [0.3, 0.5, 0.3],
              }}
              transition={{
                duration: 5,
                repeat: Infinity,
                ease: "easeInOut",
                delay: 1
              }}
            />
          </motion.div>
        </div>
      </section>

      {/* How It Works Section */}
      <HowItWorks />

      {/* Before/After Comparison - Split Screen */}
      <section className="relative min-h-screen overflow-hidden">
        {/* Background */}
        <div className="absolute inset-0 bg-gradient-to-b from-[#0a0a0a] via-[#0f0f0f] to-[#0a0a0a]"></div>

        {/* Header */}
        <div className="relative z-10 px-6 py-16 text-center">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
          >
            <h2 className="mb-6 text-5xl font-bold text-white md:text-6xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
              The difference is
              <br />
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-red-500 via-gray-400 to-green-500">
                night and day
              </span>
            </h2>
            <p className="mx-auto max-w-2xl text-xl text-gray-400">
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
            className="relative flex flex-col justify-center p-8 lg:p-16 bg-gradient-to-br from-red-950/20 to-red-900/10"
          >
            {/* Label */}
            <div className="inline-flex items-center gap-2 px-4 py-2 mb-8 text-sm font-bold tracking-wider uppercase rounded-full bg-red-500/10 border border-red-500/20 text-red-400 w-fit">
              <span className="w-2 h-2 bg-red-500 rounded-full animate-pulse"></span>
              Traditional Tools
            </div>

            {/* Video */}
            <div className="relative mb-8 rounded-2xl overflow-hidden border-2 border-red-500/20 shadow-2xl">
              <VideoWithGradient
                src="/records/cognitive-load.mp4"
                className=""
              />
              {/* Red tint */}
              <div className="absolute inset-0 bg-red-500/10 pointer-events-none"></div>
            </div>

            {/* Issues */}
            <div className="space-y-4">
              <h3 className="text-2xl font-bold text-white mb-4" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                The Problem
              </h3>
              {[
                { icon: "🔴", text: "Visual scanning breaks concentration", desc: "Constant searching for labels" },
                { icon: "🔴", text: "Labels change every time", desc: "You can't build muscle memory" },
                { icon: "🔴", text: "Cognitive overhead", desc: "Slows you down significantly" },
              ].map((item, i) => (
                <motion.div
                  key={i}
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
                rotate: [0, 5, -5, 0]
              }}
              transition={{
                duration: 4,
                repeat: Infinity,
                ease: "easeInOut"
              }}
              className="relative"
            >
              <div className="w-24 h-24 rounded-full bg-gradient-to-br from-red-500 via-gray-800 to-green-500 flex items-center justify-center shadow-2xl">
                <span className="text-2xl font-bold text-white" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>VS</span>
              </div>
              {/* Pulsing glow */}
              <motion.div
                animate={{
                  scale: [1, 1.5, 1],
                  opacity: [0.5, 0.8, 0.5]
                }}
                transition={{
                  duration: 2,
                  repeat: Infinity,
                  ease: "easeInOut"
                }}
                className="absolute inset-0 rounded-full bg-gradient-to-br from-red-500 to-green-500 blur-xl"
              ></motion.div>
            </motion.div>
          </div>

          {/* Vertical divider line */}
          <div className="absolute left-1/2 top-0 bottom-0 w-px bg-gradient-to-b from-transparent via-gray-700 to-transparent hidden lg:block"></div>

          {/* Right Side - Zaplr (Good) */}
          <motion.div
            initial={{ opacity: 0, x: 50 }}
            whileInView={{ opacity: 1, x: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.8 }}
            className="relative flex flex-col justify-center p-8 lg:p-16 bg-gradient-to-br from-green-950/20 to-green-900/10"
          >
            {/* Label */}
            <div className="inline-flex items-center gap-2 px-4 py-2 mb-8 text-sm font-bold tracking-wider uppercase rounded-full bg-green-500/10 border border-green-500/20 text-green-400 w-fit ml-auto">
              <span className="w-2 h-2 bg-green-500 rounded-full animate-pulse"></span>
              Zaplr
            </div>

            {/* Video */}
            <div className="relative mb-8 rounded-2xl overflow-hidden border-2 border-green-500/20 shadow-2xl">
              <VideoWithGradient src="/records/intuitive.mp4" className="" />
              {/* Green tint */}
              <div className="absolute inset-0 bg-green-500/10 pointer-events-none"></div>
            </div>

            {/* Benefits */}
            <div className="space-y-4">
              <h3 className="text-2xl font-bold text-white mb-4 text-right" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                The Solution
              </h3>
              {[
                { icon: "🟢", text: "Type what you think, instantly", desc: "Natural fuzzy search" },
                { icon: "🟢", text: "Zero visual scanning", desc: "Stay in the flow state" },
                { icon: "🟢", text: "Pure keyboard efficiency", desc: "Lightning fast navigation" },
              ].map((item, i) => (
                <motion.div
                  key={i}
                  initial={{ opacity: 0, x: 20 }}
                  whileInView={{ opacity: 1, x: 0 }}
                  viewport={{ once: true }}
                  transition={{ delay: i * 0.1 }}
                  className="flex gap-4 items-start p-4 rounded-xl bg-green-500/5 border border-green-500/10"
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
            <div className="absolute -right-32 top-1/2 w-64 h-64 bg-green-500/10 rounded-full blur-3xl pointer-events-none"></div>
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
            <p className="text-2xl text-gray-300 mb-4">
              Ready to experience the difference?
            </p>
            <AnimatedButton
              href="/downloads/ZAPLR.dmg"
              download
              className="relative group px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-orange-500 to-orange-600 rounded-2xl transition-all duration-300 hover:from-orange-600 hover:to-orange-700 hover:shadow-2xl hover:shadow-orange-500/50 hover:scale-105"
              style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
            >
              <span className="flex items-center gap-3">
                <Download className="w-5 h-5" />
                Try Zaplr Free
              </span>
              <div className="absolute inset-0 rounded-2xl bg-gradient-to-r from-orange-500 to-orange-600 opacity-0 blur-xl transition-opacity group-hover:opacity-60 -z-10"></div>
            </AnimatedButton>
          </motion.div>
        </div>
      </section>
      <section className="px-6 py-32 relative">
        {/* Aurora Background */}
        <div className="absolute inset-0 z-0 pointer-events-none opacity-20">
          <Aurora
            colorStops={["#193cb8", "#193cb8", "#193cb8"]}
            speed={0.5}
            blend={0.5}
            amplitude={10}
          />
          {/* Fade in gradient at the top */}
          <div className="absolute inset-x-0 top-0 h-96 bg-gradient-to-b from-[#0a0a0a] to-transparent"></div>
          {/* Fade out gradient at the bottom */}
          <div className="absolute inset-x-0 bottom-0 h-64 bg-gradient-to-t from-[#0a0a0a] to-transparent"></div>
        </div>
        <div className="mx-auto max-w-4xl relative z-10">
          <div className="space-y-32">
            {/* Feature 1 */}
            <div className="flex flex-col gap-8 items-center">
              <AnimatedSlideIn
                direction="left"
                className="w-full space-y-6 text-center"
              >
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-linear-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Search className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    Permissive fuzzy search.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="mx-auto max-w-2xl text-xl leading-relaxed text-gray-300">
                    Typos? Reversed or missing letters? No problem. Type an
                    approximation of what you want, we'll find it.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="up" className="w-full">
                <motion.div
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <VideoWithGradient
                    src="/records/fuzzy.mp4"
                    className="bg-linear-to-br from-gray-900 to-gray-950 shadow-2xl"
                  />
                </motion.div>
              </AnimatedSlideIn>
            </div>

            {/* Feature 2 */}
            <div className="flex flex-col gap-8 items-center">
              <AnimatedSlideIn
                direction="left"
                className="w-full space-y-6 text-center"
              >
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-linear-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Navigation className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    Navigate spatially.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="mx-auto max-w-2xl text-xl leading-relaxed text-gray-300">
                    Thanks to our spatial navigation algorithm, you can move
                    logically and intuitively.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="up" className="w-full">
                <motion.div
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <VideoWithGradient
                    src="/records/spatial.mp4"
                    className="bg-linear-to-br from-gray-900 to-gray-950 shadow-2xl"
                  />
                </motion.div>
              </AnimatedSlideIn>
            </div>

            {/* Feature 3 */}
            <div className="flex flex-col gap-8 items-center">
              <AnimatedSlideIn
                direction="left"
                className="w-full space-y-6 text-center"
              >
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Eye className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    Works on icons too.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="mx-auto max-w-2xl text-xl leading-relaxed text-gray-300">
                    Descriptive icon labels are shown when you press the hotkey.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="up" className="w-full">
                <motion.div
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <VideoWithGradient
                    src="/records/icons.mp4"
                    className="bg-linear-to-br from-gray-900 to-gray-950 shadow-2xl"
                  />
                </motion.div>
              </AnimatedSlideIn>
            </div>
          </div>
        </div>
      </section>

      <AnimatedSection className="overflow-hidden relative px-6 py-32">
        <div className="absolute inset-0">
          <motion.div
            className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] bg-blue-400/5 rounded-full blur-3xl"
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
            <div className="inline-flex justify-center items-center mb-8 w-20 h-20 bg-gradient-to-br from-blue-400 to-blue-500 rounded-3xl shadow-2xl shadow-blue-400/30">
              <Zap className="w-10 h-10 text-white" />
            </div>
          </FloatingIcon>

          <TextReveal>
            <h2 className="mb-8 text-5xl font-bold text-white md:text-6xl">
              Built for{" "}
              <GradientText className="text-transparent bg-clip-text bg-gradient-to-r from-blue-400 via-orange-500 to-orange-400">
                Ludicrous Speed
              </GradientText>
              .
            </h2>
          </TextReveal>

          <TextReveal delay={0.2}>
            <p className="mb-12 text-xl leading-relaxed text-gray-300 md:text-2xl">
              We're obsessed with performance. That's why our filtering and
              scoring logic is written in{" "}
              <span className="font-semibold text-orange-500">Rust</span>,
              guaranteeing near-instantaneous response. The only bottleneck is
              macOS's Accessibility API itself. Everything else is pure speed.
            </p>
          </TextReveal>

          <div className="grid gap-6 mt-16 md:grid-cols-3">
            {[
              {
                value: "<10ms",
                label: "Average response time",
                color: "orange",
              },
              { value: "Rust", label: "Core engine language", color: "blue" },
              { value: "Zero", label: "Mental overhead", color: "orange" },
            ].map((stat, i) => (
              <AnimatedCard
                key={i}
                delay={i * 0.1}
                className="p-6 rounded-xl border border-gray-800 bg-gray-900/50"
              >
                <motion.div
                  className={`text-4xl font-bold ${
                    stat.color === "orange"
                      ? "text-orange-500"
                      : "text-blue-400"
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
                <div className="text-gray-400">{stat.label}</div>
              </AnimatedCard>
            ))}
          </div>
        </div>
      </AnimatedSection>

      {/* Testimonials Section */}
      <Testimonials />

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
