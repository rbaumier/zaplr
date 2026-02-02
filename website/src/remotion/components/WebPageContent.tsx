interface WebPageContentProps {
  highlightedElements?: number[];
  selectedElement?: number | null;
}

export const WebPageContent = ({ highlightedElements = [], selectedElement }: WebPageContentProps) => {
  const elements = [
    { id: 1, x: 24, y: 20, w: 100, h: 36, label: "Home", type: "nav" },
    { id: 2, x: 140, y: 20, w: 100, h: 36, label: "Product", type: "nav" },
    { id: 3, x: 256, y: 20, w: 100, h: 36, label: "Docs", type: "nav" },
    { id: 4, x: 1180, y: 20, w: 100, h: 36, label: "Sign in", type: "nav" },
    { id: 5, x: 1290, y: 20, w: 90, h: 36, label: "Sign up", type: "cta" },
    { id: 6, x: 400, y: 300, w: 540, h: 80, label: "Your workspace, reimagined", type: "heading" },
    { id: 7, x: 550, y: 420, w: 240, h: 50, label: "Get started free", type: "cta" },
    { id: 8, x: 400, y: 520, w: 260, h: 200, label: "Feature 1", type: "card" },
    { id: 9, x: 700, y: 520, w: 260, h: 200, label: "Feature 2", type: "card" },
    { id: 10, x: 1000, y: 520, w: 260, h: 200, label: "Feature 3", type: "card" },
  ];

  const getHighlightColor = (id: number) => {
    if (selectedElement === id) return "rgba(0, 201, 81, 0.3)";
    if (highlightedElements.includes(id)) return "rgba(240, 177, 0, 0.3)";
    return "transparent";
  };

  const getBorderColor = (id: number) => {
    if (selectedElement === id) return "#00c951";
    if (highlightedElements.includes(id)) return "#f0b100";
    return "transparent";
  };

  const getStyles = (el: typeof elements[0]) => {
    const base: React.CSSProperties = {
      left: el.x,
      top: el.y,
      width: el.w,
      height: el.h,
      border: `3px solid ${getBorderColor(el.id)}`,
      backgroundColor: getHighlightColor(el.id),
      transition: "all 150ms ease",
    };

    switch (el.type) {
      case "nav":
        return { ...base, borderRadius: 6 };
      case "cta":
        return { ...base, backgroundColor: highlightedElements.includes(el.id) || selectedElement === el.id ? getHighlightColor(el.id) : "#4f46e5", borderRadius: 8 };
      case "heading":
        return { ...base, borderRadius: 4 };
      case "card":
        return { ...base, backgroundColor: highlightedElements.includes(el.id) || selectedElement === el.id ? getHighlightColor(el.id) : "#f3f4f6", borderRadius: 12 };
      default:
        return base;
    }
  };

  return (
    <div className="w-full h-full relative bg-white">
      {/* Header */}
      <div className="absolute left-0 top-0 right-0 h-[76px] border-b border-gray-200 bg-white" />

      {/* Elements */}
      {elements.map((el) => (
        <div
          key={el.id}
          className="absolute flex items-center justify-center text-sm font-medium"
          style={{
            ...getStyles(el),
            color: el.type === "cta" && !highlightedElements.includes(el.id) && selectedElement !== el.id ? "white" : "#374151",
          }}
        >
          {el.label}
        </div>
      ))}
    </div>
  );
};
