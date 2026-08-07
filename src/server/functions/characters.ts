import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { characters, streaks, users } from "~/db/schema";
import { eq } from "drizzle-orm";
import { xpProgress, levelFromTotalXp } from "../lib/xp-engine";

export const createCharacter = createServerFn({ method: "POST" })
  .validator((data: { userId: number; name: string; className: "warrior" | "wizard" | "ranger" | "healer" }) => data)
  .handler(async ({ data }) => {
    // Check if user already has a character
    const existing = await db.query.characters.findFirst({
      where: eq(characters.userId, data.userId),
    });
    if (existing) throw new Error("Character already exists");

    const [character] = await db
      .insert(characters)
      .values({
        userId: data.userId,
        name: data.name,
        className: data.className,
      })
      .returning();

    // Create streak record
    await db.insert(streaks).values({ userId: data.userId });

    return character;
  });

export const getCharacter = createServerFn({ method: "GET" })
  .validator((data: { userId: number }) => data)
  .handler(async ({ data }) => {
    const character = await db.query.characters.findFirst({
      where: eq(characters.userId, data.userId),
      with: { pet: true, inventory: true, skills: true },
    });

    if (!character) return null;

    const progress = xpProgress(character.totalXp);
    return { ...character, progress };
  });

export const addXpToCharacter = createServerFn({ method: "POST" })
  .validator((data: { characterId: number; xp: number; gold: number }) => data)
  .handler(async ({ data }) => {
    const character = await db.query.characters.findFirst({
      where: eq(characters.id, data.characterId),
    });
    if (!character) throw new Error("Character not found");

    const oldLevel = character.level;
    const newTotalXp = character.totalXp + data.xp;
    const newLevel = levelFromTotalXp(newTotalXp);
    const newGold = character.gold + data.gold;

    await db
      .update(characters)
      .set({
        totalXp: newTotalXp,
        xp: newTotalXp,
        level: newLevel,
        gold: newGold,
      })
      .where(eq(characters.id, data.characterId));

    return {
      xpGained: data.xp,
      goldGained: data.gold,
      leveledUp: newLevel > oldLevel,
      newLevel,
      oldLevel,
      progress: xpProgress(newTotalXp),
    };
  });

export const getLeaderboard = createServerFn({ method: "GET" })
  .validator((data: { familyId: number }) => data)
  .handler(async ({ data }) => {
    const familyMembers = await db.query.users.findMany({
      where: eq(users.familyId, data.familyId),
      with: { character: true, streak: true },
    });

    return familyMembers
      .filter((m) => m.character)
      .map((m) => ({
        userId: m.id,
        name: m.name,
        role: m.role,
        characterName: m.character!.name,
        className: m.character!.className,
        level: m.character!.level,
        totalXp: m.character!.totalXp,
        gold: m.character!.gold,
        streak: m.streak?.currentStreak || 0,
      }))
      .sort((a, b) => b.totalXp - a.totalXp);
  });
