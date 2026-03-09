import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import {
  chores,
  choreCompletions,
  characters,
  streaks,
  activityFeed,
  bossBattles,
  bossDamageLog,
  families,
} from "~/db/schema";
import { eq, and, desc, sql } from "drizzle-orm";
import { calculateChoreXp, choreGoldReward, guildXpFromMember } from "../lib/xp-engine";

export const createChore = createServerFn({ method: "POST" })
  .validator(
    (data: {
      familyId: number;
      title: string;
      description?: string;
      emoji?: string;
      points: number;
      rarity?: "common" | "rare" | "epic" | "legendary";
      zone?: "kitchen" | "bathroom" | "bedroom" | "outdoor" | "general";
      recurring?: "none" | "daily" | "weekly";
      dueDate?: string;
      createdById: number;
      assignedToId?: number;
    }) => data
  )
  .handler(async ({ data }) => {
    const [chore] = await db
      .insert(chores)
      .values({
        familyId: data.familyId,
        title: data.title,
        description: data.description,
        emoji: data.emoji || "sparkles",
        points: data.points,
        rarity: data.rarity || "common",
        zone: data.zone || "general",
        recurring: data.recurring || "none",
        dueDate: data.dueDate,
        createdById: data.createdById,
        assignedToId: data.assignedToId,
        status: data.assignedToId ? "assigned" : "available",
      })
      .returning();

    // Log activity
    await db.insert(activityFeed).values({
      familyId: data.familyId,
      userId: data.createdById,
      eventType: "chore_created",
      eventData: JSON.stringify({ choreId: chore.id, title: chore.title, rarity: chore.rarity }),
    });

    return chore;
  });

export const listChores = createServerFn({ method: "GET" })
  .validator((data: { familyId: number; status?: string }) => data)
  .handler(async ({ data }) => {
    const conditions = [eq(chores.familyId, data.familyId)];
    if (data.status) {
      conditions.push(eq(chores.status, data.status as any));
    }

    return db.query.chores.findMany({
      where: and(...conditions),
      with: { createdBy: true, assignedTo: true },
      orderBy: [desc(chores.createdAt)],
    });
  });

export const claimChore = createServerFn({ method: "POST" })
  .validator((data: { choreId: number; userId: number }) => data)
  .handler(async ({ data }) => {
    await db
      .update(chores)
      .set({ assignedToId: data.userId, status: "assigned" })
      .where(eq(chores.id, data.choreId));
    return { success: true };
  });

export const submitChore = createServerFn({ method: "POST" })
  .validator((data: { choreId: number; userId: number; photoUrl?: string; notes?: string }) => data)
  .handler(async ({ data }) => {
    await db.update(chores).set({ status: "submitted" }).where(eq(chores.id, data.choreId));

    const [completion] = await db
      .insert(choreCompletions)
      .values({
        choreId: data.choreId,
        completedById: data.userId,
        photoUrl: data.photoUrl,
        notes: data.notes,
      })
      .returning();

    return completion;
  });

