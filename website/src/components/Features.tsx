import { Search, Navigation, Eye } from 'lucide-react';

const features = [
  {
    icon: Search,
    title: 'Type Like a Mess. Find Like a Genius.',
    description: 'Our search algorithm is built for speed, not perfection. Typos? Reversed or missing letters? No problem. Type an approximation of what you want, and we\'ll find it instantly.',
    gifPlaceholder: '[GIF: Badly typed query like "rcption" or "boiite" instantly selecting the correct "Reception" or "Boîte" button]',
    reverse: false
  },
  {
    icon: Navigation,
    title: 'Navigate by Intuition, Not by Guessing.',
    description: 'Once your search is refined, use arrow keys to move logically. Our spatial navigation algorithm understands interface layout and selects the nearest element in your chosen direction—even when elements aren\'t perfectly aligned.',
    gifPlaceholder: '[GIF: Selection intelligently jumping from one button to another misaligned element using arrow keys]',
    reverse: true
  },
  {
    icon: Eye,
    title: 'If You Can See It, You Can Click It.',
    description: 'Zaplr works beyond buttons and links. It recognizes desktop icons, menu bar items, and more. For elements without text, we display descriptive labels so you\'re never lost.',
    gifPlaceholder: '[GIF: Overlay activating on macOS desktop showing clear labels under icons ("Photos", "Trash", etc.), then a search selecting one]',
    reverse: false
  }
];

export default function Features() {
  return (
    <section className="py-32 px-6">
      <div className="max-w-7xl mx-auto">
        <div className="space-y-32">
          {features.map((feature, index) => (
            <div
              key={index}
              className={`flex flex-col ${
                feature.reverse ? 'lg:flex-row-reverse' : 'lg:flex-row'
              } gap-12 items-center`}
            >
              <div className="flex-1 space-y-6">
                <div className="inline-flex items-center justify-center w-16 h-16 bg-gradient-to-br from-orange-500 to-orange-600 rounded-2xl shadow-lg shadow-orange-500/30">
                  <feature.icon className="w-8 h-8 text-white" />
                </div>
                <h3 className="text-4xl md:text-5xl font-bold text-white leading-tight">
                  {feature.title}
                </h3>
                <p className="text-xl text-gray-300 leading-relaxed">
                  {feature.description}
                </p>
              </div>
              <div className="flex-1">
                <div className="aspect-video bg-gradient-to-br from-gray-900 to-gray-950 rounded-2xl border border-gray-800 flex items-center justify-center p-8 shadow-2xl">
                  <p className="text-gray-600 text-sm text-center max-w-md">
                    {feature.gifPlaceholder}
                  </p>
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
