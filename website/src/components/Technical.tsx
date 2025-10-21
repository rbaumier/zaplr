import { Zap } from 'lucide-react';

export default function Technical() {
  return (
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
  );
}
