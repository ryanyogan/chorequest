import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { users, chores, choreCompletions, characters, activityFeed, bossBattles } from "~/db/schema";
import { eq, and, desc } from "drizzle-orm";

export const getParentDashboard = createServerFn({ method: "GET" })
  .validator((data: { familyId: number }) => data)
  .handler(async ({ data }) => {
    // Get all family members with their characters
    const members = await db.query.users.findMany({
      where: eq(users.familyId, data.familyId),
      with: { character: true, streak: true },
    });

    // Get pending approvals
    const allChores = await db.query.chores.findMany({
      where: eq(chores.familyId, data.familyId),
      with: { assignedTo: true, completions: { with: { completedBy: true } } },
    });

    const pendingApprovals = allChores
      .filter((c) => c.status === "submitted")
      .map((c) => ({
        chore: c,
        completion: c.completions.find((comp) => comp.status === "pending"),
      }))
      .filter((x) => x.completion);

    // Get completion heatmap (last 90 days)
    const allCompletions = await db.query.choreCompletions.findMany({
      where: eq(choreCompletions.status, "approved"),
    });

    const heatmap: Record<string, number> = {};
    for (const comp of allCompletions) {
      const date = comp.createdAt.split("T")[0];
      heatmap[date] = (heatmap[date] || 0) + 1;
    }

    // Recent activity
    const recentActivity = await db.query.activityFeed.findMany({
      where: eq(activityFeed.familyId, data.familyId),
      orderBy: [desc(activityFeed.createdAt)],
      limit: 30,
    });

    // Active boss
    const activeBoss = await db.query.bossBattles.findFirst({
      where: and(
        eq(bossBattles.familyId, data.familyId),
        eq(bossBattles.status, "active")
      ),
    });

    // Stats per kid
    const kidStats = members
      .filter((m) => m.role === "kid")
      .map((m) => ({
        id: m.id,
        name: m.name,
        level: m.character?.level || 0,
        totalXp: m.character?.totalXp || 0,
        gold: m.character?.gold || 0,
        className: m.character?.className || "none",
        streak: m.streak?.currentStreak || 0,
        choresCompleted: allCompletions.filter(
          (c) => c.completedById === m.id
        ).length,
      }));

    return {
      members,
      pendingApprovals,
      heatmap,
      recentActivity,
      activeBoss,
      kidStats,
      totalChores: allChores.length,
      completedChores: allCompletions.length,
    };
  });

export const getActivityFeed = createServerFn({ method: "GET" })
  .validator((data: { familyId: number; limit?: number }) => data)
  .handler(async ({ data }) => {
    const activities = await db.query.activityFeed.findMany({
      where: eq(activityFeed.familyId, data.familyId),
      orderBy: [desc(activityFeed.createdAt)],
      limit: data.limit || 20,
    });

    // Enrich with user info
    const userIds = [...new Set(activities.map((a) => a.userId))];
    const usersData = await Promise.all(
      userIds.map((id) => db.query.users.findFirst({ where: eq(users.id, id) }))
    );
    const userMap = Object.fromEntries(usersData.filter(Boolean).map((u) => [u!.id, u!]));

    return activities.map((a) => ({
      ...a,
      eventData: JSON.parse(a.eventData),
      user: userMap[a.userId],
    }));
  });
