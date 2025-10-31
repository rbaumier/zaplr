import { motion } from "framer-motion";
import { useEffect, useState, useRef } from "react";
import { ZaplrLogo } from "@/components/ZaplrLogo";

export function Header() {
  const [activeSection, setActiveSection] = useState("top");
  const visibleSectionsRef = useRef<Set<string>>(new Set(["top"]));

  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          const id = entry.target.id || "top";

          if (entry.isIntersecting) {
            visibleSectionsRef.current.add(id);
          } else {
            visibleSectionsRef.current.delete(id);
          }
        });

        // Find the topmost visible section
        const sectionOrder = ["top", "features", "pricing", "faq"];
        const topSection = sectionOrder.find((id) =>
          visibleSectionsRef.current.has(id)
        );

        if (topSection) {
          setActiveSection(topSection);
        }
      },
      { threshold: 0.3 }
    );

    const sections = ["top", "features", "pricing", "faq"];
    sections.forEach((id) => {
      const element = document.getElementById(id);
      if (element) observer.observe(element);
    });

    return () => observer.disconnect();
  }, []);

  const scrollToSection = (id: string) => {
    const element = document.getElementById(id);
    if (element) {
      element.scrollIntoView({ behavior: "smooth" });
    } else if (id === "top") {
      window.scrollTo({ top: 0, behavior: "smooth" });
    }
  };

  const isActive = (section: string) => {
    if (section === "top" && activeSection === "top") return true;
    return activeSection === section;
  };

  return (
    <motion.header
      initial={{ opacity: 0, y: -20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.6 }}
      className="fixed top-8 left-1/2 -translate-x-1/2 z-50"
    >
      <nav className="flex items-center gap-1 bg-white/[0.02] backdrop-blur-sm ring-1 ring-white/10 px-2 py-2">
        <button
          onClick={() => scrollToSection("top")}
          className={`px-3 py-2 transition-colors ${
            isActive("top") ? "bg-white/10" : "hover:bg-white/5"
          }`}
        >
          <ZaplrLogo size={14} />
        </button>
        <button
          onClick={() => scrollToSection("features")}
          className={`px-4 py-2 text-sm font-semibold transition-colors ${
            isActive("features")
              ? "text-white bg-white/10"
              : "text-gray-400 hover:text-white hover:bg-white/5"
          }`}
        >
          Features
        </button>
        <button
          onClick={() => scrollToSection("pricing")}
          className={`px-4 py-2 text-sm font-semibold transition-colors ${
            isActive("pricing")
              ? "text-white bg-white/10"
              : "text-gray-400 hover:text-white hover:bg-white/5"
          }`}
        >
          Pricing
        </button>
        <button
          onClick={() => scrollToSection("faq")}
          className={`px-4 py-2 text-sm font-semibold transition-colors ${
            isActive("faq")
              ? "text-white bg-white/10"
              : "text-gray-400 hover:text-white hover:bg-white/5"
          }`}
        >
          FAQ
        </button>
      </nav>
    </motion.header>
  );
}
