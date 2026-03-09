// Achievement definitions - 30+ achievements across categories
export interface AchievementDef {
  key: string;
  name: string;
  description: string;
  emoji: string;
  category: "chores" | "social" | "streaks" | "combat" | "collection" | "leveling";
  tier: "bronze" | "silver" | "gold";
  conditionType: string;
  conditionValue: number;
}

export const ACHIEVEMENTS: AchievementDef[] = [
  // === CHORE ACHIEVEMENTS ===
  { key: "first_quest", name: "First Quest", description: "Complete your very first chore", emoji: "star2", category: "chores", tier: "bronze", conditionType: "chores_completed", conditionValue: 1 },
  { key: "quest_rookie", name: "Quest Rookie", description: "Complete 10 chores", emoji: "sparkles", category: "chores", tier: "bronze", conditionType: "chores_completed", conditionValue: 10 },
  { key: "quest_veteran", name: "Quest Veteran", description: "Complete 50 chores", emoji: "fire", category: "chores", tier: "silver", conditionType: "chores_completed", conditionValue: 50 },
  { key: "quest_legend", name: "Quest Legend", description: "Complete 200 chores", emoji: "trophy", category: "chores", tier: "gold", conditionType: "chores_completed", conditionValue: 200 },
  { key: "speed_demon", name: "Speed Demon", description: "Complete 5 chores in one day", emoji: "zap", category: "chores", tier: "silver", conditionType: "chores_in_day", conditionValue: 5 },
  { key: "early_bird", name: "Early Bird", description: "Complete a chore before 9 AM", emoji: "sunrise", category: "chores", tier: "bronze", conditionType: "early_completion", conditionValue: 1 },
  { key: "night_owl", name: "Night Owl", description: "Complete a chore after 8 PM", emoji: "owl", category: "chores", tier: "bronze", conditionType: "late_completion", conditionValue: 1 },
  { key: "kitchen_king", name: "Kitchen King", description: "Complete 20 kitchen chores", emoji: "crown", category: "chores", tier: "silver", conditionType: "zone_kitchen", conditionValue: 20 },
  { key: "outdoor_explorer", name: "Outdoor Explorer", description: "Complete 15 outdoor chores", emoji: "deciduous_tree", category: "chores", tier: "silver", conditionType: "zone_outdoor", conditionValue: 15 },
  { key: "clean_machine", name: "Clean Machine", description: "Complete 20 bathroom chores", emoji: "bathtub", category: "chores", tier: "silver", conditionType: "zone_bathroom", conditionValue: 20 },

  // === STREAK ACHIEVEMENTS ===
  { key: "streak_starter", name: "Streak Starter", description: "Maintain a 3-day streak", emoji: "flame", category: "streaks", tier: "bronze", conditionType: "streak_days", conditionValue: 3 },
  { key: "streak_warrior", name: "Streak Warrior", description: "Maintain a 7-day streak", emoji: "crossed_swords", category: "streaks", tier: "silver", conditionType: "streak_days", conditionValue: 7 },
  { key: "streak_master", name: "Streak Master", description: "Maintain a 30-day streak", emoji: "gem", category: "streaks", tier: "gold", conditionType: "streak_days", conditionValue: 30 },
  { key: "unstoppable", name: "Unstoppable", description: "Maintain a 100-day streak", emoji: "rocket", category: "streaks", tier: "gold", conditionType: "streak_days", conditionValue: 100 },
  { key: "combo_starter", name: "Combo Starter", description: "Reach a 2x combo", emoji: "dizzy", category: "streaks", tier: "bronze", conditionType: "combo_reached", conditionValue: 2 },
  { key: "combo_king", name: "Combo King", description: "Reach maximum 3x combo", emoji: "boom", category: "streaks", tier: "gold", conditionType: "combo_reached", conditionValue: 3 },

  // === LEVELING ACHIEVEMENTS ===
  { key: "level_5", name: "Apprentice", description: "Reach Level 5", emoji: "muscle", category: "leveling", tier: "bronze", conditionType: "level_reached", conditionValue: 5 },
  { key: "level_10", name: "Journeyman", description: "Reach Level 10", emoji: "star", category: "leveling", tier: "silver", conditionType: "level_reached", conditionValue: 10 },
  { key: "level_25", name: "Master", description: "Reach Level 25", emoji: "medal_sports", category: "leveling", tier: "gold", conditionType: "level_reached", conditionValue: 25 },
  { key: "level_50", name: "Grand Master", description: "Reach Level 50", emoji: "crown", category: "leveling", tier: "gold", conditionType: "level_reached", conditionValue: 50 },
  { key: "xp_1000", name: "XP Hunter", description: "Earn 1,000 total XP", emoji: "chart_with_upwards_trend", category: "leveling", tier: "bronze", conditionType: "total_xp", conditionValue: 1000 },
  { key: "xp_10000", name: "XP Master", description: "Earn 10,000 total XP", emoji: "moneybag", category: "leveling", tier: "silver", conditionType: "total_xp", conditionValue: 10000 },

  // === COMBAT (BOSS) ACHIEVEMENTS ===
  { key: "first_blood", name: "First Blood", description: "Deal damage to a boss for the first time", emoji: "dagger", category: "combat", tier: "bronze", conditionType: "boss_hits", conditionValue: 1 },
  { key: "boss_slayer", name: "Boss Slayer", description: "Help defeat 3 bosses", emoji: "dragon_face", category: "combat", tier: "silver", conditionType: "bosses_defeated", conditionValue: 3 },
  { key: "legendary_hero", name: "Legendary Hero", description: "Help defeat 10 bosses", emoji: "superhero", category: "combat", tier: "gold", conditionType: "bosses_defeated", conditionValue: 10 },
  { key: "mvp", name: "MVP", description: "Deal the most damage in a boss battle", emoji: "first_place_medal", category: "combat", tier: "silver", conditionType: "boss_mvp", conditionValue: 1 },

  // === COLLECTION ACHIEVEMENTS ===
  { key: "first_purchase", name: "Window Shopper", description: "Buy your first shop item", emoji: "shopping_cart", category: "collection", tier: "bronze", conditionType: "items_purchased", conditionValue: 1 },
  { key: "collector", name: "Collector", description: "Own 10 different items", emoji: "package", category: "collection", tier: "silver", conditionType: "items_owned", conditionValue: 10 },
  { key: "treasure_hoarder", name: "Treasure Hoarder", description: "Accumulate 1,000 gold", emoji: "money_with_wings", category: "collection", tier: "silver", conditionType: "gold_accumulated", conditionValue: 1000 },
  { key: "pet_parent", name: "Pet Parent", description: "Hatch your first pet", emoji: "hatching_chick", category: "collection", tier: "bronze", conditionType: "pets_hatched", conditionValue: 1 },
  { key: "pet_master", name: "Pet Master", description: "Evolve a pet to adult stage", emoji: "dragon", category: "collection", tier: "gold", conditionType: "pets_adult", conditionValue: 1 },

  // === SOCIAL ACHIEVEMENTS ===
  { key: "team_player", name: "Team Player", description: "Contribute to a family quest", emoji: "handshake", category: "social", tier: "bronze", conditionType: "family_quests_contributed", conditionValue: 1 },
  { key: "generous_soul", name: "Generous Soul", description: "Gift an item to a sibling", emoji: "gift", category: "social", tier: "bronze", conditionType: "gifts_sent", conditionValue: 1 },
  { key: "wheel_spinner", name: "Wheel Spinner", description: "Spin the daily wheel 7 days in a row", emoji: "ferris_wheel", category: "social", tier: "silver", conditionType: "consecutive_spins", conditionValue: 7 },
];
