export default function Problem() {
  return (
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
              <div className="text-gray-600 text-sm">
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
              <div className="text-gray-600 text-sm">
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
  );
}
