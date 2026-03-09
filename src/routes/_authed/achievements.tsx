import { createFileRoute } from "@tanstack/react-router";
import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { getUserAchievements, checkAndUnlockAchievements, seedAchievements } from "~/server/functions/achievements";

export const Route = createFileRoute("/_authed/achievements")({
  loader: async ({ context }) => {
    // Ensure achievements are seeded
    await seedAchievements();
    const achievements = await getUserAchievements({ data: { userId: context.user.id } });
    // Check for new unlocks
    const newUnlocks = await checkAndUnlockAchievements({ data: { userId: context.user.id } });
    return { achievements, newUnlocks };
  },
  component: AchievementsPage,
});

const tierColors = {
  bronze: "border-amber-700 bg-amber-900/20 shadow-amber-700/20",
  silver: "border-gray-400 bg-gray-500/20 shadow-gray-400/20",
  gold: "border-yellow-400 bg-yellow-500/20 shadow-yellow-400/30",
};

function AchievementsPage() {
  const { achievements, newUnlocks } = Route.useLoaderData();

  useGSAP(() => {
    gsap.fromTo(
      ".achievement-card",
      { y: 20, opacity: 0, scale: 0.9 },
      { y: 0, opacity: 1, scale: 1, stagger: 0.04, duration: 0.3, ease: "back.out(2)" }
    );
  }, []);

  const categories = [...new Set(achievements.map((a: any) => a.category))];
  const unlocked = achievements.filter((a: any) => a.unlocked);

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-black text-white">&#127942; Achievements</h1>
        <span className="text-sm text-purple-400 font-bold">
          {unlocked.length} / {achievements.length} unlocked
        </span>
      </div>

      {/* Progress bar */}
      <div className="h-3 bg-gray-800 rounded-full overflow-hidden">
        <div
          className="h-full bg-gradient-to-r from-amber-500 to-orange-500 rounded-full transition-all duration-500"
          style={{ width: `${(unlocked.length / achievements.length) * 100}%` }}
        />
      </div>

      {/* New unlocks banner */}
      {newUnlocks.newlyUnlocked.length > 0 && (
        <div className="bg-amber-500/10 border border-amber-500/30 rounded-2xl p-4">
          <h3 className="font-bold text-amber-400 mb-2">&#127881; New Achievements Unlocked!</h3>
          <div className="flex flex-wrap gap-2">
            {newUnlocks.achievements.map((a: any) => (
              <span key={a.key} className="px-3 py-1 bg-amber-500/20 rounded-lg text-sm text-amber-300 font-bold">
                {a.emoji} {a.name}
              </span>
            ))}
          </div>
        </div>
      )}

      {/* Achievement grid by category */}
      {categories.map((category) => (
        <div key={category as string}>
          <h3 className="text-sm font-bold text-gray-400 uppercase tracking-wider mb-3 capitalize">
            {category as string}
          </h3>
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
            {achievements
              .filter((a: any) => a.category === category)
              .map((achievement: any) => (
                <div
                  key={achievement.key}
                  className={`achievement-card rounded-2xl border p-4 shadow-lg ${
                    achievement.unlocked
                      ? tierColors[achievement.tier as keyof typeof tierColors]
                      : "border-gray-700 bg-gray-800/30 opacity-50"
                  }`}
                >
                  <div className="text-3xl mb-2">{achievement.emoji}</div>
                  <h4 className="text-sm font-bold text-white">{achievement.name}</h4>
                  <p className="text-[10px] text-gray-400 mt-1">{achievement.description}</p>
                  <div className="mt-2 flex items-center justify-between">
                    <span className={`text-[10px] font-bold uppercase ${
                      achievement.tier === "gold" ? "text-yellow-400" :
                      achievement.tier === "silver" ? "text-gray-300" : "text-amber-600"
                    }`}>{achievement.tier}</span>
                    {achievement.unlocked && (
                      <span className="text-[10px] text-green-400 font-bold">&#10004;</span>
                    )}
                  </div>
                </div>
              ))}
          </div>
        </div>
      ))}
    </div>
  );
}
