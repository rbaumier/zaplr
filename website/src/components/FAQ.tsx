import { motion, AnimatePresence } from "framer-motion";
import { ChevronDown } from "lucide-react";
import { useState } from "react";
import { AnimatedSection } from "./AnimatedSection";
import { TextReveal } from "./AnimatedText";

interface FAQItem {
  question: string;
  answer: string;
}

export function FAQ() {
  const [openIndex, setOpenIndex] = useState<number | null>(null);

  const faqs: FAQItem[] = [
    {
      question: "Which apps does Zaplr work with?",
      answer:
        "Zaplr works with all macOS applications that support the Accessibility API. This includes Safari, Chrome, Firefox, VS Code, Xcode, Figma, Slack, and virtually every native macOS app. The only exceptions are some sandboxed apps with restricted accessibility permissions.",
    },
    {
      question: "Is there a learning curve?",
      answer:
        "Not really! Most users become productive within 5 minutes. The interface is intuitive: press your hotkey (⌘+K by default), type what you want, and hit Enter. The fuzzy search is very forgiving, so you don't need to type perfectly. After a few uses, it becomes second nature.",
    },
    {
      question: "How much does Zaplr cost?",
      answer:
        "Zaplr is $29 for a lifetime license with all future updates included. We also offer a fully-featured 15-day free trial (no credit card required) so you can try before you buy. If you're not satisfied, we offer a 30-day money-back guarantee.",
    },
    {
      question: "What's your refund policy?",
      answer:
        "We offer a 30-day money-back guarantee, no questions asked. If Zaplr doesn't work for you for any reason, just email us within 30 days of purchase and we'll issue a full refund immediately.",
    },
    {
      question: "Does Zaplr slow down my Mac?",
      answer:
        "No! Zaplr's core engine is written in Rust for maximum performance. It uses less than 50MB of memory and has near-zero CPU usage when idle. The average response time is under 10ms. The only potential slowdown comes from macOS's own Accessibility API, not from Zaplr itself.",
    },
    {
      question: "Will you support Windows or Linux?",
      answer:
        "Windows and Linux support are on our roadmap! Currently, Zaplr is macOS-only (13.0+). We're a small team focused on delivering the best macOS experience first. If you'd like to be notified when Windows/Linux versions launch, email us at support@zaplr.com and we'll add you to the waitlist.",
    },
  ];

  const toggleFAQ = (index: number) => {
    setOpenIndex(openIndex === index ? null : index);
  };

  return (
    <AnimatedSection className="px-6 py-32 bg-gradient-to-b from-slate-950 to-slate-900">
      <div className="mx-auto max-w-4xl">
        {/* Header */}
        <div className="mb-16 text-center">
          <TextReveal>
            <h2 className="mb-4 text-4xl font-bold text-slate-50 md:text-5xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
              Frequently Asked Questions
            </h2>
          </TextReveal>
          <TextReveal delay={0.2}>
            <p className="mx-auto max-w-2xl text-xl text-slate-400">
              Everything you need to know about Zaplr
            </p>
          </TextReveal>
        </div>

        {/* FAQ Items */}
        <div className="space-y-4">
          {faqs.map((faq, index) => (
            <motion.div
              key={index}
              initial={{ opacity: 0, y: 20 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ delay: index * 0.1, duration: 0.4 }}
              className="overflow-hidden rounded-2xl border bg-slate-900/50 border-slate-800 backdrop-blur-sm grain group hover:border-slate-700 transition-all"
            >
              {/* Question Button */}
              <button
                onClick={() => toggleFAQ(index)}
                className="flex gap-4 justify-between items-center p-6 w-full text-left transition-colors hover:bg-slate-800/30"
                aria-expanded={openIndex === index}
              >
                <h3 className="text-lg font-semibold text-slate-50 md:text-xl" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                  {faq.question}
                </h3>
                <motion.div
                  animate={{ rotate: openIndex === index ? 180 : 0 }}
                  transition={{ type: "spring", stiffness: 250, damping: 20 }}
                  className="shrink-0"
                >
                  <ChevronDown className={`w-6 h-6 transition-colors ${openIndex === index ? 'text-indigo-400' : 'text-slate-400'}`} />
                </motion.div>
              </button>

              {/* Answer */}
              <AnimatePresence initial={false}>
                {openIndex === index && (
                  <motion.div
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: "auto", opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{
                      height: { type: "spring", stiffness: 300, damping: 30 },
                      opacity: { duration: 0.2 }
                    }}
                  >
                    <motion.div
                      initial={{ y: -10 }}
                      animate={{ y: 0 }}
                      exit={{ y: -10 }}
                      transition={{ type: "spring", stiffness: 300, damping: 25 }}
                      className="px-6 pb-6 text-slate-300 leading-relaxed"
                    >
                      {faq.answer}
                    </motion.div>
                  </motion.div>
                )}
              </AnimatePresence>
            </motion.div>
          ))}
        </div>

        {/* Contact CTA */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.8, duration: 0.6 }}
          className="mt-12 text-center"
        >
          <p className="text-slate-400">
            Still have questions?{" "}
            <a
              href="mailto:support@zaplr.com"
              className="font-semibold text-indigo-400 underline transition-colors hover:text-indigo-300"
            >
              Email us
            </a>{" "}
            - we're here to help!
          </p>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
