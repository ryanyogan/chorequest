import { createFileRoute } from "@tanstack/react-router";
import { SkillTree } from "~/components/skill-tree/SkillTree";

export const Route = createFileRoute("/_authed/skill-tree")({
  component: SkillTreePage,
});

function SkillTreePage() {
  const { user } = Route.useRouteContext();
  const character = user.character;

  if (!character) {
    return <div className="text-center py-20 text-gray-500">Create a character first!</div>;
  }

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-black text-white">&#127795; Skill Tree</h1>
      <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 shadow-xl">
        <SkillTree
          characterClass={character.className}
          characterLevel={character.level}
          unlockedSkills={character.skills?.map((s: any) => s.skillId) || []}
          onUnlock={(skillId) => {
            // In a real app, this would call a server function
            console.log("Unlock skill:", skillId);
          }}
        />
      </div>
    </div>
  );
}
