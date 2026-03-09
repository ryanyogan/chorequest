import { useRef, useEffect } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface AchievementToastProps {
  name: string;
  description: string;
  emoji: string;
  tier: "bronze" | "silver" | "gold";
  onDismiss: () => void;
}

const tierColors = {
  bronze: "from-amber-800 to-amber-900 border-amber-600",
  silver: "from-gray-400 to-gray-600 border-gray-300",
  gold: "from-yellow-400 to-amber-500 border-yellow-300",
};

const tierGlow = {
  bronze: "shadow-amber-600/30",
  silver: "shadow-gray-300/30",
  gold: "shadow-yellow-400/50",
};

export function AchievementToast({ name, description, emoji, tier, onDismiss }: AchievementToastProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const badgeRef = useRef<HTMLDivElement>(null);
  const textRef = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    const tl = gsap.timeline();

    // Slide in from top
    tl.fromTo(
      containerRef.current,
      { y: -100, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.5, ease: "back.out(2)" }
    );

    // Badge pop
    tl.fromTo(
      badgeRef.current,
      { scale: 0, rotation: -180 },
      { scale: 1, rotation: 0, duration: 0.6, ease: "elastic.out(1, 0.5)" },
      "-=0.2"
    );

    // Text reveal
    tl.fromTo(
      textRef.current,
      { x: -20, opacity: 0 },
      { x: 0, opacity: 1, duration: 0.3 },
      "-=0.3"
    );

    // Auto dismiss
    tl.to(
      containerRef.current,
      { y: -100, opacity: 0, duration: 0.4, ease: "power2.in" },
      "+=3"
    );

    tl.call(onDismiss);
  }, []);

  return (
    <div
      ref={containerRef}
      className={`fixed top-4 left-1/2 -translate-x-1/2 z-50 flex items-center gap-4 px-6 py-4 rounded-2xl bg-gradient-to-r ${tierColors[tier]} border-2 shadow-xl ${tierGlow[tier]} backdrop-blur`}
    >
      <div
        ref={badgeRef}
        className="w-14 h-14 rounded-full bg-gray-900/50 flex items-center justify-center text-3xl border-2 border-white/20"
      >
        {emoji}
      </div>
      <div ref={textRef}>
        <div className="text-xs font-bold text-white/60 uppercase tracking-wider">
          Achievement Unlocked!
        </div>
        <div className="text-lg font-black text-white">{name}</div>
        <div className="text-sm text-white/80">{description}</div>
      </div>
    </div>
  );
}
