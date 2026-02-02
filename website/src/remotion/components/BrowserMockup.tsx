import { ReactNode } from "react";

interface BrowserMockupProps {
  children: ReactNode;
  url?: string;
}

export const BrowserMockup = ({ children, url = "notion.so" }: BrowserMockupProps) => {
  return (
    <div className="w-[1400px] h-[900px] bg-[#1e1e1e] rounded-xl overflow-hidden shadow-2xl flex flex-col">
      {/* Title bar */}
      <div className="h-10 bg-[#323232] flex items-center px-4 gap-2 shrink-0">
        {/* Traffic lights */}
        <div className="flex gap-2">
          <div className="w-3 h-3 rounded-full bg-[#ff5f57]" />
          <div className="w-3 h-3 rounded-full bg-[#febc2e]" />
          <div className="w-3 h-3 rounded-full bg-[#28c840]" />
        </div>
        {/* URL bar */}
        <div className="flex-1 flex justify-center">
          <div className="bg-[#1e1e1e] rounded-md px-4 py-1 text-gray-400 text-sm">
            {url}
          </div>
        </div>
        <div className="w-16" />
      </div>
      {/* Content */}
      <div className="flex-1 relative bg-white">
        {children}
      </div>
    </div>
  );
};
