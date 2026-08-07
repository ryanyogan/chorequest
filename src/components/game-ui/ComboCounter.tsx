import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface ComboCounterProps {
  combo: number;
  streak: number;
}

export function ComboCounter({ combo, streak }: ComboCounterProps) {
  const comboRef = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    if (combo > 1 && comboRef.current) {
      gsap.fromTo(
        comboRef.current,
        { scale: 2, opacity: 0 },
        { scale: 1, opacity: 1, duration: 0.5, ease: "elastic.out(1, 0.5)" }
      );
    }
  }, [combo]);

  return (
    <div className="flex items-center gap-2 sm:gap-4 flex-shrink-0">
      {combo > 1 && (
        <div
          ref={comboRef}
          className={`combo-badge px-2 sm:px-3 py-1 rounded-full font-black text-xs sm:text-sm ${
            combo >= 3
              ? "bg-red-500 text-white animate-pulse"
              : combo >= 2
                ? "bg-orange-500 text-white"
                : "bg-yellow-500 text-gray-900"
          }`}
        >
          {combo}x COMBO!
        </div>
      )}
      {streak > 0 && (
        <div className="flex items-center gap-1 text-orange-400 bg-orange-500/10 px-2 sm:px-3 py-1 rounded-full border border-orange-500/30">
          <span className="text-xs sm:text-lg">&#128293;</span>
          <span className="font-bold text-xs sm:text-sm">{streak}</span>
        </div>
      )}
    </div>
  );
}
