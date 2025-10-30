import { Mail, Twitter } from 'lucide-react';

export default function Footer() {
  return (
    <footer className="border-t border-slate-900 py-12 px-6">
      <div className="max-w-7xl mx-auto">
        <div className="flex flex-col md:flex-row justify-between items-center gap-6">
          <div className="flex items-center gap-3">
            <img
              src="https://i.ibb.co/spHn2DNY/logo-zaplr.png"
              alt="Zaplr"
              className="h-8 w-8 object-contain"
            />
            <span className="text-slate-400 text-sm">
              © 2025 Zaplr. Navigate at the speed of thought.
            </span>
          </div>

          <div className="flex items-center gap-8">
            <a
              href="#contact"
              className="text-slate-400 hover:text-indigo-400 transition-colors flex items-center gap-2"
            >
              <Mail className="w-4 h-4" />
              Contact
            </a>
            <a
              href="#privacy"
              className="text-slate-400 hover:text-indigo-400 transition-colors"
            >
              Privacy Policy
            </a>
            <a
              href="#twitter"
              className="text-slate-400 hover:text-violet-400 transition-colors flex items-center gap-2"
            >
              <Twitter className="w-4 h-4" />
              Twitter
            </a>
          </div>
        </div>
      </div>
    </footer>
  );
}
