import { sqliteTable, text, integer } from "drizzle-orm/sqlite-core";
import { relations } from "drizzle-orm";

// ============================================
// CORE TABLES
// ============================================

export const users = sqliteTable("users", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  email: text("email").notNull().unique(),
  passwordHash: text("password_hash").notNull(),
  name: text("name").notNull(),
  role: text("role", { enum: ["parent", "kid"] }).notNull().default("kid"),
  familyId: integer("family_id").references(() => families.id),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const families = sqliteTable("families", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  name: text("name").notNull(),
  joinCode: text("join_code").notNull().unique(),
  guildLevel: integer("guild_level").notNull().default(1),
  guildXp: integer("guild_xp").notNull().default(0),
  guildBanner: text("guild_banner").notNull().default("shield"),
  createdById: integer("created_by_id").references(() => users.id),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const sessions = sqliteTable("sessions", {
  id: text("id").primaryKey(),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  expiresAt: text("expires_at").notNull(),
});

// ============================================
// CHARACTER SYSTEM
// ============================================

export const characters = sqliteTable("characters", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  name: text("name").notNull(),
  className: text("class_name", {
    enum: ["warrior", "wizard", "ranger", "healer"],
  }).notNull(),
  level: integer("level").notNull().default(1),
  xp: integer("xp").notNull().default(0),
  totalXp: integer("total_xp").notNull().default(0),
  gold: integer("gold").notNull().default(50),
  avatarConfig: text("avatar_config").notNull().default("{}"),
  equippedItems: text("equipped_items").notNull().default("{}"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const skillUnlocks = sqliteTable("skill_unlocks", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  characterId: integer("character_id")
    .notNull()
    .references(() => characters.id),
  skillId: text("skill_id").notNull(),
  unlockedAt: text("unlocked_at").notNull().default("(datetime('now'))"),
});

// ============================================
// CHORE / QUEST SYSTEM
// ============================================

export const chores = sqliteTable("chores", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  familyId: integer("family_id")
    .notNull()
    .references(() => families.id),
  title: text("title").notNull(),
  description: text("description"),
  emoji: text("emoji").notNull().default("sparkles"),
  points: integer("points").notNull().default(10),
  rarity: text("rarity", {
    enum: ["common", "rare", "epic", "legendary"],
  })
    .notNull()
    .default("common"),
  zone: text("zone", {
    enum: ["kitchen", "bathroom", "bedroom", "outdoor", "general"],
  })
    .notNull()
    .default("general"),
  recurring: text("recurring", { enum: ["none", "daily", "weekly"] })
    .notNull()
    .default("none"),
  dueDate: text("due_date"),
  createdById: integer("created_by_id")
    .notNull()
    .references(() => users.id),
  assignedToId: integer("assigned_to_id").references(() => users.id),
  status: text("status", {
    enum: ["available", "assigned", "submitted", "approved", "rejected"],
  })
    .notNull()
    .default("available"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const choreCompletions = sqliteTable("chore_completions", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  choreId: integer("chore_id")
    .notNull()
    .references(() => chores.id),
  completedById: integer("completed_by_id")
    .notNull()
    .references(() => users.id),
  approvedById: integer("approved_by_id").references(() => users.id),
  bonusPoints: integer("bonus_points").notNull().default(0),
  comboMultiplier: integer("combo_multiplier").notNull().default(1),
  status: text("status", {
    enum: ["pending", "approved", "rejected"],
  })
    .notNull()
    .default("pending"),
  photoUrl: text("photo_url"),
  notes: text("notes"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

// ============================================
// REWARDS & LOOT
// ============================================

export const rewards = sqliteTable("rewards", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  familyId: integer("family_id")
    .notNull()
    .references(() => families.id),
  title: text("title").notNull(),
  description: text("description"),
  emoji: text("emoji").notNull().default("gift"),
  pointCost: integer("point_cost").notNull(),
  rewardType: text("reward_type", { enum: ["instant", "timed"] })
    .notNull()
    .default("instant"),
  durationMinutes: integer("duration_minutes"),
  createdById: integer("created_by_id")
    .notNull()
    .references(() => users.id),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const rewardClaims = sqliteTable("reward_claims", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  rewardId: integer("reward_id")
    .notNull()
    .references(() => rewards.id),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  status: text("status", {
    enum: ["pending", "approved", "in_wallet", "active", "spent", "rejected"],
  })
    .notNull()
    .default("pending"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const shopItems = sqliteTable("shop_items", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  name: text("name").notNull(),
  description: text("description"),
  category: text("category", {
    enum: ["hat", "border", "background", "title", "particle", "pet_food"],
  }).notNull(),
  rarity: text("rarity", {
    enum: ["common", "rare", "epic", "legendary"],
  })
    .notNull()
    .default("common"),
  cost: integer("cost").notNull(),
  imageKey: text("image_key").notNull(),
  unlockLevel: integer("unlock_level").notNull().default(1),
});

export const inventoryItems = sqliteTable("inventory_items", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  characterId: integer("character_id")
    .notNull()
    .references(() => characters.id),
  shopItemId: integer("shop_item_id")
    .notNull()
    .references(() => shopItems.id),
  equipped: integer("equipped", { mode: "boolean" }).notNull().default(false),
  acquiredAt: text("acquired_at").notNull().default("(datetime('now'))"),
});

// ============================================
// ACHIEVEMENTS
// ============================================

export const achievementDefs = sqliteTable("achievement_defs", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  key: text("key").notNull().unique(),
  name: text("name").notNull(),
  description: text("description").notNull(),
  emoji: text("emoji").notNull(),
  category: text("category", {
    enum: ["chores", "social", "streaks", "combat", "collection", "leveling"],
  }).notNull(),
  tier: text("tier", { enum: ["bronze", "silver", "gold"] })
    .notNull()
    .default("bronze"),
  conditionType: text("condition_type").notNull(),
  conditionValue: integer("condition_value").notNull(),
});

export const userAchievements = sqliteTable("user_achievements", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  achievementDefId: integer("achievement_def_id")
    .notNull()
    .references(() => achievementDefs.id),
  unlockedAt: text("unlocked_at").notNull().default("(datetime('now'))"),
  notified: integer("notified", { mode: "boolean" }).notNull().default(false),
});

// ============================================
// BOSS BATTLES
// ============================================

export const bossBattles = sqliteTable("boss_battles", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  familyId: integer("family_id")
    .notNull()
    .references(() => families.id),
  bossName: text("boss_name").notNull(),
  bossEmoji: text("boss_emoji").notNull().default("dragon"),
  maxHp: integer("max_hp").notNull(),
  currentHp: integer("current_hp").notNull(),
  rewardGold: integer("reward_gold").notNull().default(100),
  rewardXp: integer("reward_xp").notNull().default(200),
  status: text("status", {
    enum: ["active", "defeated", "expired"],
  })
    .notNull()
    .default("active"),
  startsAt: text("starts_at").notNull().default("(datetime('now'))"),
  endsAt: text("ends_at").notNull(),
});

export const bossDamageLog = sqliteTable("boss_damage_log", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  bossBattleId: integer("boss_battle_id")
    .notNull()
    .references(() => bossBattles.id),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  choreCompletionId: integer("chore_completion_id").references(
    () => choreCompletions.id
  ),
  damageDealt: integer("damage_dealt").notNull(),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

// ============================================
// PETS
// ============================================

export const pets = sqliteTable("pets", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  characterId: integer("character_id")
    .notNull()
    .references(() => characters.id),
  name: text("name").notNull(),
  species: text("species", {
    enum: ["dragon", "phoenix", "unicorn", "wolf", "owl", "cat"],
  }).notNull(),
  stage: text("stage", { enum: ["egg", "baby", "teen", "adult"] })
    .notNull()
    .default("egg"),
  happiness: integer("happiness").notNull().default(100),
  hunger: integer("hunger").notNull().default(100),
  xp: integer("xp").notNull().default(0),
  lastFedAt: text("last_fed_at").notNull().default("(datetime('now'))"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

// ============================================
// DAILY SPIN & STREAKS
// ============================================

export const dailySpins = sqliteTable("daily_spins", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  resultType: text("result_type", {
    enum: ["xp_bonus", "gold_bonus", "double_xp", "mystery_chore", "streak_shield", "loot_box"],
  }).notNull(),
  resultValue: integer("result_value").notNull(),
  spunAt: text("spun_at").notNull().default("(datetime('now'))"),
});

export const streaks = sqliteTable("streaks", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id)
    .unique(),
  currentStreak: integer("current_streak").notNull().default(0),
  longestStreak: integer("longest_streak").notNull().default(0),
  lastCompletedAt: text("last_completed_at"),
  streakShieldActive: integer("streak_shield_active", { mode: "boolean" })
    .notNull()
    .default(false),
});

// ============================================
// ACTIVITY & QUESTS
// ============================================

export const activityFeed = sqliteTable("activity_feed", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  familyId: integer("family_id")
    .notNull()
    .references(() => families.id),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  eventType: text("event_type").notNull(),
  eventData: text("event_data").notNull().default("{}"),
  createdAt: text("created_at").notNull().default("(datetime('now'))"),
});

export const dailyQuests = sqliteTable("daily_quests", {
  id: integer("id").primaryKey({ autoIncrement: true }),
  userId: integer("user_id")
    .notNull()
    .references(() => users.id),
  questType: text("quest_type").notNull(),
  description: text("description").notNull(),
  targetValue: integer("target_value").notNull(),
  currentValue: integer("current_value").notNull().default(0),
  rewardXp: integer("reward_xp").notNull().default(25),
  rewardGold: integer("reward_gold").notNull().default(10),
  date: text("date").notNull(),
  completed: integer("completed", { mode: "boolean" }).notNull().default(false),
});

// ============================================
// RELATIONS
// ============================================

export const usersRelations = relations(users, ({ one, many }) => ({
  family: one(families, { fields: [users.familyId], references: [families.id] }),
  character: one(characters, { fields: [users.id], references: [characters.userId] }),
  streak: one(streaks, { fields: [users.id], references: [streaks.userId] }),
  achievements: many(userAchievements),
}));

export const familiesRelations = relations(families, ({ many }) => ({
  members: many(users),
  chores: many(chores),
  rewards: many(rewards),
  bossBattles: many(bossBattles),
  activityFeed: many(activityFeed),
}));

export const charactersRelations = relations(characters, ({ one, many }) => ({
  user: one(users, { fields: [characters.userId], references: [users.id] }),
  pet: one(pets, { fields: [characters.id], references: [pets.characterId] }),
  inventory: many(inventoryItems),
  skills: many(skillUnlocks),
}));

export const choresRelations = relations(chores, ({ one, many }) => ({
  family: one(families, { fields: [chores.familyId], references: [families.id] }),
  createdBy: one(users, { fields: [chores.createdById], references: [users.id] }),
  assignedTo: one(users, { fields: [chores.assignedToId], references: [users.id] }),
  completions: many(choreCompletions),
}));

export const choreCompletionsRelations = relations(choreCompletions, ({ one }) => ({
  chore: one(chores, { fields: [choreCompletions.choreId], references: [chores.id] }),
  completedBy: one(users, { fields: [choreCompletions.completedById], references: [users.id] }),
  approvedBy: one(users, { fields: [choreCompletions.approvedById], references: [users.id] }),
}));
