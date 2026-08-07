import Database from "better-sqlite3";
import { drizzle } from "drizzle-orm/better-sqlite3";
import * as schema from "./schema";
import { migrate } from "drizzle-orm/better-sqlite3/migrator";
import path from "path";

const sqlite = new Database("chorequest.db");
sqlite.pragma("journal_mode = WAL");
sqlite.pragma("foreign_keys = ON");

export const db = drizzle(sqlite, { schema });

// Run migrations on startup
try {
  migrate(db, { migrationsFolder: path.resolve("drizzle") });
} catch (e) {
  // Migrations folder may not exist yet
  console.log("Migrations not yet generated - run `npx drizzle-kit generate` first");
}

export type Database = typeof db;
