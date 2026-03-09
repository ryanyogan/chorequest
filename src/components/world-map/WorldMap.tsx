import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface Zone {
  id: string;
  name: string;
  emoji: string;
  x: number;
  y: number;
  color: string;
  questCount: number;
  completedCount: number;
  unlocked: boolean;
}

interface WorldMapProps {
  zones: Zone[];
  onZoneClick: (zoneId: string) => void;
  currentZone?: string;
}

const defaultZones: Zone[] = [
  { id: "kitchen", name: "Kitchen Kingdom", emoji: "\uD83C\uDF73", x: 25, y: 30, color: "#F59E0B", questCount: 0, completedCount: 0, unlocked: true },
  { id: "bathroom", name: "Bathroom Bay", emoji: "\uD83D\uDEC1", x: 70, y: 20, color: "#3B82F6", questCount: 0, completedCount: 0, unlocked: true },
  { id: "bedroom", name: "Bedroom Peaks", emoji: "\uD83D\uDECF\uFE0F", x: 50, y: 55, color: "#8B5CF6", questCount: 0, completedCount: 0, unlocked: true },
  { id: "outdoor", name: "Outdoor Wilds", emoji: "\uD83C\uDF33", x: 15, y: 70, color: "#10B981", questCount: 0, completedCount: 0, unlocked: true },
  { id: "general", name: "Town Square", emoji: "\uD83C\uDFE0", x: 50, y: 85, color: "#EC4899", questCount: 0, completedCount: 0, unlocked: true },
];

export function WorldMap({ zones = defaultZones, onZoneClick, currentZone }: WorldMapProps) {
  const mapRef = useRef<HTMLDivElement>(null);
  const pathRefs = useRef<(SVGPathElement | null)[]>([]);

  useGSAP(() => {
    // Animate paths drawing
    pathRefs.current.forEach((path, i) => {
      if (path) {
        const length = path.getTotalLength();
        gsap.fromTo(
          path,
          { strokeDasharray: length, strokeDashoffset: length },
          { strokeDashoffset: 0, duration: 1.5, delay: i * 0.2, ease: "power2.out" }
        );
      }
    });

    // Animate zone nodes appearing
    gsap.fromTo(
      ".map-zone",
      { scale: 0, opacity: 0 },
      { scale: 1, opacity: 1, stagger: 0.1, duration: 0.5, ease: "back.out(2)", delay: 0.5 }
    );
  }, []);

  return (
    <div ref={mapRef} className="relative w-full aspect-square sm:aspect-[4/3] bg-gradient-to-b from-indigo-950 via-purple-950 to-gray-950 rounded-3xl border border-purple-500/20 overflow-hidden shadow-2xl">
      {/* Stars background */}
      <div className="absolute inset-0 opacity-30">
        {Array.from({ length: 30 }).map((_, i) => (
          <div
            key={i}
            className="absolute w-0.5 h-0.5 bg-white rounded-full animate-sparkle"
            style={{
              left: `${Math.random() * 100}%`,
              top: `${Math.random() * 100}%`,
              animationDelay: `${Math.random() * 3}s`,
            }}
          />
        ))}
      </div>

      {/* Connection paths */}
      <svg className="absolute inset-0 w-full h-full" viewBox="0 0 100 100" preserveAspectRatio="none">
        {zones.length > 1 &&
          zones.slice(0, -1).map((zone, i) => {
            const next = zones[i + 1];
            return (
              <path
                key={`path-${i}`}
                ref={(el) => { pathRefs.current[i] = el; }}
                d={`M ${zone.x} ${zone.y} Q ${(zone.x + next.x) / 2} ${Math.min(zone.y, next.y) - 10} ${next.x} ${next.y}`}
                fill="none"
                stroke="rgba(168, 85, 247, 0.3)"
                strokeWidth="0.5"
                strokeDasharray="2 2"
              />
            );
          })}
      </svg>

      {/* Zone nodes */}
      {zones.map((zone) => (
        <button
          key={zone.id}
          onClick={() => zone.unlocked && onZoneClick(zone.id)}
          className={`map-zone absolute transform -translate-x-1/2 -translate-y-1/2 flex flex-col items-center gap-1 group transition-transform hover:scale-110 ${
            !zone.unlocked ? "opacity-40 cursor-not-allowed" : "cursor-pointer"
          }`}
          style={{ left: `${zone.x}%`, top: `${zone.y}%` }}
          disabled={!zone.unlocked}
        >
          {/* Glow ring */}
          <div
            className={`w-12 h-12 sm:w-16 sm:h-16 rounded-full flex items-center justify-center border-2 shadow-lg ${
              currentZone === zone.id
                ? "border-amber-400 shadow-amber-400/30 animate-pulse"
                : "border-white/20 group-hover:border-white/50"
            }`}
            style={{ backgroundColor: `${zone.color}20`, borderColor: zone.color }}
          >
            <span className="text-lg sm:text-2xl">{zone.emoji}</span>
          </div>

          {/* Zone label */}
          <div className="bg-gray-900/80 backdrop-blur px-2 py-0.5 rounded-lg">
            <span className="text-[10px] font-bold text-white">{zone.name}</span>
          </div>

          {/* Quest count badge */}
          {zone.questCount > 0 && (
            <div className="absolute -top-1 -right-1 w-5 h-5 rounded-full bg-red-500 text-white text-[10px] font-bold flex items-center justify-center animate-bounce">
              {zone.questCount}
            </div>
          )}
        </button>
      ))}

      {/* Map title */}
      <div className="absolute top-4 left-4">
        <h2 className="text-lg font-black text-white/80 drop-shadow-lg">
          &#128506; ChoreQuest World
        </h2>
      </div>
    </div>
  );
}
