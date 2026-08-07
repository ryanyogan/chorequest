// Loot tables for the spin wheel and boss rewards
export interface LootDrop {
  type: "xp_bonus" | "gold_bonus" | "double_xp" | "mystery_chore" | "streak_shield" | "loot_box";
  label: string;
  description: string;
  emoji: string;
  color: string;
  weight: number; // Higher = more common
  minValue: number;
  maxValue: number;
}

export const SPIN_WHEEL_LOOT: LootDrop[] = [
  { type: "xp_bonus", label: "XP Burst", description: "Instant XP boost!", emoji: "star2", color: "#FFD700", weight: 30, minValue: 10, maxValue: 50 },
  { type: "gold_bonus", label: "Gold Rush", description: "Free gold!", emoji: "coin", color: "#FFA500", weight: 25, minValue: 5, maxValue: 30 },
  { type: "double_xp", label: "Double XP", description: "Next chore gives 2x XP!", emoji: "zap", color: "#9B59B6", weight: 15, minValue: 1, maxValue: 1 },
  { type: "mystery_chore", label: "Mystery Quest", description: "A bonus quest appears!", emoji: "question", color: "#3498DB", weight: 10, minValue: 1, maxValue: 1 },
  { type: "streak_shield", label: "Streak Shield", description: "Protects your streak for 1 day!", emoji: "shield", color: "#2ECC71", weight: 12, minValue: 1, maxValue: 1 },
  { type: "loot_box", label: "Loot Box!", description: "Open for a random cosmetic!", emoji: "gift", color: "#E74C3C", weight: 8, minValue: 1, maxValue: 1 },
];

export function rollSpinWheel(): LootDrop & { value: number } {
  const totalWeight = SPIN_WHEEL_LOOT.reduce((sum, item) => sum + item.weight, 0);
  let roll = Math.random() * totalWeight;

  for (const item of SPIN_WHEEL_LOOT) {
    roll -= item.weight;
    if (roll <= 0) {
      const value = item.minValue + Math.floor(Math.random() * (item.maxValue - item.minValue + 1));
      return { ...item, value };
    }
  }

  // Fallback
  const fallback = SPIN_WHEEL_LOOT[0];
  return { ...fallback, value: fallback.minValue };
}

// Boss loot drops
export interface BossLoot {
  name: string;
  emoji: string;
  xpReward: number;
  goldReward: number;
}

export const BOSS_TEMPLATES = [
  { name: "Dust Dragon", emoji: "dragon", maxHp: 500, rewardGold: 100, rewardXp: 200, description: "A fearsome dragon made of dust bunnies!" },
  { name: "Laundry Golem", emoji: "troll", maxHp: 400, rewardGold: 80, rewardXp: 150, description: "A towering monster of unsorted clothes!" },
  { name: "Dish Kraken", emoji: "octopus", maxHp: 600, rewardGold: 120, rewardXp: 250, description: "Tentacles of dirty dishes reach from the sink!" },
  { name: "Trash Titan", emoji: "ogre", maxHp: 700, rewardGold: 150, rewardXp: 300, description: "The mighty Trash Titan blocks the kitchen!" },
  { name: "Clutter Witch", emoji: "mage", maxHp: 350, rewardGold: 70, rewardXp: 130, description: "She casts spells of chaos across the bedroom!" },
  { name: "Grime Goblin", emoji: "goblin", maxHp: 300, rewardGold: 60, rewardXp: 100, description: "Sneaky goblins spread grime in the bathroom!" },
  { name: "Weed Wyrm", emoji: "snake", maxHp: 550, rewardGold: 110, rewardXp: 220, description: "A serpent of weeds terrorizes the garden!" },
  { name: "Cobweb King", emoji: "spider", maxHp: 450, rewardGold: 90, rewardXp: 180, description: "The Cobweb King spins webs in every corner!" },
];

// Shop item catalog
export interface ShopItemDef {
  name: string;
  description: string;
  category: "hat" | "border" | "background" | "title" | "particle" | "pet_food";
  rarity: "common" | "rare" | "epic" | "legendary";
  cost: number;
  imageKey: string;
  unlockLevel: number;
}

