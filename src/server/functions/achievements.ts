import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import {
  userAchievements,
  achievementDefs,
  choreCompletions,
  characters,
  streaks,
  inventoryItems,
  bossDamageLog,
  dailySpins,
} from "~/db/schema";
import { eq, and, count } from "drizzle-orm";
import { ACHIEVEMENTS } from "../lib/achievement-defs";

export const seedAchievements = createServerFn({ method: "POST" }).handler(async () => {
  // Insert achievement definitions if they don't exist
  for (const ach of ACHIEVEMENTS) {
    const existing = await db.query.achievementDefs.findFirst({
      where: eq(achievementDefs.key, ach.key),
    });
    if (!existing) {
      await db.insert(achievementDefs).values(ach);
    }
  }
  return { seeded: ACHIEVEMENTS.length };
});

export const getUserAchievements = createServerFn({ method: "GET" })
  .validator((data: { userId: number }) => data)
  .handler(async ({ data }) => {
    const allDefs = await db.query.achievementDefs.findMany();
    const unlocked = await db.query.userAchievements.findMany({
      where: eq(userAchievements.userId, data.userId),
    });

    const unlockedIds = new Set(unlocked.map((u) => u.achievementDefId));

    return allDefs.map((def) => ({
      ...def,
      unlocked: unlockedIds.has(def.id),
      unlockedAt: unlocked.find((u) => u.achievementDefId === def.id)?.unlockedAt,
    }));
  });

export const checkAndUnlockAchievements = createServerFn({ method: "POST" })
  .validator((data: { userId: number }) => data)
  .handler(async ({ data }) => {
    const allDefs = await db.query.achievementDefs.findMany();
    const unlocked = await db.query.userAchievements.findMany({
      where: eq(userAchievements.userId, data.userId),
    });
    const unlockedKeys = new Set(
      unlocked.map((u) => {
        const def = allDefs.find((d) => d.id === u.achievementDefId);
        return def?.key;
      })
    );

    const character = await db.query.characters.findFirst({
      where: eq(characters.userId, data.userId),
      with: { inventory: true },
    });
    const streak = await db.query.streaks.findFirst({
      where: eq(streaks.userId, data.userId),
    });
    const completions = await db.query.choreCompletions.findMany({
      where: and(eq(choreCompletions.completedById, data.userId), eq(choreCompletions.status, "approved")),
    });
    const bossHits = await db.query.bossDamageLog.findMany({
      where: eq(bossDamageLog.userId, data.userId),
    });

    const stats = {
      chores_completed: completions.length,
      level_reached: character?.level || 0,
      total_xp: character?.totalXp || 0,
      streak_days: streak?.currentStreak || 0,
      boss_hits: bossHits.length,
      items_owned: character?.inventory?.length || 0,
      gold_accumulated: character?.gold || 0,
    };

    const newlyUnlocked: string[] = [];

    for (const def of allDefs) {
      if (unlockedKeys.has(def.key)) continue;

      const statValue = stats[def.conditionType as keyof typeof stats];
      if (statValue !== undefined && statValue >= def.conditionValue) {
        await db.insert(userAchievements).values({
          userId: data.userId,
          achievementDefId: def.id,
        });
        newlyUnlocked.push(def.key);
      }
    }

    return {
      newlyUnlocked,
      achievements: newlyUnlocked.map((key) => allDefs.find((d) => d.key === key)),
    };
  });
