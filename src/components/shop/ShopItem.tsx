import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface ShopItemProps {
  name: string;
  description: string;
  category: string;
  rarity: "common" | "rare" | "epic" | "legendary";
  cost: number;
  imageKey: string;
  unlockLevel: number;
  characterLevel: number;
  characterGold: number;
  owned: boolean;
  onBuy: () => void;
  index?: number;
}

const rarityBg: Record<string, string> = {
  common: "from-gray-700 to-gray-800 border-gray-600",
  rare: "from-blue-900 to-blue-950 border-blue-500",
  epic: "from-purple-900 to-purple-950 border-purple-500",
  legendary: "from-amber-900 to-amber-950 border-amber-500",
};

const categoryEmoji: Record<string, string> = {
  hat: "\uD83E\uDDE2",
  border: "\uD83D\uDDBC\uFE0F",
  background: "\uD83C\uDF05",
  title: "\uD83C\uDFF7\uFE0F",
  particle: "\u2728",
  pet_food: "\uD83C\uDF56",
};

export function ShopItem({
  name,
  description,
  category,
  rarity,
  cost,
  unlockLevel,
  characterLevel,
  characterGold,
  owned,
  onBuy,
  index = 0,
}: ShopItemProps) {
  const ref = useRef<HTMLDivElement>(null);
  const isLocked = characterLevel < unlockLevel;
  const canAfford = characterGold >= cost;

  useGSAP(() => {
    if (ref.current) {
      gsap.fromTo(
        ref.current,
        { y: 20, opacity: 0 },
        { y: 0, opacity: 1, duration: 0.3, delay: index * 0.03, ease: "power2.out" }
      );
    }
  }, []);

  return (
    <div
      ref={ref}
      className={`rounded-2xl border bg-gradient-to-b ${rarityBg[rarity]} p-4 ${
        isLocked ? "opacity-40" : ""
      } hover:scale-[1.03] transition-transform`}
    >
      <div className="flex items-start justify-between mb-2">
        <span className="text-3xl">{categoryEmoji[category] || "\uD83C\uDF81"}</span>
        <span className={`text-[10px] font-bold uppercase px-2 py-0.5 rounded-full ${
          rarity === "legendary" ? "bg-amber-500/20 text-amber-400" :
          rarity === "epic" ? "bg-purple-500/20 text-purple-400" :
          rarity === "rare" ? "bg-blue-500/20 text-blue-400" :
          "bg-gray-600/20 text-gray-400"
        }`}>
          {rarity}
        </span>
      </div>

      <h4 className="font-bold text-white text-sm">{name}</h4>
      <p className="text-[11px] text-gray-400 mb-3">{description}</p>

      <div className="flex items-center justify-between">
        <div className="flex items-center gap-1">
          <span className="text-amber-400 text-sm">&#129689;</span>
          <span className="font-bold text-amber-400 text-sm">{cost}</span>
        </div>

        {owned ? (
          <span className="text-xs font-bold text-green-400">&#10004; Owned</span>
        ) : isLocked ? (
          <span className="text-xs font-bold text-gray-500">&#128274; Lv.{unlockLevel}</span>
        ) : (
          <button
            onClick={onBuy}
            disabled={!canAfford}
            className={`px-3 py-1 rounded-lg text-xs font-bold transition-all ${
              canAfford
                ? "bg-gradient-to-r from-amber-500 to-orange-500 text-white hover:from-amber-400 hover:to-orange-400 transform hover:scale-105 active:scale-95"
                : "bg-gray-700 text-gray-500 cursor-not-allowed"
            }`}
          >
            Buy
          </button>
        )}
      </div>
    </div>
  );
}
