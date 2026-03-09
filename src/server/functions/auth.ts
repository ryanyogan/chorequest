import { createServerFn } from "@tanstack/react-start";
import { db } from "~/db";
import { users, sessions, families, characters, streaks } from "~/db/schema";
import { eq } from "drizzle-orm";
import { hashSync, compareSync } from "bcryptjs";
import { getCookie, setCookie, deleteCookie } from "vinxi/http";

function generateId(): string {
  return Math.random().toString(36).substring(2) + Date.now().toString(36);
}

function generateJoinCode(): string {
  return Math.random().toString(36).substring(2, 8).toUpperCase();
}

export const getSession = createServerFn({ method: "GET" }).handler(async () => {
  const sessionId = getCookie("session_id");
  if (!sessionId) return null;

  const session = await db.query.sessions.findFirst({
    where: eq(sessions.id, sessionId),
  });

  if (!session || new Date(session.expiresAt) < new Date()) {
    return null;
  }

  const user = await db.query.users.findFirst({
    where: eq(users.id, session.userId),
    with: { family: true, character: true, streak: true },
  });

  return user || null;
});

export const register = createServerFn({ method: "POST" })
  .validator((data: { email: string; password: string; name: string; role: "parent" | "kid"; familyAction: "create" | "join"; familyName?: string; joinCode?: string }) => data)
  .handler(async ({ data }) => {
    const existing = await db.query.users.findFirst({
      where: eq(users.email, data.email),
    });
    if (existing) throw new Error("Email already registered");

    const passwordHash = hashSync(data.password, 10);

    let familyId: number | undefined;

    if (data.familyAction === "create" && data.familyName) {
      const [family] = await db
        .insert(families)
        .values({
          name: data.familyName,
          joinCode: generateJoinCode(),
        })
        .returning();
      familyId = family.id;
    } else if (data.familyAction === "join" && data.joinCode) {
      const family = await db.query.families.findFirst({
        where: eq(families.joinCode, data.joinCode.toUpperCase()),
      });
      if (!family) throw new Error("Invalid join code");
      familyId = family.id;
    }

    const [user] = await db
      .insert(users)
      .values({
        email: data.email,
        passwordHash,
        name: data.name,
        role: data.role,
        familyId,
      })
      .returning();

    // Update family createdById if creating
    if (data.familyAction === "create" && familyId) {
      await db.update(families).set({ createdById: user.id }).where(eq(families.id, familyId));
    }

    // Create session
    const sessionId = generateId();
    const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString();
    await db.insert(sessions).values({ id: sessionId, userId: user.id, expiresAt });
    setCookie("session_id", sessionId, { httpOnly: true, path: "/", maxAge: 30 * 24 * 60 * 60 });

    return { success: true, userId: user.id };
  });

export const login = createServerFn({ method: "POST" })
  .validator((data: { email: string; password: string }) => data)
  .handler(async ({ data }) => {
    const user = await db.query.users.findFirst({
      where: eq(users.email, data.email),
    });
    if (!user) throw new Error("Invalid credentials");
    if (!compareSync(data.password, user.passwordHash)) throw new Error("Invalid credentials");

    const sessionId = generateId();
    const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString();
    await db.insert(sessions).values({ id: sessionId, userId: user.id, expiresAt });
    setCookie("session_id", sessionId, { httpOnly: true, path: "/", maxAge: 30 * 24 * 60 * 60 });

    return { success: true, userId: user.id };
  });

export const logout = createServerFn({ method: "POST" }).handler(async () => {
  const sessionId = getCookie("session_id");
  if (sessionId) {
    await db.delete(sessions).where(eq(sessions.id, sessionId));
    deleteCookie("session_id");
  }
  return { success: true };
});
