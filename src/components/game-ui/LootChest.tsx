import { useRef, useState } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface LootItem {
  name: string;
  emoji: string;
  rarity: string;
}

interface LootChestProps {
  items: LootItem[];
  onOpen?: () => void;
}

const rarityColors: Record<string, string> = {
  common: "text-gray-300",
  rare: "text-blue-400",
  epic: "text-purple-400",
  legendary: "text-amber-400",
};

const rarityGlow: Record<string, string> = {
  common: "shadow-gray-400/20",
  rare: "shadow-blue-400/30",
  epic: "shadow-purple-400/40",
  legendary: "shadow-amber-400/50",
};

export function LootChest({ items, onOpen }: LootChestProps) {
  const chestRef = useRef<HTMLDivElement>(null);
  const lidRef = useRef<HTMLDivElement>(null);
  const lootRef = useRef<HTMLDivElement>(null);
  const glowRef = useRef<HTMLDivElement>(null);
  const [opened, setOpened] = useState(false);

  const openChest = () => {
    if (opened) return;

    const tl = gsap.timeline();

    // Shake
    tl.to(chestRef.current, { x: -3, duration: 0.05, repeat: 15, yoyo: true });

    // Glow builds
    tl.to(glowRef.current, {
      opacity: 1,
      scale: 1.5,
      duration: 0.8,
      ease: "power2.in",
    }, 0);

    // Lid opens
    tl.to(lidRef.current, {
      rotateX: -120,
      duration: 0.6,
      ease: "back.out(2)",
    });

    // Burst of light
    tl.to(glowRef.current, {
      scale: 3,
      opacity: 0,
      duration: 0.5,
      ease: "power2.out",
    });

    // Items reveal
    tl.call(() => setOpened(true));
    tl.fromTo(
      ".loot-item",
      { y: 30, opacity: 0, scale: 0.5 },
      { y: 0, opacity: 1, scale: 1, stagger: 0.15, duration: 0.5, ease: "back.out(2)" }
    );

    onOpen?.();
  };

  return (
    <div className="flex flex-col items-center gap-6">
      <div ref={chestRef} className="relative cursor-pointer" onClick={openChest}>
        {/* Glow effect */}
        <div
          ref={glowRef}
          className="absolute inset-0 bg-amber-400/30 rounded-full blur-xl"
          style={{ opacity: 0 }}
        />

        {/* Chest body */}
        <div className="relative w-40 h-28 bg-gradient-to-b from-amber-700 to-amber-900 rounded-b-lg border-2 border-amber-600 shadow-lg">
          {/* Lock */}
          <div className="absolute top-0 left-1/2 -translate-x-1/2 -translate-y-1/2 w-8 h-8 bg-amber-500 rounded-full border-2 border-amber-400 flex items-center justify-center z-10">
            <div className="w-3 h-3 bg-amber-800 rounded-sm" />
          </div>

          {/* Lid */}
          <div
            ref={lidRef}
            className="absolute -top-8 left-0 right-0 h-10 bg-gradient-to-b from-amber-600 to-amber-700 rounded-t-lg border-2 border-b-0 border-amber-500"
            style={{ transformOrigin: "top center", perspective: "500px" }}
          />

          {/* Chest bands */}
          <div className="absolute top-1/3 left-0 right-0 h-1 bg-amber-500/50" />
          <div className="absolute top-2/3 left-0 right-0 h-1 bg-amber-500/50" />
        </div>

        {!opened && (
          <p className="text-center text-amber-400 font-bold mt-3 animate-pulse">
            Tap to Open!
          </p>
        )}
      </div>

      {/* Loot display */}
      {opened && (
        <div ref={lootRef} className="flex flex-wrap justify-center gap-4 mt-4">
          {items.map((item, i) => (
            <div
              key={i}
              className={`loot-item bg-gray-800/80 backdrop-blur rounded-xl p-4 border border-gray-700 shadow-lg ${rarityGlow[item.rarity]} text-center min-w-[100px]`}
            >
              <div className="text-3xl mb-1">{item.emoji}</div>
              <div className={`text-sm font-bold ${rarityColors[item.rarity]}`}>
                {item.name}
              </div>
              <div className="text-xs text-gray-500 uppercase mt-1">{item.rarity}</div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
