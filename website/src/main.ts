import "./index.css";
import {
  createIcons,
  Check,
  ChevronDown,
  Eye,
  Keyboard,
  Mail,
  Navigation,
  Search,
  Target,
  Twitter,
  Zap
} from "lucide";
import { animate, inView } from "motion";

// Initialize Lucide icons (only the ones we use)
createIcons({
  icons: {
    Check,
    ChevronDown,
    Eye,
    Keyboard,
    Mail,
    Navigation,
    Search,
    Target,
    Twitter,
    Zap
  }
});

// Update copyright year
const copyrightEl = document.getElementById("copyright");
if (copyrightEl) {
  copyrightEl.textContent = `© ${new Date().getFullYear()} Zaplr. Navigate at the speed of thought.`;
}

// Navigation scroll functionality
const navButtons = document.querySelectorAll("[data-scroll-to]");
navButtons.forEach((button) => {
  button.addEventListener("click", () => {
    const target = button.getAttribute("data-scroll-to");
    if (!target) return;

    const element = document.getElementById(target);
    if (element) {
      element.scrollIntoView({ behavior: "smooth" });
    } else if (target === "top") {
      window.scrollTo({ top: 0, behavior: "smooth" });
    }
  });
});

// Navigation active state with Intersection Observer
const visibleSections = new Set<string>(["top"]);
let activeSection = "top";

const updateActiveNav = () => {
  const navItems = {
    top: document.getElementById("nav-top"),
    features: document.getElementById("nav-features"),
    pricing: document.getElementById("nav-pricing"),
    faq: document.getElementById("nav-faq"),
  };

  Object.entries(navItems).forEach(([id, el]) => {
    if (!el) return;

    if (id === activeSection) {
      el.classList.add("bg-white/10");
      el.classList.remove("hover:bg-white/5");

      if (id !== "top") {
        el.classList.add("text-white");
        el.classList.remove("text-gray-400", "hover:text-white");
      }
    } else {
      el.classList.remove("bg-white/10");
      el.classList.add("hover:bg-white/5");

      if (id !== "top") {
        el.classList.remove("text-white");
        el.classList.add("text-gray-400", "hover:text-white");
      }
    }
  });
};

const observer = new IntersectionObserver(
  (entries) => {
    entries.forEach((entry) => {
      const id = entry.target.id || "top";

      if (entry.isIntersecting) {
        visibleSections.add(id);
      } else {
        visibleSections.delete(id);
      }
    });

    const sectionOrder = ["top", "features", "pricing", "faq"];
    const topSection = sectionOrder.find((id) => visibleSections.has(id));

    if (topSection && topSection !== activeSection) {
      activeSection = topSection;
      updateActiveNav();
    }
  },
  { threshold: 0.3 }
);

// Observe sections
["top", "features", "pricing", "faq"].forEach((id) => {
  const element = document.getElementById(id);
  if (element) observer.observe(element);
});

// FAQ Accordion
const faqButtons = document.querySelectorAll(".faq-button");
faqButtons.forEach((button, index) => {
  button.addEventListener("click", () => {
    const content = button.nextElementSibling as HTMLElement;
    const icon = button.querySelector("[data-lucide]");
    const isOpen = content.style.maxHeight !== "0px" && content.style.maxHeight !== "";

    if (isOpen) {
      // Close
      content.style.maxHeight = "0";
      content.style.opacity = "0";
      icon?.classList.add("-rotate-90");
      icon?.classList.remove("rotate-0");
    } else {
      // Open
      content.style.maxHeight = content.scrollHeight + "px";
      content.style.opacity = "1";
      icon?.classList.remove("-rotate-90");
      icon?.classList.add("rotate-0");
    }
  });
});

// Animations with Motion
const animateElements = document.querySelectorAll("[data-animate]");

animateElements.forEach((el) => {
  const animType = el.getAttribute("data-animate");
  const delay = parseFloat(el.getAttribute("data-delay") || "0");

  if (animType === "fade-up") {
    (el as HTMLElement).style.opacity = "0";
    (el as HTMLElement).style.transform = "translateY(20px)";

    inView(
      el as HTMLElement,
      () => {
        animate(
          el as HTMLElement,
          { opacity: 1, y: 0 },
          { duration: 0.6, delay }
        );
      },
      { amount: 0.3 }
    );
  } else if (animType === "fade-in") {
    (el as HTMLElement).style.opacity = "0";

    inView(
      el as HTMLElement,
      () => {
        animate(el as HTMLElement, { opacity: 1 }, { duration: 0.6, delay });
      },
      { amount: 0.3 }
    );
  }
});

// Header fade-in animation
const header = document.getElementById("header");
if (header) {
  header.style.opacity = "0";
  header.style.transform = "translate(-50%, -20px)";

  animate(
    header,
    {
      opacity: 1,
      y: 0,
    },
    { duration: 0.6 }
  );
}

// Play icon pulse animation
const playIcon = document.getElementById("play-icon");
if (playIcon) {
  animate(
    playIcon,
    { scale: [1, 1.05, 1] },
    { duration: 3, repeat: Infinity, easing: "ease-in-out" }
  );
}
