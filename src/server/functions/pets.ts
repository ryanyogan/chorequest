import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { pets, characters } from "~/db/schema";
import { eq } from "drizzle-orm";

const PET_STAGES = ["egg", "baby", "teen", "adult"] as const;
const PET_XP_THRESHOLDS = { egg: 0, baby: 50, teen: 200, adult: 500 };

function stageFromXp(xp: number): typeof PET_STAGES[number] {
  if (xp >= PET_XP_THRESHOLDS.adult) return "adult";
  if (xp >= PET_XP_THRESHOLDS.teen) return "teen";
  if (xp >= PET_XP_THRESHOLDS.baby) return "baby";
  return "egg";
}

export const adoptPet = createServerFn({ method: "POST" })
  .validator((data: { characterId: number; name: string; species: "dragon" | "phoenix" | "unicorn" | "wolf" | "owl" | "cat" }) => data)
  .handler(async ({ data }) => {
    const existing = await db.query.pets.findFirst({
      where: eq(pets.characterId, data.characterId),
    });
    if (existing) throw new Error("You already have a pet!");

    const [pet] = await db
      .insert(pets)
      .values({
        characterId: data.characterId,
        name: data.name,
        species: data.species,
      })
      .returning();

    return pet;
  });

export const getPet = createServerFn({ method: "GET" })
  .validator((data: { characterId: number }) => data)
  .handler(async ({ data }) => {
    const pet = await db.query.pets.findFirst({
      where: eq(pets.characterId, data.characterId),
    });

    if (!pet) return null;

    // Calculate hunger decay (loses 1 hunger per hour since last fed)
    const hoursSinceLastFed = Math.floor(
      (Date.now() - new Date(pet.lastFedAt).getTime()) / (1000 * 60 * 60)
    );
    const currentHunger = Math.max(0, pet.hunger - hoursSinceLastFed);
    const currentHappiness = Math.max(0, currentHunger > 20 ? pet.happiness : pet.happiness - (20 - currentHunger));

    return {
      ...pet,
      currentHunger,
      currentHappiness,
      stage: stageFromXp(pet.xp),
      xpToNextStage: (() => {
        const currentStage = stageFromXp(pet.xp);
        const stageIndex = PET_STAGES.indexOf(currentStage);
        if (stageIndex >= PET_STAGES.length - 1) return 0;
        const nextStage = PET_STAGES[stageIndex + 1];
        return PET_XP_THRESHOLDS[nextStage] - pet.xp;
      })(),
    };
  });

export const feedPet = createServerFn({ method: "POST" })
  .validator((data: { petId: number; characterId: number; foodQuality: "basic" | "gourmet" | "golden" }) => data)
  .handler(async ({ data }) => {
    const pet = await db.query.pets.findFirst({ where: eq(pets.id, data.petId) });
    const character = await db.query.characters.findFirst({ where: eq(characters.id, data.characterId) });
    if (!pet || !character) throw new Error("Not found");

    const foodCosts = { basic: 5, gourmet: 20, golden: 50 };
    const hungerRestore = { basic: 30, gourmet: 60, golden: 100 };
    const happinessBoost = { basic: 5, gourmet: 15, golden: 30 };
    const xpGain = { basic: 5, gourmet: 15, golden: 30 };

    const cost = foodCosts[data.foodQuality];
    if (character.gold < cost) throw new Error("Not enough gold!");

    const newHunger = Math.min(100, pet.hunger + hungerRestore[data.foodQuality]);
    const newHappiness = Math.min(100, pet.happiness + happinessBoost[data.foodQuality]);
    const newXp = pet.xp + xpGain[data.foodQuality];
    const newStage = stageFromXp(newXp);
    const evolved = newStage !== pet.stage;

    await db
      .update(pets)
      .set({
        hunger: newHunger,
        happiness: newHappiness,
        xp: newXp,
        stage: newStage,
        lastFedAt: new Date().toISOString(),
      })
      .where(eq(pets.id, data.petId));

    await db
      .update(characters)
      .set({ gold: character.gold - cost })
      .where(eq(characters.id, data.characterId));

    return { fed: true, evolved, newStage, newHunger, newHappiness };
  });
