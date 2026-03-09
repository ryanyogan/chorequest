import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { dailySpins, characters, streaks } from "~/db/schema";
import { eq, and } from "drizzle-orm";
import { rollSpinWheel } from "../lib/loot-tables";

export const canSpin = createServerFn({ method: "GET" })
  .validator((data: { userId: number }) => data)
  .handler(async ({ data }) => {
    const today = new Date().toISOString().split("T")[0];
    const todaySpin = await db.query.dailySpins.findFirst({
      where: eq(dailySpins.userId, data.userId),
      orderBy: (spins, { desc }) => [desc(spins.spunAt)],
    });

    if (todaySpin && todaySpin.spunAt.startsWith(today)) {
      return { canSpin: false, lastResult: todaySpin };
    }
    return { canSpin: true, lastResult: null };
  });

export const spinWheel = createServerFn({ method: "POST" })
  .validator((data: { userId: number }) => data)
  .handler(async ({ data }) => {
    // Check if already spun today
    const today = new Date().toISOString().split("T")[0];
    const todaySpin = await db.query.dailySpins.findFirst({
      where: eq(dailySpins.userId, data.userId),
      orderBy: (spins, { desc }) => [desc(spins.spunAt)],
    });

    if (todaySpin && todaySpin.spunAt.startsWith(today)) {
      throw new Error("Already spun today!");
    }

    // Roll the wheel
    const result = rollSpinWheel();

    // Save spin result
    const [spin] = await db
      .insert(dailySpins)
      .values({
        userId: data.userId,
        resultType: result.type,
        resultValue: result.value,
      })
      .returning();

    // Apply immediate effects
    const character = await db.query.characters.findFirst({
      where: eq(characters.userId, data.userId),
    });

    if (character) {
      switch (result.type) {
        case "xp_bonus":
          await db
            .update(characters)
            .set({ totalXp: character.totalXp + result.value, xp: character.xp + result.value })
            .where(eq(characters.id, character.id));
          break;
        case "gold_bonus":
          await db
            .update(characters)
            .set({ gold: character.gold + result.value })
            .where(eq(characters.id, character.id));
          break;
        case "streak_shield":
          await db
            .update(streaks)
            .set({ streakShieldActive: true })
            .where(eq(streaks.userId, data.userId));
          break;
      }
    }

    return {
      ...result,
      spinId: spin.id,
    };
  });
