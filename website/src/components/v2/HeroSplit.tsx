import { motion } from "framer-motion";

export function HeroSplit() {
  return (
    <div className="relative isolate overflow-hidden bg-black">
      {/* Dashed Top Right Fade Grid */}
      <div
        className="absolute inset-0 z-0"
        style={{
          backgroundImage: `
            linear-gradient(to right, rgba(165, 180, 252, 0.3) 1px, transparent 1px),
            linear-gradient(to bottom, rgba(165, 180, 252, 0.3) 1px, transparent 1px)
          `,
          backgroundSize: "40px 40px",
          backgroundPosition: "0 0, 0 0",
          maskImage: `
              repeating-linear-gradient(
                  to right,
                  black 0px,
                  black 3px,
                  transparent 3px,
                  transparent 8px
                ),
                repeating-linear-gradient(
                  to bottom,
                  black 0px,
                  black 3px,
                  transparent 3px,
                  transparent 8px
                ),
                radial-gradient(ellipse 80% 80% at 100% 0%, #000 50%, transparent 90%)
          `,
          WebkitMaskImage: `
        repeating-linear-gradient(
                  to right,
                  black 0px,
                  black 3px,
                  transparent 3px,
                  transparent 8px
                ),
                repeating-linear-gradient(
                  to bottom,
                  black 0px,
                  black 3px,
                  transparent 3px,
                  transparent 8px
                ),
                radial-gradient(ellipse 80% 80% at 100% 0%, #000 50%, transparent 90%)
          `,
          maskComposite: "intersect",
          WebkitMaskComposite: "source-in",
        }}
      />

      <div className="mx-auto max-w-7xl px-6 pt-24 pb-32 sm:pt-32 lg:px-8 lg:pt-40 lg:pb-48">
        {/* Single centered content */}
        <div className="mx-auto max-w-4xl text-center">
          {/* ONE BIG WHITE TITLE - Max 64px */}
          <motion.h1
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.6, delay: 0.1 }}
            className="mt-8 text-5xl font-bold tracking-tight text-white sm:text-6xl"
            style={{ letterSpacing: "-0.03em" }}
          >
            Navigate macOS at the
            <br />
            Speed of Thought
          </motion.h1>

          {/* Small gray subtitle */}
          <motion.p
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.6, delay: 0.2 }}
            className="mx-auto mt-6 max-w-2xl text-lg text-gray-400"
          >
            Stop reaching for your mouse. Navigate any macOS app instantly with keyboard superpowers.
          </motion.p>

          {/* Single CTA - white button like Raycast */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.6, delay: 0.3 }}
            className="mt-10 flex items-center justify-center gap-x-6"
          >
            <a
              href="/downloads/ZAPLR.dmg"
              download
              className="inline-flex items-center gap-2 rounded-lg bg-white px-3 py-2 text-sm font-semibold text-black hover:bg-gray-100 transition-all duration-200"
            >
              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 16 16" className="w-4 h-4">
                <path fill="currentColor" d="M12.665 15.358c-.905.844-1.893.711-2.843.311-1.006-.409-1.93-.427-2.991 0-1.33.551-2.03.391-2.825-.31C-.498 10.886.166 4.078 5.28 3.83c1.246.062 2.114.657 2.843.71 1.09-.213 2.133-.826 3.296-.746 1.393.107 2.446.64 3.138 1.6-2.88 1.662-2.197 5.315.443 6.337-.526 1.333-1.21 2.657-2.345 3.635zM8.03 3.778C7.892 1.794 9.563.16 11.483 0c.268 2.293-2.16 4-3.452 3.777"></path>
              </svg>
              Download for Mac
            </a>
          </motion.div>

          {/* Minimal info */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            transition={{ duration: 0.6, delay: 0.4 }}
            className="mt-4 text-sm text-gray-500"
          >
            macOS 13.0+ • 15-day free trial
          </motion.div>
        </div>

        {/* Large video/demo mockup */}
        <motion.div
          initial={{ opacity: 0, y: 40 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.8, delay: 0.5 }}
          className="mx-auto mt-16 max-w-5xl sm:mt-24"
        >
          <div className="relative rounded-xl bg-white/[0.02] p-2 ring-1 ring-white/10 backdrop-blur-sm">
            {/* Subtle inset highlight - Raycast style */}
            <div className="absolute inset-0 rounded-xl bg-gradient-to-b from-white/5 via-transparent to-transparent pointer-events-none" />

            <div className="aspect-[16/10] w-full overflow-hidden rounded-lg bg-black/50 ring-1 ring-white/5">
              {/* Video Placeholder */}
              <div className="flex items-center justify-center h-full">
                <div className="text-center space-y-6">
                  <motion.div
                    animate={{
                      scale: [1, 1.05, 1],
                    }}
                    transition={{
                      duration: 3,
                      repeat: Infinity,
                      ease: "easeInOut",
                    }}
                    className="mx-auto w-20 h-20 rounded-2xl bg-white/5 ring-1 ring-white/10 flex items-center justify-center backdrop-blur-sm"
                  >
                    <svg
                      className="w-10 h-10 text-white/80"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        strokeLinecap="round"
                        strokeLinejoin="round"
                        strokeWidth={1.5}
                        d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                      />
                      <path
                        strokeLinecap="round"
                        strokeLinejoin="round"
                        strokeWidth={1.5}
                        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                  </motion.div>
                  <div className="text-sm font-medium text-gray-400">
                    Watch Demo
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Subtle glow underneath */}
          <div className="absolute inset-x-0 -bottom-40 h-80 bg-gradient-to-t from-indigo-950/20 to-transparent blur-3xl -z-10" />
        </motion.div>
      </div>
    </div>
  );
}
