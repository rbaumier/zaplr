import { motion, AnimatePresence } from "framer-motion";
import { ChevronDown } from "lucide-react";
import { useState } from "react";

interface FAQItem {
  question: string;
  answer: string;
}

export function FAQAccordion() {
  const [openIndex, setOpenIndex] = useState<number | null>(null);

  const faqs: FAQItem[] = [
    {
      question: "Which apps does Zaplr work with?",
      answer:
        "Zaplr works with all macOS applications that support the Accessibility API. This includes Safari, Chrome, Firefox, VS Code, Xcode, Figma, Slack, and virtually every native macOS app.",
    },
    {
      question: "Is there a learning curve?",
      answer:
        "Not really! Most users become productive within 5 minutes. The interface is intuitive: press your hotkey (⌘+K by default), type what you want, and hit Enter. The fuzzy search is very forgiving, so you don't need to type perfectly.",
    },
    {
      question: "How much does Zaplr cost?",
      answer:
        "Zaplr is $29 for a lifetime license with all future updates included. We also offer a fully-featured 15-day free trial (no credit card required). If you're not satisfied, we offer a 30-day money-back guarantee.",
    },
    {
      question: "What's your refund policy?",
      answer:
        "We offer a 30-day money-back guarantee, no questions asked. If Zaplr doesn't work for you for any reason, just email us within 30 days of purchase and we'll issue a full refund immediately.",
    },
    {
      question: "Does Zaplr slow down my Mac?",
      answer:
        "No! Zaplr's core engine is written in Rust for maximum performance. It uses less than 50MB of memory and has near-zero CPU usage when idle. The average response time is under 10ms.",
    },
    {
      question: "Will you support Windows or Linux?",
      answer:
        "Windows and Linux support are on our roadmap! Currently, Zaplr is macOS-only (13.0+). We're a small team focused on delivering the best macOS experience first. Email us at support@zaplr.com to join the waitlist.",
    },
  ];

  const toggleFAQ = (index: number) => {
    setOpenIndex(openIndex === index ? null : index);
  };

  return (
    <div className="bg-slate-900 py-24 sm:py-32">
      <div className="mx-auto max-w-4xl px-6 lg:px-8">
        {/* Header */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="mb-16 text-center"
        >
          <h2 className="mb-4 text-4xl font-bold text-slate-50 md:text-5xl">
            Frequently Asked Questions
          </h2>
          <p className="mx-auto max-w-2xl text-xl text-slate-400">
            Everything you need to know about Zaplr
          </p>
        </motion.div>

        {/* FAQ Items */}
        <div className="space-y-4">
          {faqs.map((faq, index) => (
            <motion.div
              key={index}
              initial={{ opacity: 0, y: 20 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ delay: index * 0.1, duration: 0.4 }}
              className="overflow-hidden rounded-2xl border bg-slate-900/50 border-slate-800 backdrop-blur-sm hover:border-slate-700 transition-all"
            >
              {/* Question Button */}
              <button
                onClick={() => toggleFAQ(index)}
                className="flex gap-4 justify-between items-center p-6 w-full text-left transition-colors hover:bg-slate-800/30"
                aria-expanded={openIndex === index}
              >
                <h3 className="text-lg font-semibold text-slate-50 md:text-xl">
                  {faq.question}
                </h3>
                <motion.div
                  animate={{ rotate: openIndex === index ? 180 : 0 }}
                  transition={{ type: "spring", stiffness: 250, damping: 20 }}
                  className="shrink-0"
                >
                  <ChevronDown
                    className={`w-6 h-6 transition-colors ${
                      openIndex === index ? "text-indigo-400" : "text-slate-400"
                    }`}
                  />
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
                      opacity: { duration: 0.2 },
                    }}
                  >
                    <div className="px-6 pb-6 text-slate-300 leading-relaxed">
                      {faq.answer}
                    </div>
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
          transition={{ delay: 0.8 }}
          className="mt-12 text-center"
        >
          <p className="text-slate-400">
            Still have questions?{" "}
            <a
              href="mailto:support@zaplr.com"
              className="font-semibold text-indigo-400 underline transition-colors hover:text-indigo-300"
            >
              Email us
            </a>
            {" "}
            - we're here to help!
          </p>
        </motion.div>
      </div>
    </div>
  );
}