export const SHOP_CATALOG: ShopItemDef[] = [
  // Hats
  { name: "Adventurer's Cap", description: "A simple cap for the starting hero", category: "hat", rarity: "common", cost: 25, imageKey: "hat_adventurer", unlockLevel: 1 },
  { name: "Wizard Hat", description: "Pointy and full of magic", category: "hat", rarity: "rare", cost: 100, imageKey: "hat_wizard", unlockLevel: 5 },
  { name: "Crown of Flames", description: "A burning crown of pure dedication", category: "hat", rarity: "epic", cost: 300, imageKey: "hat_flame_crown", unlockLevel: 15 },
  { name: "Legendary Halo", description: "For the most dedicated questers", category: "hat", rarity: "legendary", cost: 1000, imageKey: "hat_halo", unlockLevel: 30 },
  { name: "Pirate Bandana", description: "Arr, time to swab the deck!", category: "hat", rarity: "common", cost: 30, imageKey: "hat_pirate", unlockLevel: 3 },
  { name: "Knight Helmet", description: "Protection for the bravest warriors", category: "hat", rarity: "rare", cost: 150, imageKey: "hat_knight", unlockLevel: 10 },

  // Borders
  { name: "Wooden Frame", description: "Simple but sturdy", category: "border", rarity: "common", cost: 15, imageKey: "border_wood", unlockLevel: 1 },
  { name: "Golden Frame", description: "Shiny and prestigious", category: "border", rarity: "rare", cost: 75, imageKey: "border_gold", unlockLevel: 5 },
  { name: "Dragon Scale Border", description: "Forged from dragon scales", category: "border", rarity: "epic", cost: 250, imageKey: "border_dragon", unlockLevel: 20 },
  { name: "Rainbow Aura", description: "A magical rainbow surrounds you", category: "border", rarity: "legendary", cost: 800, imageKey: "border_rainbow", unlockLevel: 25 },

  // Backgrounds
  { name: "Forest Glade", description: "A peaceful forest clearing", category: "background", rarity: "common", cost: 20, imageKey: "bg_forest", unlockLevel: 1 },
  { name: "Starry Night", description: "Under a blanket of stars", category: "background", rarity: "rare", cost: 80, imageKey: "bg_stars", unlockLevel: 8 },
  { name: "Volcanic Lair", description: "Hot and dangerous!", category: "background", rarity: "epic", cost: 200, imageKey: "bg_volcano", unlockLevel: 15 },
  { name: "Crystal Palace", description: "Shimmering crystalline halls", category: "background", rarity: "legendary", cost: 600, imageKey: "bg_crystal", unlockLevel: 30 },

  // Titles
  { name: "Apprentice", description: "Every legend starts here", category: "title", rarity: "common", cost: 10, imageKey: "title_apprentice", unlockLevel: 1 },
  { name: "Champion", description: "A proven champion of chores", category: "title", rarity: "rare", cost: 60, imageKey: "title_champion", unlockLevel: 10 },
  { name: "Legendary Hero", description: "Spoken of in tales", category: "title", rarity: "epic", cost: 200, imageKey: "title_legendary", unlockLevel: 20 },
  { name: "Chore God", description: "The ultimate title", category: "title", rarity: "legendary", cost: 500, imageKey: "title_god", unlockLevel: 40 },

  // Particle Effects
  { name: "Sparkle Trail", description: "Leave sparkles wherever you go", category: "particle", rarity: "rare", cost: 120, imageKey: "particle_sparkle", unlockLevel: 5 },
  { name: "Fire Trail", description: "Blaze a fiery path", category: "particle", rarity: "epic", cost: 350, imageKey: "particle_fire", unlockLevel: 15 },
  { name: "Rainbow Trail", description: "Spread joy with rainbows", category: "particle", rarity: "legendary", cost: 750, imageKey: "particle_rainbow", unlockLevel: 25 },

  // Pet Food
  { name: "Basic Pet Treat", description: "A yummy snack for your pet", category: "pet_food", rarity: "common", cost: 5, imageKey: "food_basic", unlockLevel: 1 },
  { name: "Gourmet Pet Meal", description: "A feast fit for a companion", category: "pet_food", rarity: "rare", cost: 20, imageKey: "food_gourmet", unlockLevel: 5 },
  { name: "Golden Apple", description: "Boosts pet happiness massively", category: "pet_food", rarity: "epic", cost: 50, imageKey: "food_golden", unlockLevel: 10 },
];

// Skill tree definitions
export interface SkillDef {
  id: string;
  name: string;
  description: string;
  emoji: string;
  levelRequired: number;
  parentSkillId: string | null;
  classRestriction: string | null;
  effect: { type: string; value: number };
}

