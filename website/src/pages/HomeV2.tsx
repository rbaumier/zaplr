import { HeroSplit } from "@/components/v2/HeroSplit";
import { BentoFeatures } from "@/components/v2/BentoFeatures";
import { StatsBar } from "@/components/v2/StatsBar";
import { TimelineSteps } from "@/components/v2/TimelineSteps";
import { PricingCard } from "@/components/v2/PricingCard";
import { FAQAccordion } from "@/components/v2/FAQAccordion";
import { FinalCTABand } from "@/components/v2/FinalCTABand";
import Footer from "@/components/Footer";

export function HomeV2() {
  return (
    <div className="min-h-screen bg-slate-950">
      <HeroSplit />
      <BentoFeatures />
      <StatsBar />
      <TimelineSteps />
      <PricingCard />
      <FAQAccordion />
      <FinalCTABand />
      <Footer />
    </div>
  );
}
