import { motion } from "framer-motion";
import { Star } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { TextReveal } from "./AnimatedText";

export function Testimonials() {
  const testimonials = [
    {
      name: "Sarah Chen",
      role: "Senior Developer at Stripe",
      avatar: "SC",
      content:
        "Zaplr completely changed how I work. Switching between my IDE and browser is now instant. I can't imagine going back to mouse navigation.",
      rating: 5,
    },
    {
      name: "Marcus Rivera",
      role: "UX Designer at Figma",
      avatar: "MR",
      content:
        "As someone who lives in design tools, Zaplr's fuzzy search is a game-changer. No more hunting for buttons - just type and go.",
      rating: 5,
    },
    {
      name: "Alex Thompson",
      role: "Product Manager at Notion",
      avatar: "AT",
      content:
        "The spatial navigation is genius. It feels natural and intuitive from day one. Zaplr is now in my must-have productivity toolkit.",
      rating: 5,
    },
  ];

  return (
    <AnimatedSection className="px-6 py-32 bg-gradient-to-b from-[#0a0a0a] to-[#0f0f0f]">
      <div className="mx-auto max-w-6xl">
        {/* Header */}
        <div className="mb-16 text-center">
          <TextReveal>
            <h2 className="mb-4 text-4xl font-bold text-white md:text-5xl">
              Loved by Power Users
            </h2>
          </TextReveal>
          <TextReveal delay={0.2}>
            <p className="mx-auto max-w-2xl text-xl text-gray-400">
              Join thousands of professionals who've upgraded their workflow
            </p>
          </TextReveal>
        </div>

        {/* Testimonials Grid */}
        <div className="grid gap-8 md:grid-cols-3">
          {testimonials.map((testimonial, index) => (
            <motion.div
              key={index}
              initial={{ opacity: 0, y: 30 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ delay: index * 0.15, duration: 0.6 }}
              whileHover={{ y: -5 }}
              className="flex flex-col p-8 rounded-2xl border bg-gray-900/50 border-gray-800 backdrop-blur-sm"
            >
              {/* Stars */}
              <div className="flex gap-1 mb-4">
                {[...Array(testimonial.rating)].map((_, i) => (
                  <Star
                    key={i}
                    className="w-5 h-5 text-orange-500 fill-orange-500"
                  />
                ))}
              </div>

              {/* Quote */}
              <blockquote className="flex-1 mb-6 text-gray-300 leading-relaxed">
                "{testimonial.content}"
              </blockquote>

              {/* Author */}
              <div className="flex gap-4 items-center">
                {/* Avatar */}
                <div className="flex justify-center items-center w-12 h-12 text-sm font-bold text-white bg-gradient-to-br from-orange-500 to-orange-600 rounded-full">
                  {testimonial.avatar}
                </div>

                {/* Info */}
                <div>
                  <div className="font-semibold text-white">
                    {testimonial.name}
                  </div>
                  <div className="text-sm text-gray-500">
                    {testimonial.role}
                  </div>
                </div>
              </div>
            </motion.div>
          ))}
        </div>

        {/* Trust Badge */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.6, duration: 0.6 }}
          className="mt-16 text-center"
        >
          <div className="inline-flex gap-2 items-center px-6 py-3 text-sm font-semibold text-gray-400 bg-gray-900/50 rounded-full border border-gray-800">
            <Star className="w-4 h-4 text-orange-500 fill-orange-500" />
            <span>
              4.8/5 average rating from 1,000+ users
            </span>
          </div>
        </motion.div>
      </div>
    </AnimatedSection>
  );
}
