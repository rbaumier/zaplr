import { Download, Search, Navigation, Eye, Zap, Mail, Twitter } from 'lucide-react';

export function Home() {
  return (
    <div className="min-h-screen bg-[#0a0a0a] text-white">
      {/* Hero Section */}
      <section className="min-h-screen flex flex-col items-center justify-center px-6 relative overflow-hidden">
        <div className="absolute inset-0 overflow-hidden">
          <div className="absolute top-1/4 left-1/4 w-96 h-96 bg-orange-500/10 rounded-full blur-3xl animate-pulse"></div>
          <div className="absolute bottom-1/4 right-1/4 w-96 h-96 bg-blue-400/10 rounded-full blur-3xl animate-pulse delay-1000"></div>
        </div>

        <div className="relative z-10 max-w-5xl mx-auto text-center">
          <div className="mb-8 flex justify-center">
            <img
              src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
              alt="Zaplr"
              className="h-20 w-20 object-contain"
            />
          </div>

          <h1 className="text-6xl md:text-7xl lg:text-8xl font-bold text-white mb-6 tracking-tight">
            Click with your Keyboard.
            <br />
            <span className="bg-gradient-to-r from-orange-500 to-orange-400 bg-clip-text text-transparent">
              At the speed of thought.
            </span>
          </h1>

          <p className="text-xl md:text-2xl text-gray-300 mb-12 max-w-3xl mx-auto leading-relaxed">
            Zaplr is a command palette for macOS that lets you click any interface element without ever touching your mouse. Navigate your apps with total fluidity.
          </p>

          <div className="flex flex-col items-center gap-4">
            <a
              href="/downloads/ZAPLR.dmg"
              download
              className="group bg-orange-500 hover:bg-orange-600 text-white px-10 py-5 rounded-xl text-lg font-semibold transition-all duration-200 hover:scale-105 hover:shadow-2xl hover:shadow-orange-500/50 flex items-center gap-3"
            >
              <Download className="w-6 h-6" />
              Download for macOS
              <span className="opacity-0 group-hover:opacity-100 transition-opacity">→</span>
            </a>

            <a
              href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
              target="_blank"
              rel="noopener noreferrer"
              className="text-gray-400 hover:text-orange-400 text-sm font-medium transition-colors underline"
            >
              Already have the app? Buy a license
            </a>
          </div>

          <p className="text-gray-500 text-sm mt-6">
            For macOS 13.0+ | 15-day free trial
          </p>
        </div>
      </section>

      {/* Problem Section */}
      <section className="py-32 px-6 relative">
        <div className="max-w-6xl mx-auto">
          <div className="text-center mb-16">
            <h2 className="text-5xl md:text-6xl font-bold text-white mb-6">
              Other tools break your flow.
              <br />
              <span className="text-orange-500">We restore it.</span>
            </h2>
            <p className="text-xl text-gray-300 max-w-4xl mx-auto leading-relaxed">
              Label-based tools force you to play "Where's Waldo?" with every action. You scan the screen, find a letter, match it, and type. That micro-delay pulls you out of your zone. Zaplr eliminates this friction. You type what you see, and it works.
            </p>
          </div>

          <div className="grid md:grid-cols-2 gap-8 mt-20">
            <div className="bg-gradient-to-br from-red-900/20 to-red-950/20 border border-red-800/30 rounded-2xl p-8">
              <div className="text-red-400 text-sm font-semibold mb-4 uppercase tracking-wider">
                Traditional Tools
              </div>
              <div className="aspect-video bg-gray-900/50 rounded-xl mb-6 flex items-center justify-center border border-gray-800">
                <div className="text-gray-600 text-sm text-center p-4">
                  [GIF: Interface covered with yellow labels [f], [j], [k] with visible user hesitation]
                </div>
              </div>
              <ul className="space-y-3 text-gray-400">
                <li className="flex items-start gap-3">
                  <span className="text-red-500 mt-1">✗</span>
                  <span>Visual scanning breaks concentration</span>
                </li>
                <li className="flex items-start gap-3">
                  <span className="text-red-500 mt-1">✗</span>
                  <span>Labels change every time</span>
                </li>
                <li className="flex items-start gap-3">
                  <span className="text-red-500 mt-1">✗</span>
                  <span>Cognitive overhead on dense interfaces</span>
                </li>
              </ul>
            </div>

            <div className="bg-gradient-to-br from-orange-900/20 to-orange-950/20 border border-orange-800/30 rounded-2xl p-8">
              <div className="text-orange-400 text-sm font-semibold mb-4 uppercase tracking-wider">
                Zaplr
              </div>
              <div className="aspect-video bg-gray-900/50 rounded-xl mb-6 flex items-center justify-center border border-gray-800">
                <div className="text-gray-600 text-sm text-center p-4">
                  [GIF: Instant action with fuzzy search, no hesitation]
                </div>
              </div>
              <ul className="space-y-3 text-gray-300">
                <li className="flex items-start gap-3">
                  <span className="text-orange-500 mt-1">✓</span>
                  <span>Type what you think, instantly</span>
                </li>
                <li className="flex items-start gap-3">
                  <span className="text-orange-500 mt-1">✓</span>
                  <span>Natural search that understands intent</span>
                </li>
                <li className="flex items-start gap-3">
                  <span className="text-orange-500 mt-1">✓</span>
                  <span>Zero cognitive overhead</span>
                </li>
              </ul>
            </div>
          </div>
        </div>
      </section>

      {/* Features Section */}
      <section className="py-32 px-6">
        <div className="max-w-7xl mx-auto">
          <div className="space-y-32">
            {/* Feature 1 */}
            <div className="flex flex-col lg:flex-row gap-12 items-center">
              <div className="flex-1 space-y-6">
                <div className="inline-flex items-center justify-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                  <Search className="w-8 h-8 text-white" />
                </div>
                <h3 className="text-4xl md:text-5xl font-bold text-white leading-tight">
                  Type Like a Mess. Find Like a Genius.
                </h3>
                <p className="text-xl text-gray-300 leading-relaxed">
                  Our search algorithm is built for speed, not perfection. Typos? Reversed or missing letters? No problem. Type an approximation of what you want, and we'll find it instantly.
                </p>
              </div>
              <div className="flex-1">
                <div className="aspect-video bg-gradient-to-br from-gray-900 to-gray-950 rounded-2xl border border-gray-800 flex items-center justify-center p-8 shadow-2xl">
                  <p className="text-gray-600 text-sm text-center max-w-md">
                    [GIF: Badly typed query like "rcption" or "boiite" instantly selecting the correct "Reception" or "Boîte" button]
                  </p>
                </div>
              </div>
            </div>

            {/* Feature 2 */}
            <div className="flex flex-col lg:flex-row-reverse gap-12 items-center">
              <div className="flex-1 space-y-6">
                <div className="inline-flex items-center justify-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                  <Navigation className="w-8 h-8 text-white" />
                </div>
                <h3 className="text-4xl md:text-5xl font-bold text-white leading-tight">
                  Navigate by Intuition, Not by Guessing.
                </h3>
                <p className="text-xl text-gray-300 leading-relaxed">
                  Once your search is refined, use arrow keys to move logically. Our spatial navigation algorithm understands interface layout and selects the nearest element in your chosen direction—even when elements aren't perfectly aligned.
                </p>
              </div>
              <div className="flex-1">
                <div className="aspect-video bg-gradient-to-br from-gray-900 to-gray-950 rounded-2xl border border-gray-800 flex items-center justify-center p-8 shadow-2xl">
                  <p className="text-gray-600 text-sm text-center max-w-md">
                    [GIF: Selection intelligently jumping from one button to another misaligned element using arrow keys]
                  </p>
                </div>
              </div>
            </div>

            {/* Feature 3 */}
            <div className="flex flex-col lg:flex-row gap-12 items-center">
              <div className="flex-1 space-y-6">
                <div className="inline-flex items-center justify-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                  <Eye className="w-8 h-8 text-white" />
                </div>
                <h3 className="text-4xl md:text-5xl font-bold text-white leading-tight">
                  If You Can See It, You Can Click It.
                </h3>
                <p className="text-xl text-gray-300 leading-relaxed">
                  Zaplr works beyond buttons and links. It recognizes desktop icons, menu bar items, and more. For elements without text, we display descriptive labels so you're never lost.
                </p>
              </div>
              <div className="flex-1">
                <div className="aspect-video bg-gradient-to-br from-gray-900 to-gray-950 rounded-2xl border border-gray-800 flex items-center justify-center p-8 shadow-2xl">
                  <p className="text-gray-600 text-sm text-center max-w-md">
                    [GIF: Overlay activating on macOS desktop showing clear labels under icons ("Photos", "Trash", etc.), then a search selecting one]
                  </p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* Technical Section */}
      <section className="py-32 px-6 relative overflow-hidden">
        <div className="absolute inset-0">
          <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] bg-blue-400/5 rounded-full blur-3xl"></div>
        </div>

        <div className="max-w-4xl mx-auto text-center relative z-10">
          <div className="inline-flex items-center justify-center w-20 h-20 bg-gradient-to-br from-blue-400 to-blue-500 rounded-3xl mb-8 shadow-2xl shadow-blue-400/30">
            <Zap className="w-10 h-10 text-white" />
          </div>

          <h2 className="text-5xl md:text-6xl font-bold text-white mb-8">
            Built for{' '}
            <span className="bg-gradient-to-r from-blue-400 via-orange-500 to-orange-400 bg-clip-text text-transparent">
              Ludicrous Speed
            </span>
            .
          </h2>

          <p className="text-xl md:text-2xl text-gray-300 leading-relaxed mb-12">
            We're obsessed with performance. That's why our filtering and scoring logic is written in{' '}
            <span className="text-orange-500 font-semibold">Rust</span>, guaranteeing near-instantaneous response.
            The only bottleneck is macOS's Accessibility API itself. Everything else is pure speed.
          </p>

          <div className="grid md:grid-cols-3 gap-6 mt-16">
            <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-6">
              <div className="text-4xl font-bold text-orange-500 mb-2">&lt;10ms</div>
              <div className="text-gray-400">Average response time</div>
            </div>
            <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-6">
              <div className="text-4xl font-bold text-blue-400 mb-2">Rust</div>
              <div className="text-gray-400">Core engine language</div>
            </div>
            <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-6">
              <div className="text-4xl font-bold text-orange-500 mb-2">Zero</div>
              <div className="text-gray-400">Mental overhead</div>
            </div>
          </div>
        </div>
      </section>

      {/* Final CTA Section */}
      <section className="py-32 px-6 relative overflow-hidden">
        <div className="absolute inset-0">
          <div className="absolute top-1/2 left-1/4 w-96 h-96 bg-orange-500/20 rounded-full blur-3xl"></div>
          <div className="absolute top-1/2 right-1/4 w-96 h-96 bg-blue-400/20 rounded-full blur-3xl"></div>
        </div>

        <div className="max-w-4xl mx-auto text-center relative z-10">
          <h2 className="text-5xl md:text-6xl font-bold text-white mb-8">
            Ready to Reclaim Your{' '}
            <span className="text-orange-500">Flow State</span>?
          </h2>

          <p className="text-xl md:text-2xl text-gray-300 mb-12 leading-relaxed">
            Stop letting your mouse dictate your speed. Install Zaplr and start navigating at the speed of thought.
          </p>

          <div className="flex flex-col items-center gap-4">
            <a
              href="/downloads/ZAPLR.dmg"
              download
              className="group bg-orange-500 hover:bg-orange-600 text-white px-12 py-6 rounded-xl text-xl font-semibold transition-all duration-200 hover:scale-105 hover:shadow-2xl hover:shadow-orange-500/50 flex items-center gap-4"
            >
              <Download className="w-7 h-7" />
              Download for macOS
              <span className="opacity-0 group-hover:opacity-100 transition-opacity text-2xl">→</span>
            </a>

            <a
              href="https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW"
              target="_blank"
              rel="noopener noreferrer"
              className="text-gray-400 hover:text-orange-400 font-medium transition-colors underline"
            >
              Buy a license
            </a>
          </div>

          <p className="text-gray-500 text-sm mt-8">
            15-day free trial • macOS 13.0+ • No credit card required
          </p>
        </div>
      </section>

      {/* Footer */}
      <footer className="border-t border-gray-900 py-12 px-6">
        <div className="max-w-7xl mx-auto">
          <div className="flex flex-col md:flex-row justify-between items-center gap-6">
            <div className="flex items-center gap-3">
              <img
                src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
                alt="Zaplr"
                className="h-8 w-8 object-contain"
              />
              <span className="text-gray-400 text-sm">
                © 2025 Zaplr. Navigate at the speed of thought.
              </span>
            </div>

            <div className="flex items-center gap-8">
              <a
                href="#contact"
                className="text-gray-400 hover:text-orange-500 transition-colors flex items-center gap-2"
              >
                <Mail className="w-4 h-4" />
                Contact
              </a>
              <a
                href="#privacy"
                className="text-gray-400 hover:text-orange-500 transition-colors"
              >
                Privacy Policy
              </a>
              <a
                href="#twitter"
                className="text-gray-400 hover:text-blue-400 transition-colors flex items-center gap-2"
              >
                <Twitter className="w-4 h-4" />
                Twitter
              </a>
            </div>
          </div>
        </div>
      </footer>
    </div>
  );
}
