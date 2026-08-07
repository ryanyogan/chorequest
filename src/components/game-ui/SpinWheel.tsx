import { useRef, useState, useCallback } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { SPIN_WHEEL_LOOT } from "~/server/lib/loot-tables";

interface SpinWheelProps {
  onSpin: () => Promise<{ type: string; value: number; label: string; emoji: string }>;
  disabled?: boolean;
}

export function SpinWheel({ onSpin, disabled }: SpinWheelProps) {
  const wheelRef = useRef<HTMLDivElement>(null);
  const pointerRef = useRef<HTMLDivElement>(null);
  const resultRef = useRef<HTMLDivElement>(null);
  const confettiRef = useRef<HTMLDivElement>(null);
  const [spinning, setSpinning] = useState(false);
  const [result, setResult] = useState<{ type: string; value: number; label: string; emoji: string } | null>(null);

  const segments = SPIN_WHEEL_LOOT;
  const segmentAngle = 360 / segments.length;

  const handleSpin = useCallback(async () => {
    if (spinning || disabled) return;
    setSpinning(true);
    setResult(null);

    try {
      const spinResult = await onSpin();
      const resultIndex = segments.findIndex((s) => s.type === spinResult.type);
      const targetAngle = 360 * 5 + (360 - resultIndex * segmentAngle - segmentAngle / 2);

      const tl = gsap.timeline();

      // Spin the wheel
      tl.to(wheelRef.current, {
        rotation: targetAngle,
        duration: 4,
        ease: "power4.out",
      });

      // Wobble the pointer
      tl.to(
        pointerRef.current,
        { rotation: -15, duration: 0.1, yoyo: true, repeat: 20, ease: "none" },
        0
      );

      // Show result
      tl.call(() => setResult(spinResult), [], "+=0.2");
      tl.fromTo(
        resultRef.current,
        { scale: 0, opacity: 0, y: 20 },
        { scale: 1, opacity: 1, y: 0, duration: 0.6, ease: "back.out(2)" }
      );

      // Confetti burst
      tl.call(() => {
        if (confettiRef.current) {
          const particles = confettiRef.current.children;
          gsap.fromTo(
            particles,
            { opacity: 1, scale: 1, x: 0, y: 0 },
            {
              opacity: 0,
              scale: 0,
              x: () => (Math.random() - 0.5) * 300,
              y: () => Math.random() * -200 - 50,
              rotation: () => Math.random() * 720,
              duration: 1.5,
              stagger: 0.02,
              ease: "power2.out",
            }
          );
        }
      }, [], "-=0.5");

      tl.call(() => setSpinning(false));
    } catch (error) {
      setSpinning(false);
    }
  }, [spinning, disabled, onSpin, segments, segmentAngle]);

  return (
    <div className="spin-wheel-container flex flex-col items-center gap-6">
      <div className="relative">
        {/* Pointer */}
        <div
          ref={pointerRef}
          className="absolute -top-4 left-1/2 -translate-x-1/2 z-10 text-3xl"
          style={{ filter: "drop-shadow(0 2px 4px rgba(0,0,0,0.5))" }}
        >
          &#9660;
        </div>

        {/* Wheel */}
        <div
          ref={wheelRef}
          className="w-56 h-56 sm:w-72 sm:h-72 rounded-full border-4 border-amber-400 shadow-xl shadow-amber-400/30 relative overflow-hidden"
          style={{
            background: `conic-gradient(${segments
              .map((s, i) => `${s.color} ${i * segmentAngle}deg ${(i + 1) * segmentAngle}deg`)
              .join(", ")})`,
          }}
        >
          {segments.map((segment, i) => {
            const angle = i * segmentAngle + segmentAngle / 2;
            const rad = (angle * Math.PI) / 180;
            const x = 50 + 30 * Math.cos(rad);
            const y = 50 + 30 * Math.sin(rad);
            return (
              <div
                key={segment.type}
                className="absolute text-2xl"
                style={{
                  left: `${x}%`,
                  top: `${y}%`,
                  transform: `translate(-50%, -50%) rotate(${angle}deg)`,
                }}
              >
                {segment.emoji}
              </div>
            );
          })}
          {/* Center circle */}
          <div className="absolute inset-1/4 rounded-full bg-gray-900 border-2 border-amber-400 flex items-center justify-center">
            <span className="text-amber-400 font-black text-sm">SPIN</span>
          </div>
        </div>
      </div>

      {/* Spin Button */}
      <button
        onClick={handleSpin}
        disabled={spinning || disabled}
        className="btn-glow px-8 py-3 rounded-full bg-gradient-to-r from-amber-500 to-orange-500 text-white font-black text-lg shadow-lg disabled:opacity-50 disabled:cursor-not-allowed transform hover:scale-105 active:scale-95 transition-transform"
      >
        {spinning ? "Spinning..." : disabled ? "Already Spun Today!" : "SPIN!"}
      </button>

      {/* Result Display */}
      <div ref={resultRef} className="text-center" style={{ opacity: 0 }}>
        {result && (
          <div className="bg-gray-800/80 backdrop-blur rounded-2xl p-6 border border-amber-400/50 shadow-xl">
            <div className="text-4xl mb-2">{result.emoji}</div>
            <div className="text-xl font-black text-amber-400">{result.label}</div>
            {result.value > 1 && (
              <div className="text-3xl font-black text-white mt-1">+{result.value}</div>
            )}
          </div>
        )}
      </div>

      {/* Confetti particles */}
      <div ref={confettiRef} className="absolute pointer-events-none">
        {Array.from({ length: 20 }).map((_, i) => (
          <div
            key={i}
            className="absolute w-2 h-2 rounded-full"
            style={{
              backgroundColor: ["#FFD700", "#FF6B6B", "#4ECDC4", "#45B7D1", "#96CEB4", "#FFEAA7"][i % 6],
              left: "50%",
              top: "50%",
            }}
          />
        ))}
      </div>
    </div>
  );
}
