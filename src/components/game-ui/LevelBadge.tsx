import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";

interface LevelBadgeProps {
  level: number;
  size?: "sm" | "md" | "lg";
  animate?: boolean;
}

const sizeClasses = {
  sm: "w-10 h-10 text-sm",
  md: "w-14 h-14 text-lg",
  lg: "w-20 h-20 text-2xl",
};

export function LevelBadge({ level, size = "md", animate = false }: LevelBadgeProps) {
  const ref = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    if (animate && ref.current) {
      gsap.fromTo(
        ref.current,
        { scale: 0.5, rotation: -180 },
        { scale: 1, rotation: 0, duration: 0.8, ease: "elastic.out(1, 0.5)" }
      );
    }
  }, [animate, level]);

  return (
    <div
      ref={ref}
      className={`level-badge ${sizeClasses[size]} rounded-full flex items-center justify-center font-black`}
    >
      {level}
    </div>
  );
}
