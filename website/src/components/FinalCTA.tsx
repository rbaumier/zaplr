import { Download } from 'lucide-react';

export default function FinalCTA() {
  return (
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

        <button className="group bg-orange-500 hover:bg-orange-600 text-white px-12 py-6 rounded-xl text-xl font-semibold transition-all duration-200 hover:scale-105 hover:shadow-2xl hover:shadow-orange-500/50 flex items-center gap-4 mx-auto">
          <Download className="w-7 h-7" />
          Download for macOS
          <span className="opacity-0 group-hover:opacity-100 transition-opacity text-2xl">→</span>
        </button>

        <p className="text-gray-500 text-sm mt-8">
          Free Beta • macOS 13.0+ • No credit card required
        </p>
      </div>
    </section>
  );
}
