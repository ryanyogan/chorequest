import { createFileRoute, Outlet, redirect, useNavigate } from "@tanstack/react-router";
import { getSession, logout } from "~/server/functions/auth";
import { getCharacter } from "~/server/functions/characters";
import { GameNav } from "~/components/layout/GameNav";
import { HUD } from "~/components/layout/HUD";
import { xpProgress } from "~/server/lib/xp-engine";

export const Route = createFileRoute("/_authed")({
  beforeLoad: async () => {
    const user = await getSession();
    if (!user) throw redirect({ to: "/" });
    return { user };
  },
  loader: async ({ context }) => {
    const character = context.user.character;
    const progress = character ? xpProgress(character.totalXp) : null;
    const streak = context.user.streak;
    return { user: context.user, character, progress, streak };
  },
  component: AuthedLayout,
});

function AuthedLayout() {
  const { user, character, progress, streak } = Route.useLoaderData();
  const navigate = useNavigate();

  const handleLogout = async () => {
    await logout();
    navigate({ to: "/" });
  };

  return (
    <div className="min-h-screen bg-gradient-to-b from-gray-950 via-gray-900 to-gray-950">
      {/* HUD - top bar with character stats */}
      {character && progress && (
        <HUD
          characterName={character.name}
          className={character.className}
          level={progress.level}
          currentXp={progress.currentXp}
          xpNeeded={progress.xpNeeded}
          percentage={progress.percentage}
          gold={character.gold}
          streak={streak?.currentStreak || 0}
          combo={0}
        />
      )}

      {/* Navigation */}
      <GameNav role={user.role} />

      {/* Main content area */}
      <main className="pt-16 md:pl-20 pb-20 md:pb-4">
        <div className="max-w-4xl mx-auto px-3 sm:px-4 py-4 sm:py-6">
          <Outlet />
        </div>
      </main>

      {/* Logout button */}
      <button
        onClick={handleLogout}
        className="fixed top-2 right-4 z-50 text-xs text-gray-500 hover:text-red-400 transition-colors"
      >
        Logout
      </button>
    </div>
  );
}
