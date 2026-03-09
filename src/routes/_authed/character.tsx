import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useState, useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { createCharacter } from "~/server/functions/characters";
import { CharacterSprite } from "~/components/game-ui/CharacterSprite";

export const Route = createFileRoute("/_authed/character")({
  component: CharacterCreator,
});

const classes = [
  {
    id: "warrior" as const,
    name: "Warrior",
    emoji: "\u2694\uFE0F",
    description: "Strong and brave! Bonus XP for outdoor and tough chores.",
    color: "from-red-500 to-orange-600",
    bgGlow: "shadow-red-500/20",
  },
  {
    id: "wizard" as const,
    name: "Wizard",
    emoji: "\uD83E\uDDD9",
    description: "Smart and studious! Bonus XP for bedroom and organization chores.",
    color: "from-purple-500 to-indigo-600",
    bgGlow: "shadow-purple-500/20",
  },
  {
    id: "ranger" as const,
    name: "Ranger",
    emoji: "\uD83C\uDFF9",
    description: "Quick and resourceful! Bonus XP for outdoor and kitchen chores.",
    color: "from-green-500 to-emerald-600",
    bgGlow: "shadow-green-500/20",
  },
  {
    id: "healer" as const,
    name: "Healer",
    emoji: "\u2728",
    description: "Caring and thorough! Bonus XP for bathroom and kitchen chores.",
    color: "from-cyan-400 to-blue-500",
    bgGlow: "shadow-cyan-500/20",
  },
];

function CharacterCreator() {
  const { user } = Route.useRouteContext();
  const navigate = useNavigate();
  const [selectedClass, setSelectedClass] = useState<typeof classes[number] | null>(null);
  const [characterName, setCharacterName] = useState("");
  const [step, setStep] = useState<"class" | "name" | "creating">("class");
  const containerRef = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    gsap.fromTo(
      ".class-card",
      { y: 30, opacity: 0, scale: 0.9 },
      { y: 0, opacity: 1, scale: 1, stagger: 0.1, duration: 0.5, ease: "back.out(2)" }
    );
  }, [step]);

  const handleCreate = async () => {
    if (!selectedClass || !characterName.trim()) return;
    setStep("creating");

    try {
      await createCharacter({
        data: {
          userId: user.id,
          name: characterName.trim(),
          className: selectedClass.id,
        },
      });

      // Success animation then navigate
      const tl = gsap.timeline();
      tl.to(containerRef.current, { scale: 0.9, opacity: 0, duration: 0.3 });
      tl.call(() => navigate({ to: "/dashboard" }));
    } catch (err) {
      setStep("name");
    }
  };

  return (
    <div ref={containerRef} className="max-w-2xl mx-auto py-8">
      <div className="text-center mb-8">
        <h1 className="text-3xl font-black bg-gradient-to-r from-amber-400 to-orange-500 bg-clip-text text-transparent">
          {step === "class" ? "Choose Your Class!" : "Name Your Hero!"}
        </h1>
        <p className="text-purple-300/60 mt-2">
          {step === "class"
            ? "Each class has unique bonuses. Choose wisely!"
            : "What shall the legends call you?"}
        </p>
      </div>

      {step === "class" && (
        <div className="grid grid-cols-2 gap-4">
          {classes.map((cls) => (
            <button
              key={cls.id}
              onClick={() => {
                setSelectedClass(cls);
                setStep("name");
              }}
              className={`class-card p-6 rounded-2xl border-2 bg-gray-900/80 backdrop-blur text-left transition-all hover:scale-105 active:scale-95 ${
                selectedClass?.id === cls.id
                  ? `border-amber-400 shadow-xl ${cls.bgGlow}`
                  : "border-gray-700 hover:border-gray-600"
              }`}
            >
              <CharacterSprite className={cls.id} level={1} size="md" animate={false} />
              <h3 className={`text-lg font-black mt-3 bg-gradient-to-r ${cls.color} bg-clip-text text-transparent`}>
                {cls.name}
              </h3>
              <p className="text-xs text-gray-400 mt-1">{cls.description}</p>
            </button>
          ))}
        </div>
      )}

      {step === "name" && selectedClass && (
        <div className="text-center space-y-6">
          <CharacterSprite className={selectedClass.id} level={1} size="lg" animate />

          <input
            type="text"
            placeholder="Enter your hero name..."
            value={characterName}
            onChange={(e) => setCharacterName(e.target.value)}
            maxLength={20}
            className="w-full max-w-xs mx-auto px-6 py-4 rounded-2xl bg-gray-800 border-2 border-purple-500/30 text-white text-center text-xl font-bold placeholder-gray-500 focus:border-purple-400 focus:outline-none"
            autoFocus
          />

          <div className="flex gap-3 justify-center">
            <button
              onClick={() => setStep("class")}
              className="px-6 py-3 rounded-xl bg-gray-800 text-gray-400 font-bold hover:bg-gray-700"
            >
              &#8592; Back
            </button>
            <button
              onClick={handleCreate}
              disabled={!characterName.trim()}
              className="px-8 py-3 rounded-xl bg-gradient-to-r from-amber-500 to-orange-600 text-white font-black text-lg disabled:opacity-50 hover:from-amber-400 hover:to-orange-500 transform hover:scale-105 active:scale-95 transition-all shadow-lg shadow-amber-500/20"
            >
              Create Hero!
            </button>
          </div>
        </div>
      )}

      {step === "creating" && (
        <div className="text-center py-20">
          <div className="text-6xl mb-4 animate-bounce">&#9876;&#65039;</div>
          <p className="text-xl font-bold text-purple-400 animate-pulse">
            Forging your destiny...
          </p>
        </div>
      )}
    </div>
  );
}