export const SKILL_TREE: SkillDef[] = [
  // Universal skills (available to all classes)
  { id: "quick_hands", name: "Quick Hands", description: "+10% XP from all chores", emoji: "raised_hands", levelRequired: 3, parentSkillId: null, classRestriction: null, effect: { type: "xp_bonus_percent", value: 10 } },
  { id: "eagle_eye", name: "Eagle Eye", description: "See bonus quests on the map", emoji: "eagle", levelRequired: 5, parentSkillId: "quick_hands", classRestriction: null, effect: { type: "bonus_quests", value: 1 } },
  { id: "lucky_charm", name: "Lucky Charm", description: "+15% better spin wheel results", emoji: "four_leaf_clover", levelRequired: 8, parentSkillId: "eagle_eye", classRestriction: null, effect: { type: "spin_bonus", value: 15 } },
  { id: "gold_magnet", name: "Gold Magnet", description: "+20% gold from all sources", emoji: "magnet", levelRequired: 12, parentSkillId: "lucky_charm", classRestriction: null, effect: { type: "gold_bonus_percent", value: 20 } },

  // Warrior branch
  { id: "battle_cry", name: "Battle Cry", description: "+25% damage to bosses", emoji: "loudspeaker", levelRequired: 5, parentSkillId: null, classRestriction: "warrior", effect: { type: "boss_damage_percent", value: 25 } },
  { id: "iron_will", name: "Iron Will", description: "Streak shield lasts 2 days", emoji: "muscle", levelRequired: 10, parentSkillId: "battle_cry", classRestriction: "warrior", effect: { type: "streak_shield_days", value: 2 } },
  { id: "berserker", name: "Berserker", description: "Combo multiplier maxes at 4x", emoji: "rage", levelRequired: 15, parentSkillId: "iron_will", classRestriction: "warrior", effect: { type: "max_combo", value: 4 } },

  // Wizard branch
  { id: "arcane_study", name: "Arcane Study", description: "+30% XP from bedroom/study chores", emoji: "books", levelRequired: 5, parentSkillId: null, classRestriction: "wizard", effect: { type: "zone_xp_bedroom", value: 30 } },
  { id: "time_warp", name: "Time Warp", description: "Daily quests give 50% more rewards", emoji: "hourglass", levelRequired: 10, parentSkillId: "arcane_study", classRestriction: "wizard", effect: { type: "daily_quest_bonus", value: 50 } },
  { id: "archmage", name: "Archmage", description: "Unlock 2 extra daily quests", emoji: "crystal_ball", levelRequired: 15, parentSkillId: "time_warp", classRestriction: "wizard", effect: { type: "extra_daily_quests", value: 2 } },

  // Ranger branch
  { id: "pathfinder", name: "Pathfinder", description: "+30% XP from outdoor chores", emoji: "compass", levelRequired: 5, parentSkillId: null, classRestriction: "ranger", effect: { type: "zone_xp_outdoor", value: 30 } },
  { id: "tracker", name: "Tracker", description: "See hidden bonus zones on the map", emoji: "mag", levelRequired: 10, parentSkillId: "pathfinder", classRestriction: "ranger", effect: { type: "hidden_zones", value: 1 } },
  { id: "beast_master", name: "Beast Master", description: "Pet grows 50% faster", emoji: "paw_prints", levelRequired: 15, parentSkillId: "tracker", classRestriction: "ranger", effect: { type: "pet_growth_bonus", value: 50 } },

  // Healer branch
  { id: "gentle_touch", name: "Gentle Touch", description: "+30% XP from bathroom/kitchen chores", emoji: "palms_up_together", levelRequired: 5, parentSkillId: null, classRestriction: "healer", effect: { type: "zone_xp_bathroom", value: 30 } },
  { id: "restoration", name: "Restoration", description: "Streaks heal 1 day faster", emoji: "green_heart", levelRequired: 10, parentSkillId: "gentle_touch", classRestriction: "healer", effect: { type: "streak_recovery", value: 1 } },
  { id: "divine_blessing", name: "Divine Blessing", description: "+50% XP to all family members when you complete a chore", emoji: "pray", levelRequired: 15, parentSkillId: "restoration", classRestriction: "healer", effect: { type: "family_xp_bonus", value: 50 } },
];
