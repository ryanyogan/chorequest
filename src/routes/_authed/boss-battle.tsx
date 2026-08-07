import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { getActiveBoss, spawnBoss, getBossHistory } from "~/server/functions/boss-battles";
import { HealthBar } from "~/components/game-ui/HealthBar";

export const Route = createFileRoute("/_authed/boss-battle")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.familyId) return { boss: null, history: [], isParent: user.role === "parent" };
    const [boss, history] = await Promise.all([
      getActiveBoss({ data: { familyId: user.familyId } }),
      getBossHistory({ data: { familyId: user.familyId } }),
    ]);
    return { boss, history, isParent: user.role === "parent" };
  },
  component: BossBattle,
});

function BossBattle() {
  const { boss: initialBoss, history, isParent } = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const [boss, setBoss] = useState(initialBoss);

  const handleSpawnBoss = async () => {
    if (!user.familyId) return;
    const newBoss = await spawnBoss({ data: { familyId: user.familyId, createdById: user.id } });
    setBoss({ ...newBoss, recentDamage: [], damageByUser: {}, hpPercentage: 100 });
  };

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-black text-white">&#9876;&#65039; Boss Battle</h1>

      {boss ? (
        <div className="space-y-6">
          {/* Boss display */}
          <div className="bg-red-950/30 backdrop-blur rounded-3xl border border-red-500/30 p-4 sm:p-6 shadow-xl text-center">
            <div className="text-5xl sm:text-7xl mb-4 animate-bounce">{boss.bossEmoji}</div>
            <h2 className="text-2xl font-black text-red-400 mb-2">{boss.bossName}</h2>
            <HealthBar
              currentHp={boss.currentHp}
              maxHp={boss.maxHp}
              bossName={boss.bossName}
              bossEmoji={boss.bossEmoji}
            />
            <p className="text-sm text-gray-400 mt-3">
              Complete chores to deal damage! Each approved chore hits the boss.
            </p>
            {boss.status === "defeated" && (
              <div className="mt-4 p-4 bg-green-500/10 rounded-xl border border-green-500/30">
                <div className="text-3xl mb-2">&#127881;</div>
                <h3 className="text-lg font-black text-green-400">BOSS DEFEATED!</h3>
                <p className="text-sm text-gray-400">
                  Everyone earns +{boss.rewardXp} XP and +{boss.rewardGold} Gold!
                </p>
              </div>
            )}
          </div>

          {/* Damage leaderboard */}
          {boss.damageByUser && Object.keys(boss.damageByUser).length > 0 && (
            <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6">
              <h3 className="text-lg font-black text-white mb-4">&#128481; Damage Rankings</h3>
              <div className="space-y-2">
                {Object.entries(boss.damageByUser as Record<number, number>)
                  .sort(([, a], [, b]) => b - a)
                  .map(([userId, damage], i) => (
                    <div key={userId} className="flex items-center justify-between bg-gray-800/50 rounded-xl p-3">
                      <div className="flex items-center gap-3">
                        <span className="text-lg font-black text-gray-500">#{i + 1}</span>
                        <span className="text-sm text-white font-bold">Hero #{userId}</span>
                      </div>
                      <span className="text-red-400 font-bold">{damage} DMG</span>
                    </div>
                  ))}
              </div>
            </div>
          )}

          {/* Recent damage log */}
          {boss.recentDamage && boss.recentDamage.length > 0 && (
            <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6">
              <h3 className="text-lg font-black text-white mb-4">&#9889; Recent Hits</h3>
              <div className="space-y-1 max-h-40 overflow-y-auto">
                {boss.recentDamage.map((entry: any) => (
                  <div key={entry.id} className="flex items-center justify-between text-sm">
                    <span className="text-gray-400">Hero #{entry.userId}</span>
                    <span className="text-red-400 font-bold">-{entry.damageDealt} HP</span>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      ) : (
        <div className="text-center py-12">
          <div className="text-6xl mb-4">&#128009;</div>
          <h2 className="text-xl font-black text-gray-400 mb-2">No Active Boss</h2>
          <p className="text-sm text-gray-500 mb-6">
            {isParent ? "Spawn a boss for your family to battle together!" : "Ask a parent to spawn a new boss!"}
          </p>
          {isParent && (
            <button onClick={handleSpawnBoss}
              className="px-8 py-3 rounded-xl bg-gradient-to-r from-red-500 to-pink-600 text-white font-black text-lg hover:from-red-400 hover:to-pink-500 transition-all shadow-lg shadow-red-500/20 transform hover:scale-105 active:scale-95">
              &#9876;&#65039; Summon a Boss!
            </button>
          )}
        </div>
      )}

      {/* Boss history */}
      {history.length > 0 && (
        <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6">
          <h3 className="text-lg font-black text-white mb-4">&#128214; Battle History</h3>
          <div className="space-y-2">
            {history.map((b: any) => (
              <div key={b.id} className="flex items-center justify-between bg-gray-800/50 rounded-xl p-3">
                <div className="flex items-center gap-2">
                  <span className="text-xl">{b.bossEmoji}</span>
                  <span className="text-sm font-bold text-white">{b.bossName}</span>
                </div>
                <span className={`text-xs font-bold px-2 py-1 rounded-lg ${
                  b.status === "defeated" ? "bg-green-500/20 text-green-400" :
                  b.status === "expired" ? "bg-gray-500/20 text-gray-400" :
                  "bg-red-500/20 text-red-400"
                }`}>
                  {b.status}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
