// RPG-style XP curve: each level requires progressively more XP
// Level 1: 0 XP, Level 2: 100, Level 3: 225, Level 4: 375, etc.
// Formula: XP needed for level N = floor(100 * (N-1)^1.5)

export function xpForLevel(level: number): number {
  if (level <= 1) return 0;
  return Math.floor(100 * Math.pow(level - 1, 1.5));
}

export function xpToNextLevel(level: number): number {
  return xpForLevel(level + 1) - xpForLevel(level);
}

export function levelFromTotalXp(totalXp: number): number {
  let level = 1;
  while (xpForLevel(level + 1) <= totalXp) {
    level++;
  }
  return level;
}

export function xpProgress(totalXp: number): {
  level: number;
  currentXp: number;
  xpNeeded: number;
  percentage: number;
} {
  const level = levelFromTotalXp(totalXp);
  const xpForCurrent = xpForLevel(level);
  const xpForNext = xpForLevel(level + 1);
  const currentXp = totalXp - xpForCurrent;
  const xpNeeded = xpForNext - xpForCurrent;
  return {
    level,
    currentXp,
    xpNeeded,
    percentage: Math.min(100, Math.floor((currentXp / xpNeeded) * 100)),
  };
}

// Combo system: consecutive chores in the same day multiply XP
export function comboMultiplier(consecutiveToday: number): number {
  if (consecutiveToday <= 1) return 1;
  if (consecutiveToday === 2) return 1.5;
  if (consecutiveToday === 3) return 2;
  if (consecutiveToday === 4) return 2.5;
  return 3; // Max 3x combo
}

// Rarity XP multipliers
export function rarityMultiplier(rarity: string): number {
  switch (rarity) {
    case "common": return 1;
    case "rare": return 1.5;
    case "epic": return 2;
    case "legendary": return 3;
    default: return 1;
  }
}

// Class bonuses: each class gets +25% XP for certain zones
export function classZoneBonus(className: string, zone: string): number {
  const bonuses: Record<string, string[]> = {
    warrior: ["outdoor", "general"],   // Warriors love outdoor/tough work
    wizard: ["bedroom", "general"],    // Wizards organize their sanctum
    ranger: ["outdoor", "kitchen"],    // Rangers forage and explore
    healer: ["bathroom", "kitchen"],   // Healers keep things clean & healthy
  };
  const zones = bonuses[className] || [];
  return zones.includes(zone) ? 1.25 : 1;
}

// Calculate total XP earned from completing a chore
export function calculateChoreXp(params: {
  basePoints: number;
  rarity: string;
  className: string;
  zone: string;
  consecutiveToday: number;
  bonusPoints: number;
  hasDoubleXp: boolean;
}): { totalXp: number; breakdown: Record<string, number> } {
  const base = params.basePoints;
  const rarityMult = rarityMultiplier(params.rarity);
  const classMult = classZoneBonus(params.className, params.zone);
  const comboMult = comboMultiplier(params.consecutiveToday);
  const doubleXpMult = params.hasDoubleXp ? 2 : 1;
  const bonus = params.bonusPoints;

  const baseXp = Math.floor(base * rarityMult * classMult);
  const comboXp = Math.floor(baseXp * (comboMult - 1));
  const totalBeforeDouble = baseXp + comboXp + bonus;
  const totalXp = Math.floor(totalBeforeDouble * doubleXpMult);

  return {
    totalXp,
    breakdown: {
      base: baseXp,
      combo: comboXp,
      bonus,
      doubleXp: params.hasDoubleXp ? totalBeforeDouble : 0,
    },
  };
}

// Gold earned from chores (simpler: roughly 1 gold per 5 XP)
export function choreGoldReward(xpEarned: number): number {
  return Math.max(1, Math.floor(xpEarned / 5));
}

// Guild XP: family earns guild XP equal to 10% of member XP
export function guildXpFromMember(memberXp: number): number {
  return Math.max(1, Math.floor(memberXp * 0.1));
}

// Guild level: 500 XP per guild level
export function guildLevelFromXp(guildXp: number): number {
  return Math.max(1, Math.floor(guildXp / 500) + 1);
}
