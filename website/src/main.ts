import "./index.css";

// Add 'js' class to enable JavaScript-dependent animations
document.documentElement.classList.add('js');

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
    const icon = button.querySelector("svg");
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

// Scroll reveal animations with Intersection Observer
const animateElements = document.querySelectorAll("[data-animate]");

const animateObserver = new IntersectionObserver(
  (entries) => {
    entries.forEach((entry) => {
      if (entry.isIntersecting) {
        const delay = parseFloat(entry.target.getAttribute("data-delay") || "0");
        setTimeout(() => {
          entry.target.classList.add("animate");
        }, delay * 1000);
        animateObserver.unobserve(entry.target);
      }
    });
  },
  { threshold: 0.3 }
);

animateElements.forEach((el) => {
  animateObserver.observe(el);
});

// Header fade-in animation
const header = document.getElementById("header");
if (header) {
  header.classList.add("js-fade-in");
  header.style.top = "12px"; // Start 20px higher than normal (32px - 20px)
  header.style.transition = "opacity 0.6s ease-out, top 0.6s ease-out";

  setTimeout(() => {
    header.classList.remove("js-fade-in");
    header.style.top = "32px"; // Back to normal (Tailwind's top-8)
  }, 50);
}

// Play icon pulse animation
const playIcon = document.getElementById("play-icon");
if (playIcon) {
  playIcon.classList.add("pulse-animate");
}
