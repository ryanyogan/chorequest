import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { WorldMap } from "~/components/world-map/WorldMap";
import { listChores } from "~/server/functions/chores";

export const Route = createFileRoute("/_authed/world-map")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.familyId) return { zones: [] };
    const chores = await listChores({ data: { familyId: user.familyId } });

    const zoneCounts: Record<string, { total: number; completed: number }> = {};
    for (const chore of chores) {
      const z = (chore as any).zone || "general";
      if (!zoneCounts[z]) zoneCounts[z] = { total: 0, completed: 0 };
      zoneCounts[z].total++;
      if ((chore as any).status === "approved") zoneCounts[z].completed++;
    }

    return { zoneCounts };
  },
  component: WorldMapPage,
});

function WorldMapPage() {
  const { zoneCounts } = Route.useLoaderData();
  const navigate = useNavigate();

  const zones = [
    { id: "kitchen", name: "Kitchen Kingdom", emoji: "\uD83C\uDF73", x: 25, y: 30, color: "#F59E0B", questCount: zoneCounts.kitchen?.total || 0, completedCount: zoneCounts.kitchen?.completed || 0, unlocked: true },
    { id: "bathroom", name: "Bathroom Bay", emoji: "\uD83D\uDEC1", x: 70, y: 20, color: "#3B82F6", questCount: zoneCounts.bathroom?.total || 0, completedCount: zoneCounts.bathroom?.completed || 0, unlocked: true },
    { id: "bedroom", name: "Bedroom Peaks", emoji: "\uD83D\uDECF\uFE0F", x: 50, y: 55, color: "#8B5CF6", questCount: zoneCounts.bedroom?.total || 0, completedCount: zoneCounts.bedroom?.completed || 0, unlocked: true },
    { id: "outdoor", name: "Outdoor Wilds", emoji: "\uD83C\uDF33", x: 15, y: 70, color: "#10B981", questCount: zoneCounts.outdoor?.total || 0, completedCount: zoneCounts.outdoor?.completed || 0, unlocked: true },
    { id: "general", name: "Town Square", emoji: "\uD83C\uDFE0", x: 50, y: 85, color: "#EC4899", questCount: zoneCounts.general?.total || 0, completedCount: zoneCounts.general?.completed || 0, unlocked: true },
  ];

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-black text-white">&#128506; World Map</h1>
      <WorldMap
        zones={zones}
        onZoneClick={(zoneId) => navigate({ to: "/quest-board", search: { zone: zoneId } as any })}
      />
      <div className="grid grid-cols-3 sm:grid-cols-5 gap-2 text-center">
        {zones.map((z) => (
          <div key={z.id} className="bg-gray-900/60 rounded-xl p-2">
            <div className="text-lg">{z.emoji}</div>
            <div className="text-[10px] text-gray-400">{z.questCount} quests</div>
          </div>
        ))}
      </div>
    </div>
  );
}
