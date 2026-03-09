import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface CharacterSpriteProps {
  className: "warrior" | "wizard" | "ranger" | "healer";
  level: number;
  size?: "sm" | "md" | "lg";
  animate?: boolean;
  equippedHat?: string;
  particleEffect?: string;
}

const classConfig = {
  warrior: {
    emoji: "\u2694\uFE0F",
    color: "from-red-500 to-orange-600",
    bgColor: "bg-red-500/10",
    borderColor: "border-red-500/30",
    title: "Warrior",
  },
  wizard: {
    emoji: "\uD83E\uDDD9",
    color: "from-purple-500 to-indigo-600",
    bgColor: "bg-purple-500/10",
    borderColor: "border-purple-500/30",
    title: "Wizard",
  },
  ranger: {
    emoji: "\uD83C\uDFF9",
    color: "from-green-500 to-emerald-600",
    bgColor: "bg-green-500/10",
    borderColor: "border-green-500/30",
    title: "Ranger",
  },
  healer: {
    emoji: "\u2728",
    color: "from-cyan-400 to-blue-500",
    bgColor: "bg-cyan-500/10",
    borderColor: "border-cyan-500/30",
    title: "Healer",
  },
};

const sizeConfig = {
  sm: "w-16 h-16 text-2xl",
  md: "w-24 h-24 text-4xl",
  lg: "w-36 h-36 text-6xl",
};

export function CharacterSprite({
  className,
  level,
  size = "md",
  animate = true,
  equippedHat,
  particleEffect,
}: CharacterSpriteProps) {
  const ref = useRef<HTMLDivElement>(null);
  const config = classConfig[className];

  useGSAP(() => {
    if (animate && ref.current) {
      // Idle floating animation
      gsap.to(ref.current, {
        y: -5,
        duration: 2,
        ease: "sine.inOut",
        yoyo: true,
        repeat: -1,
      });
    }
  }, [animate]);

  return (
    <div className="relative inline-flex flex-col items-center">
      {/* Hat */}
      {equippedHat && (
        <div className="absolute -top-4 text-xl z-10">{equippedHat}</div>
      )}

      {/* Character circle */}
      <div
        ref={ref}
        className={`${sizeConfig[size]} rounded-full ${config.bgColor} border-2 ${config.borderColor} flex items-center justify-center shadow-lg relative overflow-hidden`}
      >
        {/* Gradient background */}
        <div
          className={`absolute inset-0 bg-gradient-to-br ${config.color} opacity-20 rounded-full`}
        />
        <span className="relative z-10">{config.emoji}</span>
      </div>

      {/* Particle effect */}
      {particleEffect === "sparkle" && (
        <div className="absolute inset-0 pointer-events-none">
          {[...Array(3)].map((_, i) => (
            <div
              key={i}
              className="absolute w-1 h-1 bg-amber-400 rounded-full animate-sparkle"
              style={{
                left: `${20 + i * 25}%`,
                top: `${10 + i * 20}%`,
                animationDelay: `${i * 0.5}s`,
              }}
            />
          ))}
        </div>
      )}

      {/* Class title */}
      <span
        className={`mt-1 text-xs font-bold bg-gradient-to-r ${config.color} bg-clip-text text-transparent`}
      >
        {config.title}
      </span>
    </div>
  );
}
