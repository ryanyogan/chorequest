import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface HealthBarProps {
  currentHp: number;
  maxHp: number;
  bossName: string;
  bossEmoji: string;
}

export function HealthBar({ currentHp, maxHp, bossName, bossEmoji }: HealthBarProps) {
  const fillRef = useRef<HTMLDivElement>(null);
  const percentage = Math.max(0, (currentHp / maxHp) * 100);

  useGSAP(() => {
    if (fillRef.current) {
      gsap.to(fillRef.current, {
        width: `${percentage}%`,
        duration: 0.5,
        ease: "power2.out",
      });
    }
  }, [percentage]);

  const barColor = percentage > 60 ? "bg-green-500" : percentage > 30 ? "bg-yellow-500" : "bg-red-500";

  return (
    <div className="boss-health-bar w-full">
      <div className="flex items-center justify-between mb-1">
        <span className="text-sm font-bold text-red-400 flex items-center gap-1">
          <span className="text-xl">{bossEmoji}</span> {bossName}
        </span>
        <span className="text-xs text-gray-400">
          {currentHp} / {maxHp} HP
        </span>
      </div>
      <div className="relative h-8 rounded-full bg-gray-900 border-2 border-red-500/50 overflow-hidden shadow-lg shadow-red-500/20">
        <div
          ref={fillRef}
          className={`absolute inset-y-0 left-0 rounded-full ${barColor} transition-colors duration-300`}
          style={{ width: `${percentage}%` }}
        />
        <div className="absolute inset-0 flex items-center justify-center">
          <span className="text-xs font-black text-white drop-shadow-lg">
            {Math.ceil(percentage)}%
          </span>
        </div>
        {/* Damage flash overlay */}
        <div className="absolute inset-0 bg-white/0 boss-damage-flash rounded-full" />
      </div>
    </div>
  );
}
