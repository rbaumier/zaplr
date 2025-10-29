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
      {/* Hero Section */}
      <section className="flex overflow-hidden relative flex-col justify-center min-h-screen">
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

        <div className="relative z-10 mx-auto max-w-5xl text-center">
          <div className="relative px-8 py-12 rounded-3xl border shadow-2xl backdrop-blur-xl bg-white/5 border-white/10 grain overflow-hidden">
            {/* Animated Gradient Border */}
            <div className="absolute inset-0 rounded-3xl opacity-50 pointer-events-none">
              <div className="absolute inset-[-2px] rounded-3xl bg-gradient-to-r from-orange-500 via-cyan-500 to-purple-500 animate-spin-slow opacity-20 blur-sm"></div>
            </div>

            <div className="relative z-10">
              <div className="flex justify-center mb-8">
                <motion.img
                  src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
                  alt="Zaplr"
                  className="object-contain w-20 h-20"
                  whileHover={{ scale: 1.1, rotate: 5 }}
                  transition={{ type: "spring", stiffness: 300 }}
                />
              </div>

              <TextReveal delay={0.3}>
                <h1 className="mb-6 text-5xl font-bold tracking-tight text-white md:text-6xl lg:text-7xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                  Ditch the mouse
                  <br />
                  <GradientText className="text-transparent bg-clip-text from-orange-500 to-orange-400 bg-linear-to-r">
                    Browse at the speed of thought
                  </GradientText>
                </h1>
              </TextReveal>

              <TextReveal delay={0.4}>
                <p className="mb-3 text-sm font-semibold tracking-wide text-orange-500 uppercase" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                  The keyboard-first macOS navigation tool
                </p>
              </TextReveal>

              <TextReveal delay={0.5}>
                <p className="mx-auto mb-12 max-w-3xl text-xl leading-relaxed text-gray-300 md:text-2xl">
                  Zaplr lets you click any element with your keyboard,{" "}
                  <em className="font-bold">really fast.</em>
                </p>
              </TextReveal>
            </div>

            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.7, duration: 0.6 }}
              className="flex flex-col gap-4 items-center relative z-10"
            >
              <AnimatedButton
                href="/downloads/ZAPLR.dmg"
                download
                className="relative flex gap-3 items-center px-10 py-5 text-lg font-semibold text-white bg-gradient-to-r from-orange-500 to-orange-600 rounded-xl transition-all duration-300 group hover:from-orange-600 hover:to-orange-700 hover:shadow-2xl hover:shadow-orange-500/50 hover:scale-105"
                style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
              >
                <Download className="w-6 h-6 transition-transform group-hover:translate-y-0.5" />
                Download for macOS
                <span className="opacity-0 transition-all group-hover:opacity-100 group-hover:translate-x-1">
                  →
                </span>
                {/* Glow effect */}
                <div className="absolute inset-0 rounded-xl bg-gradient-to-r from-orange-500 to-orange-600 opacity-0 blur-xl transition-opacity group-hover:opacity-50 -z-10"></div>
              </AnimatedButton>

              <motion.a
                href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
                target="_blank"
                rel="noopener noreferrer"
                className="text-sm font-medium text-gray-400 underline transition-colors hover:text-orange-400"
                whileHover={{ scale: 1.05 }}
                whileTap={{ scale: 0.95 }}
              >
                Already have the app? Buy a license
              </motion.a>
            </motion.div>

            <TextReveal delay={0.9}>
              <p className="mt-6 text-sm text-gray-500">
                For macOS 13.0+ | 15-day free trial
              </p>
            </TextReveal>
          </div>
        </div>

        <div className="absolute inset-x-0 bottom-0 h-1/2 from-transparent via-[#0a0a0ab7] to-[#0a0a0a] bg-linear-to-b"></div>
      </section>

      {/* How It Works Section */}
      <HowItWorks />

      {/* Problem Section */}
      <AnimatedSection className="relative px-6 py-32">
        <div className="mx-auto max-w-7xl">
          <div className="mb-16 text-center">
            <TextReveal>
              <h2 className="mb-6 text-5xl font-bold text-white md:text-6xl">
                Doesn't break your flow.
                <br />
                <span className="text-orange-500">Enhance it.</span>
              </h2>
            </TextReveal>
            <TextReveal delay={0.2}>
              <p className="mx-auto max-w-4xl text-xl leading-relaxed text-gray-300">
                Existing tools show{" "}
                <span className="[&>span]:p-0.5 [&>span]:rounded-sm [&>span]:font-semibold [&>span]:text-black [&>span]:bg-yellow-500">
                  <span>AX</span> <span>YY</span> <span>ZZ</span>
                </span>{" "}
                labels on the screen. <br />
                It makes you think and add cognitive load.
                <br />
                <strong>Zaplr eliminates this</strong>.
              </p>
            </TextReveal>
          </div>

          <div className="space-y-8 mt-20 max-w-4xl mx-auto">
            <AnimatedCard
              delay={0.2}
              className="p-8 bg-gradient-to-br rounded-2xl border from-red-900/20 to-red-950/20 border-red-800/30"
            >
              <div className="mb-6 text-sm font-semibold tracking-wider text-red-400 uppercase text-center">
                ❌ Traditional Tools
              </div>
              <VideoWithGradient
                src="/records/cognitive-load.mp4"
                className=""
              />
              <Stagger>
                <div className="flex justify-center mt-5">
                  <div className="">
                    {[
                      "Visual scanning breaks concentration",
                      "Labels change every time",
                      "Cognitive overhead",
                    ].map((item, i) => (
                      <StaggerItem key={i}>
                        <div className="flex gap-3 items-start text-gray-400 mt-2">
                          <span className="text-red-500">✗</span>
                          <span>{item}</span>
                        </div>
                      </StaggerItem>
                    ))}
                  </div>
                </div>
              </Stagger>
            </AnimatedCard>

            <AnimatedCard
              delay={0.4}
              className="p-8 bg-gradient-to-br rounded-2xl border from-green-900/20 to-green-950/20 border-green-800/30"
            >
              <div className="mb-6 text-sm font-semibold tracking-wider text-green-400 uppercase text-center">
                ✅ Zaplr
              </div>
              <VideoWithGradient src="/records/intuitive.mp4" className="" />
              <Stagger>
                <div className="flex justify-center mt-5">
                  <div>
                    {[
                      "Type what you think, instantly",
                      "Natural search that understands intent",
                      "Zero cognitive overhead",
                    ].map((item, i) => (
                      <StaggerItem key={i}>
                        <div className="flex gap-3 items-start text-gray-300 mt-2">
                          <span className="mt-1 text-green-500">✓</span>
                          <span>{item}</span>
                        </div>
                      </StaggerItem>
                    ))}
                  </div>
                </div>
              </Stagger>
            </AnimatedCard>
          </div>
        </div>
      </AnimatedSection>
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
