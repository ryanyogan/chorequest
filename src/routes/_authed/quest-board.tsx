import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { listChores, claimChore, submitChore, createChore } from "~/server/functions/chores";
import { QuestCard } from "~/components/quest/QuestCard";

export const Route = createFileRoute("/_authed/quest-board")({
  loader: async ({ context }) => {
    const user = context.user;
    if (!user.familyId) return { chores: [], isParent: user.role === "parent" };
    const chores = await listChores({ data: { familyId: user.familyId } });
    return { chores, isParent: user.role === "parent" };
  },
  component: QuestBoard,
});

function QuestBoard() {
  const { chores: initialChores, isParent } = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const [chores, setChores] = useState(initialChores);
  const [filter, setFilter] = useState("all");
  const [showCreate, setShowCreate] = useState(false);
  const [newChore, setNewChore] = useState({
    title: "", description: "", emoji: "sparkles", points: 10,
    rarity: "common" as "common" | "rare" | "epic" | "legendary",
    zone: "general" as "kitchen" | "bathroom" | "bedroom" | "outdoor" | "general",
  });

  const filtered = chores.filter((c: any) => {
    if (filter === "all") return true;
    if (filter === "available") return c.status === "available";
    if (filter === "mine") return c.assignedToId === user.id;
    if (filter === "submitted") return c.status === "submitted";
    return true;
  });

  const handleClaim = async (choreId: number) => {
    await claimChore({ data: { choreId, userId: user.id } });
    setChores(chores.map((c: any) =>
      c.id === choreId ? { ...c, status: "assigned", assignedToId: user.id } : c
    ));
  };

  const handleSubmit = async (choreId: number) => {
    await submitChore({ data: { choreId, userId: user.id } });
    setChores(chores.map((c: any) =>
      c.id === choreId ? { ...c, status: "submitted" } : c
    ));
  };

  const handleCreate = async () => {
    if (!newChore.title || !user.familyId) return;
    const created = await createChore({
      data: { ...newChore, familyId: user.familyId, createdById: user.id },
    });
    setChores([created, ...chores]);
    setShowCreate(false);
    setNewChore({ title: "", description: "", emoji: "sparkles", points: 10, rarity: "common", zone: "general" });
  };

  const filters = isParent
    ? ["all", "available", "submitted"]
    : ["all", "available", "mine"];

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-black text-white">&#128220; Quest Board</h1>
        {isParent && (
          <button onClick={() => setShowCreate(!showCreate)}
            className="px-4 py-2 rounded-xl bg-gradient-to-r from-green-500 to-emerald-600 text-white font-bold text-sm hover:from-green-400 hover:to-emerald-500 transition-all">
            + New Quest
          </button>
        )}
      </div>

      {/* Filters */}
      <div className="flex gap-2">
        {filters.map((f) => (
          <button key={f} onClick={() => setFilter(f)}
            className={`px-4 py-1.5 rounded-xl text-sm font-bold capitalize transition-all ${
              filter === f ? "bg-purple-500 text-white" : "bg-gray-800 text-gray-400 hover:bg-gray-700"
            }`}>{f}</button>
        ))}
      </div>

      {/* Create form */}
      {showCreate && (
        <div className="bg-gray-900/80 backdrop-blur rounded-2xl border border-green-500/20 p-4 sm:p-6 space-y-4">
          <h3 className="font-bold text-white">Create a New Quest</h3>
          <input type="text" placeholder="Quest title..." value={newChore.title}
            onChange={(e) => setNewChore({ ...newChore, title: e.target.value })}
            className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white text-base" />
          <textarea placeholder="Description (optional)" value={newChore.description}
            onChange={(e) => setNewChore({ ...newChore, description: e.target.value })}
            className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white h-20 text-base" />
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div>
              <label className="text-xs text-gray-400">Points</label>
              <input type="number" value={newChore.points} min={1} max={1000}
                onChange={(e) => setNewChore({ ...newChore, points: parseInt(e.target.value) || 10 })}
                className="w-full px-3 py-3 sm:py-2 rounded-xl bg-gray-800 border border-gray-700 text-white text-base" />
            </div>
            <div>
              <label className="text-xs text-gray-400">Rarity</label>
              <select value={newChore.rarity} onChange={(e) => setNewChore({ ...newChore, rarity: e.target.value as any })}
                className="w-full px-3 py-3 sm:py-2 rounded-xl bg-gray-800 border border-gray-700 text-white text-base">
                <option value="common">Common</option>
                <option value="rare">Rare</option>
                <option value="epic">Epic</option>
                <option value="legendary">Legendary</option>
              </select>
            </div>
            <div>
              <label className="text-xs text-gray-400">Zone</label>
              <select value={newChore.zone} onChange={(e) => setNewChore({ ...newChore, zone: e.target.value as any })}
                className="w-full px-3 py-3 sm:py-2 rounded-xl bg-gray-800 border border-gray-700 text-white text-base">
                <option value="general">General</option>
                <option value="kitchen">Kitchen</option>
                <option value="bathroom">Bathroom</option>
                <option value="bedroom">Bedroom</option>
                <option value="outdoor">Outdoor</option>
              </select>
            </div>
          </div>
          <div className="flex gap-3">
            <button onClick={handleCreate}
              className="flex-1 sm:flex-none px-6 py-3 sm:py-2 rounded-xl bg-gradient-to-r from-green-500 to-emerald-600 text-white font-bold active:from-green-600 active:to-emerald-700">
              Create Quest
            </button>
            <button onClick={() => setShowCreate(false)} className="flex-1 sm:flex-none px-6 py-3 sm:py-2 rounded-xl bg-gray-800 text-gray-400 font-bold active:bg-gray-700">
              Cancel
            </button>
          </div>
        </div>
      )}

      {/* Quest list */}
      <div className="grid gap-3 sm:grid-cols-2">
        {filtered.map((chore: any, i: number) => (
          <QuestCard
            key={chore.id}
            id={chore.id}
            title={chore.title}
            description={chore.description}
            emoji={chore.emoji}
            points={chore.points}
            rarity={chore.rarity}
            zone={chore.zone}
            status={chore.status}
            assignedTo={chore.assignedTo?.name}
            dueDate={chore.dueDate}
            onClaim={chore.status === "available" && !isParent ? () => handleClaim(chore.id) : undefined}
            onSubmit={chore.status === "assigned" && chore.assignedToId === user.id ? () => handleSubmit(chore.id) : undefined}
            index={i}
          />
        ))}
      </div>

      {filtered.length === 0 && (
        <div className="text-center py-12 text-gray-500">
          <div className="text-4xl mb-2">&#128220;</div>
          <p className="font-bold">No quests found</p>
          <p className="text-sm">
            {isParent ? "Create a new quest to get started!" : "Check back later for new quests!"}
          </p>
        </div>
      )}
    </div>
  );
}
