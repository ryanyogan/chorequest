import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface DamageNumberProps {
  damage: number;
  onComplete?: () => void;
}

export function DamageNumber({ damage, onComplete }: DamageNumberProps) {
  const ref = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    if (ref.current) {
      const tl = gsap.timeline();
      tl.fromTo(
        ref.current,
        { y: 0, opacity: 1, scale: 0.5 },
        { y: -80, opacity: 0, scale: 1.5, duration: 1.5, ease: "power2.out" }
      );
      tl.call(() => onComplete?.());
    }
  }, []);

  return (
    <div
      ref={ref}
      className="absolute pointer-events-none font-black text-2xl text-red-400"
      style={{ textShadow: "0 0 10px rgba(239,68,68,0.5)" }}
    >
      -{damage}
    </div>
  );
}