export const approveChore = createServerFn({ method: "POST" })
  .validator(
    (data: {
      completionId: number;
      approvedById: number;
      bonusPoints: number;
    }) => data
  )
  .handler(async ({ data }) => {
    // Get the completion + chore details
    const completion = await db.query.choreCompletions.findFirst({
      where: eq(choreCompletions.id, data.completionId),
      with: { chore: true, completedBy: { with: { character: true, streak: true } } },
    });

    if (!completion) throw new Error("Completion not found");

    const character = completion.completedBy.character;
    if (!character) throw new Error("Character not found");

    // Count chores completed today for combo
    const today = new Date().toISOString().split("T")[0];
    const todayCompletions = await db.query.choreCompletions.findMany({
      where: and(
        eq(choreCompletions.completedById, completion.completedById),
        eq(choreCompletions.status, "approved")
      ),
    });
    const todayCount = todayCompletions.filter(
      (c) => c.createdAt.startsWith(today)
    ).length;

    // Calculate XP
    const xpResult = calculateChoreXp({
      basePoints: completion.chore.points,
      rarity: completion.chore.rarity,
      className: character.className,
      zone: completion.chore.zone,
      consecutiveToday: todayCount + 1,
      bonusPoints: data.bonusPoints,
      hasDoubleXp: false, // TODO: check active buffs
    });

    const goldReward = choreGoldReward(xpResult.totalXp);

    // Update completion
    await db
      .update(choreCompletions)
      .set({
        approvedById: data.approvedById,
        bonusPoints: data.bonusPoints,
        comboMultiplier: todayCount + 1,
        status: "approved",
      })
      .where(eq(choreCompletions.id, data.completionId));

    // Update chore status
    await db.update(chores).set({ status: "approved" }).where(eq(chores.id, completion.choreId));

    // Update character XP and gold
    const newTotalXp = character.totalXp + xpResult.totalXp;
    const newGold = character.gold + goldReward;
    const { levelFromTotalXp } = await import("../lib/xp-engine");
    const newLevel = levelFromTotalXp(newTotalXp);

    await db
      .update(characters)
      .set({
        totalXp: newTotalXp,
        xp: newTotalXp,
        level: newLevel,
        gold: newGold,
      })
      .where(eq(characters.id, character.id));

    // Update streak
    const streak = completion.completedBy.streak;
    if (streak) {
      const lastDate = streak.lastCompletedAt?.split("T")[0];
      const yesterday = new Date(Date.now() - 86400000).toISOString().split("T")[0];
      let newStreak = streak.currentStreak;

      if (lastDate === yesterday || lastDate === today) {
        newStreak = lastDate === today ? streak.currentStreak : streak.currentStreak + 1;
      } else if (streak.streakShieldActive) {
        newStreak = streak.currentStreak;
        await db.update(streaks).set({ streakShieldActive: false }).where(eq(streaks.userId, completion.completedById));
      } else {
        newStreak = 1;
      }

      await db
        .update(streaks)
        .set({
          currentStreak: newStreak,
          longestStreak: Math.max(newStreak, streak.longestStreak),
          lastCompletedAt: new Date().toISOString(),
        })
        .where(eq(streaks.userId, completion.completedById));
    }

    // Deal damage to active boss
    const activeBoss = await db.query.bossBattles.findFirst({
      where: and(
        eq(bossBattles.familyId, completion.chore.familyId),
        eq(bossBattles.status, "active")
      ),
    });

    let bossDamage = 0;
    if (activeBoss) {
      bossDamage = xpResult.totalXp; // Damage = XP earned
      const newHp = Math.max(0, activeBoss.currentHp - bossDamage);

      await db
        .update(bossBattles)
        .set({
          currentHp: newHp,
          status: newHp <= 0 ? "defeated" : "active",
        })
        .where(eq(bossBattles.id, activeBoss.id));

      await db.insert(bossDamageLog).values({
        bossBattleId: activeBoss.id,
        userId: completion.completedById,
        choreCompletionId: data.completionId,
        damageDealt: bossDamage,
      });
    }

    // Update guild XP
    const guildXp = guildXpFromMember(xpResult.totalXp);
    await db
      .update(families)
      .set({ guildXp: sql`${families.guildXp} + ${guildXp}` })
      .where(eq(families.id, completion.chore.familyId));

    // Log activity
    await db.insert(activityFeed).values({
      familyId: completion.chore.familyId,
      userId: completion.completedById,
      eventType: "chore_approved",
      eventData: JSON.stringify({
        choreTitle: completion.chore.title,
        xpGained: xpResult.totalXp,
        goldGained: goldReward,
        leveledUp: newLevel > character.level,
        newLevel,
        bossDamage,
      }),
    });

    return {
      xpGained: xpResult.totalXp,
      goldGained: goldReward,
      leveledUp: newLevel > character.level,
      newLevel,
      bossDamage,
      breakdown: xpResult.breakdown,
    };
  });
