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
import { FloatingIcon } from "@/components/FloatingElements";
import { Hyperspeed } from "@/components/Hyperspeed";

export function Home() {
  return (
    <div className="min-h-screen bg-[#0a0a0a] text-white">
      {/* Hero Section */}
      <section className="flex overflow-hidden relative flex-col justify-center items-center px-6 min-h-screen">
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
            lightPairsPerRoadWay: 40,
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
              leftCars: [0xd856bf, 0x6750a2, 0xc247ac],
              rightCars: [0x03b3c3, 0x0e5ea5, 0x324555],
              sticks: 0x03b3c3,
            },
          }}
        />
        <div className="overflow-hidden absolute inset-0 pointer-events-none">
          <motion.div
            className="absolute top-1/4 left-1/4 w-96 h-96 rounded-full blur-3xl bg-orange-500/10"
            animate={{
              scale: [1, 1.2, 1],
              opacity: [0.3, 0.5, 0.3],
            }}
            transition={{
              duration: 4,
              repeat: Infinity,
              ease: "easeInOut",
            }}
          />
          <motion.div
            className="absolute right-1/4 bottom-1/4 w-96 h-96 rounded-full blur-3xl bg-blue-400/10"
            animate={{
              scale: [1.2, 1, 1.2],
              opacity: [0.5, 0.3, 0.5],
            }}
            transition={{
              duration: 4,
              repeat: Infinity,
              ease: "easeInOut",
              delay: 1,
            }}
          />
        </div>

        <div className="relative z-10 mx-auto max-w-5xl text-center">
          <div className="flex justify-center mb-8">
            <img
              src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
              alt="Zaplr"
              className="object-contain w-20 h-20"
            />
          </div>

          <TextReveal delay={0.3}>
            <h1 className="mb-6 text-6xl font-bold tracking-tight text-white md:text-7xl lg:text-8xl">
              Click with your Keyboard.
              <br />
              <GradientText className="text-transparent bg-clip-text bg-gradient-to-r from-orange-500 to-orange-400">
                At the speed of thought.
              </GradientText>
            </h1>
          </TextReveal>

          <TextReveal delay={0.5}>
            <p className="mx-auto mb-12 max-w-3xl text-xl leading-relaxed text-gray-300 md:text-2xl">
              Zaplr is a command palette for macOS that lets you click any
              interface element without ever touching your mouse. Navigate your
              apps with total fluidity.
            </p>
          </TextReveal>

          <motion.div
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: 0.7, duration: 0.6 }}
            className="flex flex-col gap-4 items-center"
          >
            <AnimatedButton
              href="/downloads/ZAPLR.dmg"
              download
              className="flex gap-3 items-center px-10 py-5 text-lg font-semibold text-white bg-orange-500 rounded-xl transition-all duration-200 group hover:bg-orange-600 hover:shadow-2xl hover:shadow-orange-500/50"
            >
              <Download className="w-6 h-6" />
              Download for macOS
              <span className="opacity-0 transition-opacity group-hover:opacity-100">
                →
              </span>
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
      </section>

      {/* Problem Section */}
      <AnimatedSection className="relative px-6 py-32">
        <div className="mx-auto max-w-6xl">
          <div className="mb-16 text-center">
            <TextReveal>
              <h2 className="mb-6 text-5xl font-bold text-white md:text-6xl">
                Other tools break your flow.
                <br />
                <span className="text-orange-500">We restore it.</span>
              </h2>
            </TextReveal>
            <TextReveal delay={0.2}>
              <p className="mx-auto max-w-4xl text-xl leading-relaxed text-gray-300">
                Label-based tools force you to play "Where's Waldo?" with every
                action. You scan the screen, find a letter, match it, and type.
                That micro-delay pulls you out of your zone. Zaplr eliminates
                this friction. You type what you see, and it works.
              </p>
            </TextReveal>
          </div>

          <div className="grid gap-8 mt-20 md:grid-cols-2">
            <AnimatedCard
              delay={0.2}
              className="p-8 bg-gradient-to-br rounded-2xl border from-red-900/20 to-red-950/20 border-red-800/30"
            >
              <div className="mb-4 text-sm font-semibold tracking-wider text-red-400 uppercase">
                Traditional Tools
              </div>
              <div className="flex justify-center items-center mb-6 rounded-xl border border-gray-800 aspect-video bg-gray-900/50">
                <div className="p-4 text-sm text-center text-gray-600">
                  [GIF: Interface covered with yellow labels [f], [j], [k] with
                  visible user hesitation]
                </div>
              </div>
              <Stagger>
                {[
                  "Visual scanning breaks concentration",
                  "Labels change every time",
                  "Cognitive overhead on dense interfaces",
                ].map((item, i) => (
                  <StaggerItem key={i}>
                    <li className="flex gap-3 items-start text-gray-400">
                      <span className="mt-1 text-red-500">✗</span>
                      <span>{item}</span>
                    </li>
                  </StaggerItem>
                ))}
              </Stagger>
            </AnimatedCard>

            <AnimatedCard
              delay={0.4}
              className="p-8 bg-gradient-to-br rounded-2xl border from-orange-900/20 to-orange-950/20 border-orange-800/30"
            >
              <div className="mb-4 text-sm font-semibold tracking-wider text-orange-400 uppercase">
                Zaplr
              </div>
              <div className="flex justify-center items-center mb-6 rounded-xl border border-gray-800 aspect-video bg-gray-900/50">
                <div className="p-4 text-sm text-center text-gray-600">
                  [GIF: Instant action with fuzzy search, no hesitation]
                </div>
              </div>
              <Stagger>
                {[
                  "Type what you think, instantly",
                  "Natural search that understands intent",
                  "Zero cognitive overhead",
                ].map((item, i) => (
                  <StaggerItem key={i}>
                    <li className="flex gap-3 items-start text-gray-300">
                      <span className="mt-1 text-orange-500">✓</span>
                      <span>{item}</span>
                    </li>
                  </StaggerItem>
                ))}
              </Stagger>
            </AnimatedCard>
          </div>
        </div>
      </AnimatedSection>

      {/* Features Section */}
      <section className="px-6 py-32">
        <div className="mx-auto max-w-7xl">
          <div className="space-y-32">
            {/* Feature 1 */}
            <div className="flex flex-col gap-12 items-center lg:flex-row">
              <AnimatedSlideIn direction="left" className="flex-1 space-y-6">
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Search className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    Type Like a Mess. Find Like a Genius.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="text-xl leading-relaxed text-gray-300">
                    Our search algorithm is built for speed, not perfection.
                    Typos? Reversed or missing letters? No problem. Type an
                    approximation of what you want, and we'll find it instantly.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="right" className="flex-1">
                <motion.div
                  className="flex justify-center items-center p-8 bg-gradient-to-br from-gray-900 rounded-2xl border border-gray-800 shadow-2xl aspect-video to-gray-950"
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <p className="max-w-md text-sm text-center text-gray-600">
                    [GIF: Badly typed query like "rcption" or "boiite" instantly
                    selecting the correct "Reception" or "Boîte" button]
                  </p>
                </motion.div>
              </AnimatedSlideIn>
            </div>

            {/* Feature 2 */}
            <div className="flex flex-col gap-12 items-center lg:flex-row-reverse">
              <AnimatedSlideIn direction="right" className="flex-1 space-y-6">
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Navigation className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    Navigate by Intuition, Not by Guessing.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="text-xl leading-relaxed text-gray-300">
                    Once your search is refined, use arrow keys to move
                    logically. Our spatial navigation algorithm understands
                    interface layout and selects the nearest element in your
                    chosen direction—even when elements aren't perfectly
                    aligned.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="left" className="flex-1">
                <motion.div
                  className="flex justify-center items-center p-8 bg-gradient-to-br from-gray-900 rounded-2xl border border-gray-800 shadow-2xl aspect-video to-gray-950"
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <p className="max-w-md text-sm text-center text-gray-600">
                    [GIF: Selection intelligently jumping from one button to
                    another misaligned element using arrow keys]
                  </p>
                </motion.div>
              </AnimatedSlideIn>
            </div>

            {/* Feature 3 */}
            <div className="flex flex-col gap-12 items-center lg:flex-row">
              <AnimatedSlideIn direction="left" className="flex-1 space-y-6">
                <FloatingIcon delay={0}>
                  <div className="inline-flex justify-center items-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                    <Eye className="w-8 h-8 text-white" />
                  </div>
                </FloatingIcon>
                <TextReveal delay={0.2}>
                  <h3 className="text-4xl font-bold leading-tight text-white md:text-5xl">
                    If You Can See It, You Can Click It.
                  </h3>
                </TextReveal>
                <TextReveal delay={0.4}>
                  <p className="text-xl leading-relaxed text-gray-300">
                    Zaplr works beyond buttons and links. It recognizes desktop
                    icons, menu bar items, and more. For elements without text,
                    we display descriptive labels so you're never lost.
                  </p>
                </TextReveal>
              </AnimatedSlideIn>
              <AnimatedSlideIn direction="right" className="flex-1">
                <motion.div
                  className="flex justify-center items-center p-8 bg-gradient-to-br from-gray-900 rounded-2xl border border-gray-800 shadow-2xl aspect-video to-gray-950"
                  whileHover={{
                    scale: 1.02,
                    boxShadow: "0 25px 50px -12px rgba(251, 146, 60, 0.25)",
                  }}
                  transition={{ duration: 0.3 }}
                >
                  <p className="max-w-md text-sm text-center text-gray-600">
                    [GIF: Overlay activating on macOS desktop showing clear
                    labels under icons ("Photos", "Trash", etc.), then a search
                    selecting one]
                  </p>
                </motion.div>
              </AnimatedSlideIn>
            </div>
          </div>
        </div>
      </section>

      {/* Technical Section */}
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

      {/* Final CTA Section */}
      <AnimatedSection className="overflow-hidden relative px-6 py-32">
        <div className="absolute inset-0">
          <motion.div
            className="absolute top-1/2 left-1/4 w-96 h-96 rounded-full blur-3xl bg-orange-500/20"
            animate={{
              x: [0, 50, 0],
              scale: [1, 1.1, 1],
            }}
            transition={{
              duration: 8,
              repeat: Infinity,
              ease: "easeInOut",
            }}
          />
          <motion.div
            className="absolute top-1/2 right-1/4 w-96 h-96 rounded-full blur-3xl bg-blue-400/20"
            animate={{
              x: [0, -50, 0],
              scale: [1.1, 1, 1.1],
            }}
            transition={{
              duration: 8,
              repeat: Infinity,
              ease: "easeInOut",
              delay: 2,
            }}
          />
        </div>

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

      {/* Footer */}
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
                © 2025 Zaplr. Navigate at the speed of thought.
              </span>
            </div>

            <div className="flex gap-8 items-center">
              <motion.a
                href="#contact"
                className="flex gap-2 items-center text-gray-400 transition-colors hover:text-orange-500"
                whileHover={{ scale: 1.1, y: -2 }}
                whileTap={{ scale: 0.95 }}
              >
                <Mail className="w-4 h-4" />
                Contact
              </motion.a>
              <motion.a
                href="#privacy"
                className="text-gray-400 transition-colors hover:text-orange-500"
                whileHover={{ scale: 1.1, y: -2 }}
                whileTap={{ scale: 0.95 }}
              >
                Privacy Policy
              </motion.a>
              <motion.a
                href="#twitter"
                className="flex gap-2 items-center text-gray-400 transition-colors hover:text-blue-400"
                whileHover={{ scale: 1.1, y: -2 }}
                whileTap={{ scale: 0.95 }}
              >
                <Twitter className="w-4 h-4" />
                Twitter
              </motion.a>
            </div>
          </div>
        </div>
      </motion.footer>
    </div>
  );
}
