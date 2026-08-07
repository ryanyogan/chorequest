import { createFileRoute, Link } from "@tanstack/react-router";
import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { CharacterSprite } from "~/components/game-ui/CharacterSprite";
import { XPBar } from "~/components/game-ui/XPBar";
import { LevelBadge } from "~/components/game-ui/LevelBadge";
import { getCharacter } from "~/server/functions/characters";
import { listChores } from "~/server/functions/chores";
import { getActiveBoss } from "~/server/functions/boss-battles";
import { canSpin } from "~/server/functions/spin-wheel";
import { xpProgress } from "~/server/lib/xp-engine";

export const Route = createFileRoute("/_authed/dashboard")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.character) return { character: null, chores: [], boss: null, canSpinToday: false };

    const [chores, boss, spinStatus] = await Promise.all([
      user.familyId ? listChores({ data: { familyId: user.familyId, status: "assigned" } }) : [],
      user.familyId ? getActiveBoss({ data: { familyId: user.familyId } }) : null,
      canSpin({ data: { userId: user.id } }),
    ]);

    const myChores = chores.filter((c: any) => c.assignedToId === user.id);
    return { character: user.character, chores: myChores, boss, canSpinToday: spinStatus.canSpin };
  },
  component: Dashboard,
});

function Dashboard() {
  const { character, chores, boss, canSpinToday } = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const containerRef = useRef<HTMLDivElement>(null);

  useGSAP(() => {
    gsap.fromTo(
      ".dash-card",
      { y: 20, opacity: 0 },
      { y: 0, opacity: 1, stagger: 0.08, duration: 0.4, ease: "power2.out" }
    );
  }, []);

  if (!character) {
    return (
      <div className="text-center py-20">
        <div className="text-6xl mb-4">&#9876;&#65039;</div>
        <h2 className="text-2xl font-black text-white mb-2">Create Your Hero!</h2>
        <p className="text-gray-400 mb-6">Choose a class and begin your adventure</p>
        <Link to="/character"
          className="px-8 py-3 rounded-xl bg-gradient-to-r from-amber-500 to-orange-600 text-white font-black text-lg inline-block hover:from-amber-400 hover:to-orange-500 transition-all">
          Start!
        </Link>
      </div>
    );
  }

  const progress = xpProgress(character.totalXp);

  // Quick action cards
  const quickActions = [
    { to: "/quest-board", emoji: "\uD83D\uDCDC", label: "Quest Board", sublabel: `${chores.length} active`, color: "from-blue-500 to-indigo-600" },
    { to: "/world-map", emoji: "\uD83D\uDDFA\uFE0F", label: "World Map", sublabel: "Explore zones", color: "from-green-500 to-emerald-600" },
    { to: "/spin-wheel", emoji: "\uD83C\uDFA1", label: "Daily Spin", sublabel: canSpinToday ? "Ready!" : "Done today", color: canSpinToday ? "from-amber-500 to-orange-600" : "from-gray-600 to-gray-700" },
    { to: "/boss-battle", emoji: "\u2694\uFE0F", label: "Boss Battle", sublabel: boss ? `${boss.hpPercentage}% HP` : "No boss", color: boss ? "from-red-500 to-pink-600" : "from-gray-600 to-gray-700" },
    { to: "/shop", emoji: "\uD83D\uDED2", label: "Shop", sublabel: `${character.gold}g`, color: "from-purple-500 to-violet-600" },
    { to: "/pet", emoji: "\uD83D\uDC3E", label: "My Pet", sublabel: "Check in!", color: "from-pink-500 to-rose-600" },
    { to: "/achievements", emoji: "\uD83C\uDFC6", label: "Achievements", sublabel: "Trophy case", color: "from-yellow-500 to-amber-600" },
    { to: "/skill-tree", emoji: "\uD83C\uDF33", label: "Skills", sublabel: `Lv.${progress.level}`, color: "from-teal-500 to-cyan-600" },
  ];

  return (
    <div ref={containerRef} className="space-y-6">
      {/* Character card */}
      <div className="dash-card bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-4 sm:p-6 shadow-xl">
        <div className="flex items-center gap-3 sm:gap-4">
          <CharacterSprite className={character.className as any} level={progress.level} size="lg" animate />
          <div className="flex-1 min-w-0">
            <h2 className="text-xl sm:text-2xl font-black text-white truncate">{character.name}</h2>
            <p className="text-sm text-purple-400 capitalize mb-2">{character.className}</p>
            <XPBar {...progress} />
            <div className="flex items-center gap-3 sm:gap-4 mt-2 text-xs sm:text-sm">
              <span className="text-amber-400 font-bold">&#129689; {character.gold} Gold</span>
              <span className="text-orange-400 font-bold">&#128293; {user.streak?.currentStreak || 0} Streak</span>
            </div>
          </div>
        </div>
      </div>

      {/* Quick actions grid */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {quickActions.map((action) => (
          <Link
            key={action.to}
            to={action.to}
            className={`dash-card bg-gradient-to-br ${action.color} rounded-2xl p-4 text-center hover:scale-105 active:scale-95 transition-transform shadow-lg`}
          >
            <div className="text-3xl mb-1">{action.emoji}</div>
            <div className="text-sm font-bold text-white">{action.label}</div>
            <div className="text-[10px] text-white/60">{action.sublabel}</div>
          </Link>
        ))}
      </div>

      {/* Active quests */}
      {chores.length > 0 && (
        <div className="dash-card bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-4 sm:p-6 shadow-xl">
          <h3 className="text-lg font-black text-white mb-4">&#9876;&#65039; Active Quests</h3>
          <div className="space-y-3">
            {chores.slice(0, 3).map((chore: any) => (
              <div key={chore.id} className="flex items-center justify-between bg-gray-800/50 rounded-xl p-3 gap-2">
                <div className="flex items-center gap-2 sm:gap-3 min-w-0">
                  <span className="text-lg sm:text-xl flex-shrink-0">{chore.emoji}</span>
                  <div className="min-w-0">
                    <span className="text-sm font-bold text-white truncate block">{chore.title}</span>
                    <span className={`text-[10px] font-bold uppercase ${
                      chore.rarity === "legendary" ? "text-amber-400" :
                      chore.rarity === "epic" ? "text-purple-400" :
                      chore.rarity === "rare" ? "text-blue-400" : "text-gray-500"
                    }`}>{chore.rarity}</span>
                  </div>
                </div>
                <span className="text-amber-400 font-bold text-xs sm:text-sm flex-shrink-0">+{chore.points} XP</span>
              </div>
            ))}
          </div>
          {chores.length > 3 && (
            <Link to="/quest-board" className="block text-center text-sm text-purple-400 mt-3 hover:text-purple-300">
              View all {chores.length} quests &#8594;
            </Link>
          )}
        </div>
      )}

      {/* Boss status */}
      {boss && (
        <Link to="/boss-battle" className="dash-card block bg-red-950/30 backdrop-blur rounded-3xl border border-red-500/30 p-6 shadow-xl hover:border-red-500/50 transition-colors">
          <div className="flex items-center justify-between">
            <div>
              <h3 className="text-lg font-black text-red-400">&#9876;&#65039; Boss Battle Active!</h3>
              <p className="text-sm text-gray-400">{boss.bossEmoji} {boss.bossName} - {boss.hpPercentage}% HP remaining</p>
            </div>
            <div className="text-4xl animate-pulse">{boss.bossEmoji}</div>
          </div>
        </Link>
      )}
    </div>
  );
}
