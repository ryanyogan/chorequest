import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { bossBattles, bossDamageLog, activityFeed } from "~/db/schema";
import { eq, and, desc } from "drizzle-orm";
import { BOSS_TEMPLATES } from "../lib/loot-tables";

export const getActiveBoss = createServerFn({ method: "GET" })
  .validator((data: { familyId: number }) => data)
  .handler(async ({ data }) => {
    const boss = await db.query.bossBattles.findFirst({
      where: and(
        eq(bossBattles.familyId, data.familyId),
        eq(bossBattles.status, "active")
      ),
    });

    if (!boss) return null;

    // Get damage log
    const damageLog = await db.query.bossDamageLog.findMany({
      where: eq(bossDamageLog.bossBattleId, boss.id),
      orderBy: [desc(bossDamageLog.createdAt)],
      limit: 20,
    });

    // Aggregate damage by user
    const allDamage = await db.query.bossDamageLog.findMany({
      where: eq(bossDamageLog.bossBattleId, boss.id),
    });

    const damageByUser: Record<number, number> = {};
    for (const entry of allDamage) {
      damageByUser[entry.userId] = (damageByUser[entry.userId] || 0) + entry.damageDealt;
    }

    return {
      ...boss,
      recentDamage: damageLog,
      damageByUser,
      hpPercentage: Math.max(0, Math.floor((boss.currentHp / boss.maxHp) * 100)),
    };
  });

export const spawnBoss = createServerFn({ method: "POST" })
  .validator((data: { familyId: number; createdById: number }) => data)
  .handler(async ({ data }) => {
    // Check if there's already an active boss
    const existing = await db.query.bossBattles.findFirst({
      where: and(
        eq(bossBattles.familyId, data.familyId),
        eq(bossBattles.status, "active")
      ),
    });
    if (existing) throw new Error("A boss is already active!");

    // Pick a random boss template
    const template = BOSS_TEMPLATES[Math.floor(Math.random() * BOSS_TEMPLATES.length)];

    const endsAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString(); // 1 week

    const [boss] = await db
      .insert(bossBattles)
      .values({
        familyId: data.familyId,
        bossName: template.name,
        bossEmoji: template.emoji,
        maxHp: template.maxHp,
        currentHp: template.maxHp,
        rewardGold: template.rewardGold,
        rewardXp: template.rewardXp,
        endsAt,
      })
      .returning();

    await db.insert(activityFeed).values({
      familyId: data.familyId,
      userId: data.createdById,
      eventType: "boss_spawned",
      eventData: JSON.stringify({ bossName: template.name, bossEmoji: template.emoji, maxHp: template.maxHp }),
    });

    return boss;
  });

export const getBossHistory = createServerFn({ method: "GET" })
  .validator((data: { familyId: number }) => data)
  .handler(async ({ data }) => {
    return db.query.bossBattles.findMany({
      where: eq(bossBattles.familyId, data.familyId),
      orderBy: [desc(bossBattles.startsAt)],
      limit: 10,
    });
  });
