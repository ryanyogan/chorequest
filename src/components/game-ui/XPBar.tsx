import { useRef, useEffect } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface XPBarProps {
  level: number;
  currentXp: number;
  xpNeeded: number;
  percentage: number;
  className?: string;
  showLevel?: boolean;
}

export function XPBar({ level, currentXp, xpNeeded, percentage, className = "", showLevel = true }: XPBarProps) {
  const barRef = useRef<HTMLDivElement>(null);
  const fillRef = useRef<HTMLDivElement>(null);
  const textRef = useRef<HTMLSpanElement>(null);

  useGSAP(() => {
    if (fillRef.current) {
      gsap.to(fillRef.current, {
        width: `${percentage}%`,
        duration: 0.8,
        ease: "power2.out",
      });
    }
  }, [percentage]);

  return (
    <div className={`flex items-center gap-3 ${className}`}>
      {showLevel && (
        <div className="level-badge flex-shrink-0">
          <span className="text-lg font-bold text-amber-300">{level}</span>
        </div>
      )}
      <div className="flex-1">
        <div ref={barRef} className="xp-bar-container relative h-6 rounded-full bg-gray-800/50 border border-purple-500/30 overflow-hidden">
          <div
            ref={fillRef}
            className="xp-bar-fill absolute inset-y-0 left-0 rounded-full"
            style={{ width: 0 }}
          />
          <div className="absolute inset-0 flex items-center justify-center">
            <span ref={textRef} className="text-xs font-bold text-white drop-shadow-lg">
              {currentXp} / {xpNeeded} XP
            </span>
          </div>
        </div>
      </div>
    </div>
  );
}
