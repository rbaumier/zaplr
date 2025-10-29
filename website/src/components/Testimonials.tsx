import { motion, AnimatePresence } from "framer-motion";
import { Star, ChevronLeft, ChevronRight } from "lucide-react";
import { AnimatedSection } from "./AnimatedSection";
import { useState, useEffect } from "react";

export function Testimonials() {
  const [currentIndex, setCurrentIndex] = useState(0);
  const [direction, setDirection] = useState(0);

  const testimonials = [
    {
      name: "Sarah Chen",
      role: "Senior Developer at Stripe",
      avatar: "https://api.dicebear.com/7.x/avataaars/svg?seed=Sarah&backgroundColor=ff7b00",
      content:
        "Zaplr completely changed how I work. Switching between my IDE and browser is now instant. I can't imagine going back to mouse navigation.",
      rating: 5,
      gradient: "from-orange-500 to-orange-600",
    },
    {
      name: "Marcus Rivera",
      role: "UX Designer at Figma",
      avatar: "https://api.dicebear.com/7.x/avataaars/svg?seed=Marcus&backgroundColor=06b6d4",
      content:
        "As someone who lives in design tools, Zaplr's fuzzy search is a game-changer. No more hunting for buttons - just type and go.",
      rating: 5,
      gradient: "from-cyan-500 to-blue-500",
    },
    {
      name: "Alex Thompson",
      role: "Product Manager at Notion",
      avatar: "https://api.dicebear.com/7.x/avataaars/svg?seed=Alex&backgroundColor=8b5cf6",
      content:
        "The spatial navigation is genius. It feels natural and intuitive from day one. Zaplr is now in my must-have productivity toolkit.",
      rating: 5,
      gradient: "from-purple-500 to-pink-500",
    },
    {
      name: "Jennifer Park",
      role: "Engineering Lead at Vercel",
      avatar: "https://api.dicebear.com/7.x/avataaars/svg?seed=Jennifer&backgroundColor=10b981",
      content:
        "After using Zaplr for a week, my productivity increased dramatically. It's like having keyboard superpowers for macOS.",
      rating: 5,
      gradient: "from-green-500 to-emerald-600",
    },
    {
      name: "David Kim",
      role: "Software Architect at GitHub",
      avatar: "https://api.dicebear.com/7.x/avataaars/svg?seed=David&backgroundColor=f59e0b",
      content:
        "The fuzzy search is incredibly smart. It always finds what I need, even with typos. Best productivity tool I've used in years.",
      rating: 5,
      gradient: "from-amber-500 to-orange-600",
    },
  ];

  // Auto-rotation
  useEffect(() => {
    const timer = setInterval(() => {
      setDirection(1);
      setCurrentIndex((prev) => (prev + 1) % testimonials.length);
    }, 5000);

    return () => clearInterval(timer);
  }, [testimonials.length]);

  const paginate = (newDirection: number) => {
    setDirection(newDirection);
    setCurrentIndex((prev) => {
      if (newDirection === 1) {
        return (prev + 1) % testimonials.length;
      } else {
        return prev === 0 ? testimonials.length - 1 : prev - 1;
      }
    });
  };

  const getCardPosition = (index: number) => {
    const diff = index - currentIndex;
    const normalizedDiff = diff > testimonials.length / 2
      ? diff - testimonials.length
      : diff < -testimonials.length / 2
        ? diff + testimonials.length
        : diff;

    return normalizedDiff;
  };

  return (
    <AnimatedSection className="relative px-6 py-32 bg-gradient-to-b from-[#0f0f0f] to-[#0a0a0a] overflow-hidden">
      {/* Background Glow */}
      <div className="absolute inset-0 opacity-30">
        <motion.div
          className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[600px] bg-orange-500/20 rounded-full blur-[120px]"
          animate={{
            scale: [1, 1.2, 1],
            opacity: [0.2, 0.3, 0.2],
          }}
          transition={{ duration: 5, repeat: Infinity }}
        />
      </div>

      <div className="relative z-10 mx-auto max-w-7xl">
        {/* Header */}
        <div className="mb-20 text-center">
          <motion.h2
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="mb-6 text-5xl font-bold text-white md:text-6xl"
            style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}
          >
            Loved by Power Users
          </motion.h2>
          <motion.p
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ delay: 0.1 }}
            className="mx-auto max-w-2xl text-xl text-gray-400"
          >
            Join thousands of professionals who've upgraded their workflow
          </motion.p>
        </div>

        {/* 3D Carousel Container */}
        <div className="relative h-[600px] flex items-center justify-center perspective-[2000px]">
          <AnimatePresence initial={false} custom={direction}>
            {testimonials.map((testimonial, index) => {
              const position = getCardPosition(index);
              const isActive = position === 0;
              const absPosition = Math.abs(position);

              // Don't render cards that are too far away
              if (absPosition > 2) return null;

              return (
                <motion.div
                  key={index}
                  custom={position}
                  initial={false}
                  animate={{
                    x: position * 350,
                    z: -absPosition * 200,
                    rotateY: position * 25,
                    scale: isActive ? 1 : 0.8 - absPosition * 0.1,
                    opacity: absPosition > 1 ? 0 : 1 - absPosition * 0.3,
                  }}
                  transition={{
                    type: "spring",
                    stiffness: 300,
                    damping: 30,
                  }}
                  className="absolute w-[500px]"
                  style={{
                    transformStyle: "preserve-3d",
                  }}
                >
                  <motion.div
                    whileHover={isActive ? {
                      scale: 1.05,
                      rotateX: 5,
                      rotateY: 5,
                    } : {}}
                    className={`relative p-10 rounded-3xl border-2 backdrop-blur-xl overflow-hidden ${
                      isActive
                        ? 'bg-gradient-to-br from-gray-900/90 to-gray-800/90 border-orange-500/50 shadow-2xl'
                        : 'bg-gray-900/50 border-gray-800'
                    }`}
                  >
                    {/* Active Card Glow */}
                    {isActive && (
                      <motion.div
                        className="absolute inset-0 bg-gradient-to-br from-orange-500/10 to-transparent"
                        animate={{
                          opacity: [0.1, 0.2, 0.1],
                        }}
                        transition={{
                          duration: 3,
                          repeat: Infinity,
                        }}
                      />
                    )}

                    {/* Grain texture */}
                    <div className="absolute inset-0 grain opacity-30" />

                    {/* Content */}
                    <div className="relative z-10">
                      {/* Avatar - Large and Centered */}
                      <div className="flex justify-center mb-6">
                        <motion.div
                          className={`relative w-24 h-24 rounded-full overflow-hidden border-4 ${
                            isActive ? 'border-orange-500' : 'border-gray-700'
                          }`}
                          whileHover={{ scale: 1.1, rotate: 5 }}
                        >
                          <img
                            src={testimonial.avatar}
                            alt={testimonial.name}
                            className="w-full h-full object-cover"
                          />
                          {isActive && (
                            <motion.div
                              className="absolute inset-0 bg-orange-500/20"
                              animate={{
                                opacity: [0, 0.3, 0],
                              }}
                              transition={{
                                duration: 2,
                                repeat: Infinity,
                              }}
                            />
                          )}
                        </motion.div>
                      </div>

                      {/* Stars */}
                      <div className="flex justify-center gap-1 mb-6">
                        {[...Array(testimonial.rating)].map((_, i) => (
                          <Star
                            key={i}
                            className={`w-5 h-5 ${
                              isActive ? 'text-orange-500 fill-orange-500' : 'text-gray-600 fill-gray-600'
                            }`}
                          />
                        ))}
                      </div>

                      {/* Quote */}
                      <blockquote className="mb-8 text-center text-lg text-gray-300 leading-relaxed">
                        "{testimonial.content}"
                      </blockquote>

                      {/* Name and Role */}
                      <div className="text-center">
                        <div className="mb-1 text-xl font-bold text-white" style={{ fontFamily: 'Satoshi, system-ui, sans-serif' }}>
                          {testimonial.name}
                        </div>
                        <div className="text-sm text-gray-500">
                          {testimonial.role}
                        </div>
                      </div>
                    </div>

                    {/* Active Card Border Glow */}
                    {isActive && (
                      <motion.div
                        className="absolute inset-0 rounded-3xl"
                        style={{
                          boxShadow: '0 0 60px rgba(255, 123, 0, 0.3)',
                        }}
                        animate={{
                          opacity: [0.5, 1, 0.5],
                        }}
                        transition={{
                          duration: 2,
                          repeat: Infinity,
                        }}
                      />
                    )}
                  </motion.div>
                </motion.div>
              );
            })}
          </AnimatePresence>

          {/* Navigation Buttons */}
          <div className="absolute bottom-0 left-1/2 -translate-x-1/2 flex gap-4 z-20">
            <motion.button
              onClick={() => paginate(-1)}
              whileHover={{ scale: 1.1 }}
              whileTap={{ scale: 0.95 }}
              className="flex items-center justify-center w-14 h-14 rounded-full bg-gray-800/80 border-2 border-gray-700 backdrop-blur-xl transition-all hover:border-orange-500 hover:bg-gray-800"
            >
              <ChevronLeft className="w-6 h-6 text-white" />
            </motion.button>

            <motion.button
              onClick={() => paginate(1)}
              whileHover={{ scale: 1.1 }}
              whileTap={{ scale: 0.95 }}
              className="flex items-center justify-center w-14 h-14 rounded-full bg-gray-800/80 border-2 border-gray-700 backdrop-blur-xl transition-all hover:border-orange-500 hover:bg-gray-800"
            >
              <ChevronRight className="w-6 h-6 text-white" />
            </motion.button>
          </div>

          {/* Dots Indicator */}
          <div className="absolute bottom-20 left-1/2 -translate-x-1/2 flex gap-2">
            {testimonials.map((_, index) => (
              <motion.button
                key={index}
                onClick={() => {
                  setDirection(index > currentIndex ? 1 : -1);
                  setCurrentIndex(index);
                }}
                className={`h-2 rounded-full transition-all ${
                  index === currentIndex
                    ? 'w-8 bg-orange-500'
                    : 'w-2 bg-gray-600 hover:bg-gray-500'
                }`}
                whileHover={{ scale: 1.2 }}
              />
            ))}
          </div>
        </div>

        {/* Trust Badge */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.6, duration: 0.6 }}
          className="mt-16 text-center"
        >
          <div className="inline-flex gap-2 items-center px-6 py-3 text-sm font-semibold text-gray-400 bg-gray-900/50 rounded-full border border-gray-800 backdrop-blur-xl">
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
