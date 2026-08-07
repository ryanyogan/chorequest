import { XPBar } from "../game-ui/XPBar";
import { ComboCounter } from "../game-ui/ComboCounter";
import { LevelBadge } from "../game-ui/LevelBadge";

interface HUDProps {
  characterName: string;
  className: string;
  level: number;
  currentXp: number;
  xpNeeded: number;
  percentage: number;
  gold: number;
  streak: number;
  combo: number;
}

export function HUD({
  characterName,
  className,
  level,
  currentXp,
  xpNeeded,
  percentage,
  gold,
  streak,
  combo,
}: HUDProps) {
  return (
    <div className="hud-container fixed top-0 left-0 right-0 z-40 pointer-events-none">
      <div className="mx-auto max-w-4xl px-2 sm:px-4 pt-2 pointer-events-auto">
        <div className="bg-gray-900/90 backdrop-blur-md rounded-2xl border border-purple-500/20 px-2 sm:px-4 py-2 flex items-center gap-2 sm:gap-4 shadow-xl">
          {/* Character info */}
          <div className="flex items-center gap-2 flex-shrink-0">
            <LevelBadge level={level} size="sm" />
            <div className="hidden sm:block">
              <div className="text-sm font-bold text-white">{characterName}</div>
              <div className="text-xs text-purple-400 capitalize">{className}</div>
            </div>
          </div>

          {/* XP Bar */}
          <div className="flex-1 min-w-0">
            <XPBar
              level={level}
              currentXp={currentXp}
              xpNeeded={xpNeeded}
              percentage={percentage}
              showLevel={false}
            />
          </div>

          {/* Gold */}
          <div className="flex items-center gap-1 flex-shrink-0 bg-amber-500/10 px-2 sm:px-3 py-1 rounded-full border border-amber-500/30">
            <span className="text-amber-400 text-xs sm:text-base">&#129689;</span>
            <span className="font-bold text-amber-400 text-xs sm:text-sm">{gold}</span>
          </div>

          {/* Streak */}
          <ComboCounter combo={combo} streak={streak} />
        </div>
      </div>
    </div>
  );
}
