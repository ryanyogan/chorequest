import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface QuestCardProps {
  id: number;
  title: string;
  description?: string;
  emoji: string;
  points: number;
  rarity: "common" | "rare" | "epic" | "legendary";
  zone: string;
  status: string;
  assignedTo?: string;
  dueDate?: string;
  onClaim?: () => void;
  onSubmit?: () => void;
  index?: number;
}

const rarityConfig = {
  common: {
    border: "border-gray-500/40",
    bg: "bg-gray-800/60",
    glow: "",
    label: "Common",
    labelColor: "text-gray-400",
    pointsBg: "bg-gray-700",
  },
  rare: {
    border: "border-blue-500/40",
    bg: "bg-blue-900/20",
    glow: "shadow-blue-500/10",
    label: "Rare",
    labelColor: "text-blue-400",
    pointsBg: "bg-blue-700",
  },
  epic: {
    border: "border-purple-500/40",
    bg: "bg-purple-900/20",
    glow: "shadow-purple-500/10",
    label: "Epic",
    labelColor: "text-purple-400",
    pointsBg: "bg-purple-700",
  },
  legendary: {
    border: "border-amber-500/40",
    bg: "bg-amber-900/20",
    glow: "shadow-amber-500/20",
    label: "Legendary",
    labelColor: "text-amber-400",
    pointsBg: "bg-amber-600",
  },
};

const zoneEmojis: Record<string, string> = {
  kitchen: "\uD83C\uDF73",
  bathroom: "\uD83D\uDEC1",
  bedroom: "\uD83D\uDECF\uFE0F",
  outdoor: "\uD83C\uDF33",
  general: "\uD83C\uDFE0",
};

export function QuestCard({
  title,
  description,
  emoji,
  points,
  rarity,
  zone,
  status,
  assignedTo,
  dueDate,
  onClaim,
  onSubmit,
  index = 0,
}: QuestCardProps) {
  const ref = useRef<HTMLDivElement>(null);
  const config = rarityConfig[rarity];

  useGSAP(() => {
    if (ref.current) {
      gsap.fromTo(
        ref.current,
        { y: 20, opacity: 0 },
        { y: 0, opacity: 1, duration: 0.4, delay: index * 0.05, ease: "power2.out" }
      );
    }
  }, []);

  return (
    <div
      ref={ref}
      className={`quest-card rounded-2xl border-2 ${config.border} ${config.bg} p-4 shadow-lg ${config.glow} backdrop-blur-sm hover:scale-[1.02] transition-transform cursor-pointer`}
    >
      {/* Header */}
      <div className="flex items-start justify-between mb-2">
        <div className="flex items-center gap-2">
          <span className="text-2xl">{emoji}</span>
          <div>
            <h3 className="font-bold text-white text-sm">{title}</h3>
            <span className={`text-[10px] font-bold uppercase tracking-wider ${config.labelColor}`}>
              {config.label} Quest
            </span>
          </div>
        </div>
        <div className={`${config.pointsBg} px-2 py-1 rounded-lg flex items-center gap-1`}>
          <span className="text-amber-300 text-xs">&#11088;</span>
          <span className="text-white font-black text-sm">{points}</span>
        </div>
      </div>

      {/* Description */}
      {description && (
        <p className="text-gray-400 text-xs mb-3 line-clamp-2">{description}</p>
      )}

      {/* Footer */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2 text-xs text-gray-500">
          <span>{zoneEmojis[zone] || "\uD83C\uDFE0"} {zone}</span>
          {dueDate && <span>&#128197; {new Date(dueDate).toLocaleDateString()}</span>}
        </div>

        {status === "available" && onClaim && (
          <button
            onClick={(e) => { e.stopPropagation(); onClaim(); }}
            className="px-3 py-1 rounded-lg bg-gradient-to-r from-green-500 to-emerald-600 text-white text-xs font-bold hover:from-green-400 hover:to-emerald-500 transition-all transform hover:scale-105 active:scale-95"
          >
            Accept Quest!
          </button>
        )}

        {status === "assigned" && onSubmit && (
          <button
            onClick={(e) => { e.stopPropagation(); onSubmit(); }}
            className="px-3 py-1 rounded-lg bg-gradient-to-r from-blue-500 to-purple-600 text-white text-xs font-bold hover:from-blue-400 hover:to-purple-500 transition-all transform hover:scale-105 active:scale-95"
          >
            Complete!
          </button>
        )}

        {status === "submitted" && (
          <span className="px-3 py-1 rounded-lg bg-yellow-500/20 text-yellow-400 text-xs font-bold">
            Awaiting Review
          </span>
        )}

        {status === "approved" && (
          <span className="px-3 py-1 rounded-lg bg-green-500/20 text-green-400 text-xs font-bold">
            &#10004; Complete
          </span>
        )}
      </div>
    </div>
  );
}
