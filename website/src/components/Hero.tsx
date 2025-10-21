import { Download } from 'lucide-react';

export default function Hero() {
  return (
    <section className="min-h-screen flex flex-col items-center justify-center px-6 relative overflow-hidden">
      <div className="absolute inset-0 overflow-hidden">
        <div className="absolute top-1/4 left-1/4 w-96 h-96 bg-orange-500/10 rounded-full blur-3xl animate-pulse"></div>
        <div className="absolute bottom-1/4 right-1/4 w-96 h-96 bg-blue-400/10 rounded-full blur-3xl animate-pulse delay-1000"></div>
      </div>

      <div className="relative z-10 max-w-5xl mx-auto text-center">
        <div className="mb-8 flex justify-center">
          <img
            src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
            alt="Zaplr Logo"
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
  );
}
