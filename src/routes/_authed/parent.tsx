import { createFileRoute } from "@tanstack/react-router";
import { useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { getParentDashboard } from "~/server/functions/analytics";
import { approveChore } from "~/server/functions/chores";
import { useState } from "react";

export const Route = createFileRoute("/_authed/parent")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.familyId) return { dashboard: null };
    const dashboard = await getParentDashboard({ data: { familyId: user.familyId } });
    return { dashboard };
  },
  component: ParentDashboard,
});

function ParentDashboard() {
  const { dashboard } = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const [pendingApprovals, setPendingApprovals] = useState(dashboard?.pendingApprovals || []);

  useGSAP(() => {
    gsap.fromTo(
      ".parent-card",
      { y: 20, opacity: 0 },
      { y: 0, opacity: 1, stagger: 0.1, duration: 0.4, ease: "power2.out" }
    );
  }, []);

  if (!dashboard) {
    return (
      <div className="text-center py-20 text-gray-500">
        <h2 className="text-xl font-bold">Create or join a family first!</h2>
      </div>
    );
  }

  const handleApprove = async (completionId: number, bonus: number) => {
    await approveChore({
      data: { completionId, approvedById: user.id, bonusPoints: bonus },
    });
    setPendingApprovals((prev: any[]) => prev.filter((p: any) => p.completion?.id !== completionId));
  };

  // Get family join code
  const family = user.family;

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
        <h1 className="text-xl sm:text-2xl font-black text-white">&#128202; Command Center</h1>
        {family && (
          <div className="bg-gray-800 px-3 sm:px-4 py-2 rounded-xl self-start sm:self-auto">
            <span className="text-xs text-gray-400">Guild Code: </span>
            <span className="font-mono font-bold text-amber-400">{family.joinCode}</span>
          </div>
        )}
      </div>

      {/* Stats overview */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {[
          { label: "Total Chores", value: dashboard.totalChores, emoji: "\uD83D\uDCDC", color: "from-blue-500 to-indigo-600" },
          { label: "Completed", value: dashboard.completedChores, emoji: "\u2705", color: "from-green-500 to-emerald-600" },
          { label: "Pending", value: pendingApprovals.length, emoji: "\u23F3", color: "from-amber-500 to-orange-600" },
          { label: "Members", value: dashboard.members.length, emoji: "\uD83D\uDC65", color: "from-purple-500 to-violet-600" },
        ].map((stat) => (
          <div key={stat.label} className={`parent-card bg-gradient-to-br ${stat.color} rounded-2xl p-4 text-center shadow-lg`}>
            <div className="text-2xl mb-1">{stat.emoji}</div>
            <div className="text-2xl font-black text-white">{stat.value}</div>
            <div className="text-[10px] text-white/70">{stat.label}</div>
          </div>
        ))}
      </div>

      {/* Pending approvals */}
      {pendingApprovals.length > 0 && (
        <div className="parent-card bg-amber-950/30 backdrop-blur rounded-3xl border border-amber-500/30 p-6 shadow-xl">
          <h3 className="text-lg font-black text-amber-400 mb-4">&#9203; Pending Approvals</h3>
          <div className="space-y-3">
            {pendingApprovals.map((item: any) => (
              <div key={item.completion?.id} className="flex flex-col sm:flex-row sm:items-center justify-between bg-gray-800/50 rounded-xl p-3 sm:p-4 gap-2 sm:gap-0">
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="text-lg flex-shrink-0">{item.chore?.emoji}</span>
                    <span className="text-sm font-bold text-white truncate">{item.chore?.title}</span>
                  </div>
                  <span className="text-xs text-gray-400">
                    by {item.completion?.completedBy?.name || "Unknown"}
                  </span>
                </div>
                <div className="flex gap-2 flex-shrink-0">
                  <button
                    onClick={() => handleApprove(item.completion?.id, 0)}
                    className="flex-1 sm:flex-none px-3 py-2 sm:py-1.5 rounded-lg bg-green-500 text-white text-xs font-bold hover:bg-green-400 active:bg-green-600 transition-colors"
                  >
                    &#10004; Approve
                  </button>
                  <button
                    onClick={() => handleApprove(item.completion?.id, 10)}
                    className="flex-1 sm:flex-none px-3 py-2 sm:py-1.5 rounded-lg bg-amber-500 text-white text-xs font-bold hover:bg-amber-400 active:bg-amber-600 transition-colors"
                  >
                    &#11088; +10 Bonus
                  </button>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Kid stats */}
      <div className="parent-card bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6 shadow-xl">
        <h3 className="text-lg font-black text-white mb-4">&#9876;&#65039; Heroes</h3>
        <div className="space-y-3">
          {dashboard.kidStats.map((kid: any) => (
            <div key={kid.id} className="bg-gray-800/50 rounded-xl p-4">
              <div className="flex items-center justify-between mb-2">
                <div className="flex items-center gap-2">
                  <span className="text-lg">{
                    kid.className === "warrior" ? "\u2694\uFE0F" :
                    kid.className === "wizard" ? "\uD83E\uDDD9" :
                    kid.className === "ranger" ? "\uD83C\uDFF9" : "\u2728"
                  }</span>
                  <div>
                    <span className="text-sm font-bold text-white">{kid.name}</span>
                    <span className="text-[10px] text-gray-400 capitalize ml-2">{kid.className}</span>
                  </div>
                </div>
                <span className="text-sm font-bold text-purple-400">Lv.{kid.level}</span>
              </div>
              <div className="flex flex-wrap gap-x-4 gap-y-1 text-xs text-gray-400">
                <span>&#11088; {kid.totalXp} XP</span>
                <span>&#129689; {kid.gold} Gold</span>
                <span>&#128293; {kid.streak} Streak</span>
                <span>&#10004; {kid.choresCompleted} Done</span>
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Activity heatmap */}
      {Object.keys(dashboard.heatmap).length > 0 && (
        <div className="parent-card bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6 shadow-xl">
          <h3 className="text-lg font-black text-white mb-4">&#128293; Activity Heatmap</h3>
          <div className="flex flex-wrap gap-1">
            {Object.entries(dashboard.heatmap as Record<string, number>)
              .sort(([a], [b]) => a.localeCompare(b))
              .slice(-60)
              .map(([date, count]) => (
                <div
                  key={date}
                  className={`w-4 h-4 rounded-sm ${
                    count >= 5 ? "bg-green-400" :
                    count >= 3 ? "bg-green-500" :
                    count >= 1 ? "bg-green-700" : "bg-gray-800"
                  }`}
                  title={`${date}: ${count} completions`}
                />
              ))}
          </div>
        </div>
      )}

      {/* Recent activity */}
      <div className="parent-card bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6 shadow-xl">
        <h3 className="text-lg font-black text-white mb-4">&#128240; Recent Activity</h3>
        <div className="space-y-2 max-h-60 overflow-y-auto">
          {dashboard.recentActivity.slice(0, 15).map((activity: any) => (
            <div key={activity.id} className="flex items-center gap-3 text-sm">
              <span className="text-gray-500 text-[10px]">
                {new Date(activity.createdAt).toLocaleString()}
              </span>
              <span className="text-gray-300">{activity.eventType.replace(/_/g, " ")}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
