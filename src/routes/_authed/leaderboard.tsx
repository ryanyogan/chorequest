import { createFileRoute } from "@tanstack/react-router";
import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { getLeaderboard } from "~/server/functions/characters";

export const Route = createFileRoute("/_authed/leaderboard")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.familyId) return { leaderboard: [] };
    const leaderboard = await getLeaderboard({ data: { familyId: user.familyId } });
    return { leaderboard };
  },
  component: LeaderboardPage,
});

const rankEmojis = ["\uD83E\uDD47", "\uD83E\uDD48", "\uD83E\uDD49"];
const classEmojis: Record<string, string> = {
  warrior: "\u2694\uFE0F",
  wizard: "\uD83E\uDDD9",
  ranger: "\uD83C\uDFF9",
  healer: "\u2728",
};

function LeaderboardPage() {
  const { leaderboard } = Route.useLoaderData();

  useGSAP(() => {
    gsap.fromTo(
      ".leaderboard-row",
      { x: -30, opacity: 0 },
      { x: 0, opacity: 1, stagger: 0.08, duration: 0.4, ease: "power2.out" }
    );
  }, []);

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-black text-white">&#128200; Leaderboard</h1>

      {/* Podium for top 3 */}
      {leaderboard.length >= 3 && (
        <div className="flex items-end justify-center gap-2 sm:gap-4 py-6">
          {/* 2nd place */}
          <div className="text-center flex-1 max-w-[100px] sm:max-w-none sm:flex-none">
            <div className="text-2xl sm:text-3xl mb-2">{classEmojis[leaderboard[1].className]}</div>
            <div className="bg-gray-400/20 border border-gray-400/30 rounded-t-xl px-2 sm:px-6 py-3 sm:py-4">
              <div className="text-xl sm:text-2xl">{rankEmojis[1]}</div>
            </div>
            <div className="text-[10px] sm:text-xs font-bold text-gray-300 mt-1 truncate">{leaderboard[1].characterName}</div>
            <div className="text-[10px] text-gray-500">Lv.{leaderboard[1].level}</div>
          </div>
          {/* 1st place */}
          <div className="text-center flex-1 max-w-[110px] sm:max-w-none sm:flex-none">
            <div className="text-3xl sm:text-4xl mb-2">{classEmojis[leaderboard[0].className]}</div>
            <div className="bg-amber-500/20 border border-amber-400/30 rounded-t-xl px-3 sm:px-8 py-4 sm:py-6">
              <div className="text-2xl sm:text-3xl">{rankEmojis[0]}</div>
            </div>
            <div className="text-[10px] sm:text-xs font-bold text-amber-400 mt-1 truncate">{leaderboard[0].characterName}</div>
            <div className="text-[10px] text-gray-500">Lv.{leaderboard[0].level}</div>
          </div>
          {/* 3rd place */}
          <div className="text-center flex-1 max-w-[100px] sm:max-w-none sm:flex-none">
            <div className="text-2xl sm:text-3xl mb-2">{classEmojis[leaderboard[2].className]}</div>
            <div className="bg-amber-700/20 border border-amber-700/30 rounded-t-xl px-2 sm:px-6 py-2 sm:py-3">
              <div className="text-xl sm:text-2xl">{rankEmojis[2]}</div>
            </div>
            <div className="text-[10px] sm:text-xs font-bold text-amber-600 mt-1 truncate">{leaderboard[2].characterName}</div>
            <div className="text-[10px] text-gray-500">Lv.{leaderboard[2].level}</div>
          </div>
        </div>
      )}

      {/* Full ranking list */}
      <div className="space-y-2">
        {leaderboard.map((entry: any, i: number) => (
          <div
            key={entry.userId}
            className={`leaderboard-row flex items-center justify-between rounded-2xl p-4 border ${
              i === 0 ? "bg-amber-500/10 border-amber-500/30" :
              i === 1 ? "bg-gray-400/5 border-gray-400/20" :
              i === 2 ? "bg-amber-700/5 border-amber-700/20" :
              "bg-gray-900/60 border-gray-700/30"
            }`}
          >
            <div className="flex items-center gap-3">
              <span className="text-lg font-black text-gray-500 w-8">
                {i < 3 ? rankEmojis[i] : `#${i + 1}`}
              </span>
              <span className="text-xl">{classEmojis[entry.className]}</span>
              <div>
                <div className="text-sm font-bold text-white">{entry.characterName}</div>
                <div className="text-[10px] text-gray-400 capitalize">{entry.className} - {entry.name}</div>
              </div>
            </div>
            <div className="text-right">
              <div className="text-sm font-black text-purple-400">Lv.{entry.level}</div>
              <div className="text-[10px] text-gray-500">{entry.totalXp.toLocaleString()} XP</div>
              <div className="flex items-center gap-2 text-[10px]">
                <span className="text-amber-400">&#129689;{entry.gold}</span>
                <span className="text-orange-400">&#128293;{entry.streak}</span>
              </div>
            </div>
          </div>
        ))}
      </div>

      {leaderboard.length === 0 && (
        <div className="text-center py-12 text-gray-500">
          <div className="text-4xl mb-2">&#128200;</div>
          <p>No heroes in this guild yet!</p>
        </div>
      )}
    </div>
  );
}
