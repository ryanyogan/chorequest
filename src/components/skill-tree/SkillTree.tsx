import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { SKILL_TREE, type SkillDef } from "~/server/lib/loot-tables";

interface SkillTreeProps {
  characterClass: string;
  characterLevel: number;
  unlockedSkills: string[];
  onUnlock: (skillId: string) => void;
}

export function SkillTree({ characterClass, characterLevel, unlockedSkills, onUnlock }: SkillTreeProps) {
  const treeRef = useRef<HTMLDivElement>(null);

  const availableSkills = SKILL_TREE.filter(
    (s) => s.classRestriction === null || s.classRestriction === characterClass
  );

  const universalSkills = availableSkills.filter((s) => s.classRestriction === null);
  const classSkills = availableSkills.filter((s) => s.classRestriction === characterClass);

  useGSAP(() => {
    gsap.fromTo(
      ".skill-node",
      { scale: 0, opacity: 0 },
      { scale: 1, opacity: 1, stagger: 0.08, duration: 0.4, ease: "back.out(2)" }
    );
  }, []);

  const renderSkillNode = (skill: SkillDef) => {
    const isUnlocked = unlockedSkills.includes(skill.id);
    const canUnlock =
      !isUnlocked &&
      characterLevel >= skill.levelRequired &&
      (skill.parentSkillId === null || unlockedSkills.includes(skill.parentSkillId));

    return (
      <button
        key={skill.id}
        onClick={() => canUnlock && onUnlock(skill.id)}
        disabled={!canUnlock}
        className={`skill-node flex flex-col items-center gap-1 p-3 rounded-2xl border-2 transition-all w-28 ${
          isUnlocked
            ? "border-amber-400 bg-amber-500/10 shadow-lg shadow-amber-400/20"
            : canUnlock
              ? "border-green-400 bg-green-500/10 hover:bg-green-500/20 cursor-pointer hover:scale-105"
              : "border-gray-700 bg-gray-800/50 opacity-50 cursor-not-allowed"
        }`}
      >
        <span className="text-2xl">{skill.emoji}</span>
        <span className="text-xs font-bold text-white text-center leading-tight">{skill.name}</span>
        <span className="text-[10px] text-gray-400 text-center">{skill.description}</span>
        <span className="text-[10px] font-bold text-purple-400">Lv.{skill.levelRequired}</span>
        {isUnlocked && (
          <span className="text-[10px] font-bold text-amber-400">&#10004; Unlocked</span>
        )}
      </button>
    );
  };

  return (
    <div ref={treeRef} className="p-6">
      <h2 className="text-xl font-black text-white mb-6">&#127795; Skill Tree</h2>

      {/* Universal skills */}
      <div className="mb-8">
        <h3 className="text-sm font-bold text-gray-400 uppercase tracking-wider mb-4">
          Universal Skills
        </h3>
        <div className="flex flex-wrap gap-4 items-start">
          {universalSkills.map(renderSkillNode)}
        </div>
      </div>

      {/* Class skills */}
      <div>
        <h3 className="text-sm font-bold text-gray-400 uppercase tracking-wider mb-4">
          {characterClass.charAt(0).toUpperCase() + characterClass.slice(1)} Skills
        </h3>
        <div className="flex flex-wrap gap-4 items-start">
          {classSkills.map(renderSkillNode)}
        </div>
      </div>
    </div>
  );
}
