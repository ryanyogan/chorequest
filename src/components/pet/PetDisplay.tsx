import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface PetDisplayProps {
  name: string;
  species: string;
  stage: "egg" | "baby" | "teen" | "adult";
  happiness: number;
  hunger: number;
  xp: number;
  onFeed: (quality: "basic" | "gourmet" | "golden") => void;
}

const speciesEmoji: Record<string, Record<string, string>> = {
  dragon: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC09", teen: "\uD83D\uDC32", adult: "\uD83D\uDC09" },
  phoenix: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC24", teen: "\uD83D\uDC26", adult: "\uD83E\uDDA5" },
  unicorn: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC34", teen: "\uD83E\uDD84", adult: "\uD83E\uDD84" },
  wolf: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC36", teen: "\uD83D\uDC3A", adult: "\uD83D\uDC3A" },
  owl: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC23", teen: "\uD83E\uDD89", adult: "\uD83E\uDD89" },
  cat: { egg: "\uD83E\uDD5A", baby: "\uD83D\uDC31", teen: "\uD83D\uDC08", adult: "\uD83D\uDC08\u200D\u2B1B" },
};

const moodEmoji = (happiness: number): string => {
  if (happiness > 80) return "\uD83D\uDE0A";
  if (happiness > 50) return "\uD83D\uDE10";
  if (happiness > 20) return "\uD83D\uDE1F";
  return "\uD83D\uDE22";
};

export function PetDisplay({ name, species, stage, happiness, hunger, xp, onFeed }: PetDisplayProps) {
  const petRef = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    if (petRef.current && stage !== "egg") {
      // Idle bounce animation
      gsap.to(petRef.current, {
        y: -8,
        duration: 1.5,
        ease: "sine.inOut",
        yoyo: true,
        repeat: -1,
      });
    } else if (petRef.current && stage === "egg") {
      // Wobble for egg
      gsap.to(petRef.current, {
        rotation: 5,
        duration: 0.5,
        ease: "sine.inOut",
        yoyo: true,
        repeat: -1,
      });
    }
  }, [stage]);

  const emoji = speciesEmoji[species]?.[stage] || "\uD83E\uDD5A";

  return (
    <div className="flex flex-col items-center gap-4 p-6">
      {/* Pet display */}
      <div className="relative">
        <div
          ref={petRef}
          className="text-7xl"
          style={{ filter: `saturate(${Math.max(50, happiness)}%)` }}
        >
          {emoji}
        </div>
        {/* Mood indicator */}
        <div className="absolute -top-2 -right-2 text-2xl">{moodEmoji(happiness)}</div>
      </div>

      {/* Name & Stage */}
      <div className="text-center">
        <h3 className="text-xl font-black text-white">{name}</h3>
        <span className="text-sm text-purple-400 capitalize">{stage} {species}</span>
      </div>

      {/* Stats bars */}
      <div className="w-full max-w-xs space-y-2">
        {/* Hunger */}
        <div>
          <div className="flex justify-between text-xs mb-1">
            <span className="text-gray-400">&#127834; Hunger</span>
            <span className="text-gray-400">{hunger}/100</span>
          </div>
          <div className="h-3 bg-gray-800 rounded-full overflow-hidden">
            <div
              className="h-full bg-gradient-to-r from-orange-500 to-red-500 rounded-full transition-all duration-500"
              style={{ width: `${hunger}%` }}
            />
          </div>
        </div>

        {/* Happiness */}
        <div>
          <div className="flex justify-between text-xs mb-1">
            <span className="text-gray-400">&#128150; Happiness</span>
            <span className="text-gray-400">{happiness}/100</span>
          </div>
          <div className="h-3 bg-gray-800 rounded-full overflow-hidden">
            <div
              className="h-full bg-gradient-to-r from-pink-500 to-purple-500 rounded-full transition-all duration-500"
              style={{ width: `${happiness}%` }}
            />
          </div>
        </div>

        {/* XP */}
        <div>
          <div className="flex justify-between text-xs mb-1">
            <span className="text-gray-400">&#11088; Pet XP</span>
            <span className="text-gray-400">{xp}</span>
          </div>
          <div className="h-3 bg-gray-800 rounded-full overflow-hidden">
            <div
              className="h-full bg-gradient-to-r from-cyan-500 to-blue-500 rounded-full transition-all duration-500"
              style={{ width: `${Math.min(100, (xp / 500) * 100)}%` }}
            />
          </div>
        </div>
      </div>

      {/* Feed buttons */}
      <div className="flex gap-3">
        <button
          onClick={() => onFeed("basic")}
          className="px-4 py-3 rounded-xl bg-gray-700 hover:bg-gray-600 active:bg-gray-500 text-white text-sm font-bold transition-colors flex flex-col items-center min-w-[60px]"
        >
          <span className="text-lg">&#127856;</span>
          <span className="text-[10px] text-amber-400">5g</span>
        </button>
        <button
          onClick={() => onFeed("gourmet")}
          className="px-4 py-3 rounded-xl bg-blue-700 hover:bg-blue-600 active:bg-blue-500 text-white text-sm font-bold transition-colors flex flex-col items-center min-w-[60px]"
        >
          <span className="text-lg">&#127869;</span>
          <span className="text-[10px] text-amber-400">20g</span>
        </button>
        <button
          onClick={() => onFeed("golden")}
          className="px-4 py-3 rounded-xl bg-amber-700 hover:bg-amber-600 active:bg-amber-500 text-white text-sm font-bold transition-colors flex flex-col items-center min-w-[60px]"
        >
          <span className="text-lg">&#127822;</span>
          <span className="text-[10px] text-amber-400">50g</span>
        </button>
      </div>
    </div>
  );
}
