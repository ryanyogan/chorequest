import { createFileRoute } from "@tanstack/react-router";
import { logout } from "~/server/functions/auth";
import { useNavigate } from "@tanstack/react-router";

export const Route = createFileRoute("/_authed/settings")({
  component: SettingsPage,
});

function SettingsPage() {
  const { user } = Route.useRouteContext();
  const navigate = useNavigate();

  const handleLogout = async () => {
    await logout();
    navigate({ to: "/" });
  };

  return (
    <div className="space-y-6 max-w-md mx-auto">
      <h1 className="text-2xl font-black text-white">&#9881;&#65039; Settings</h1>

      <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6 shadow-xl space-y-4">
        <div>
          <label className="text-xs text-gray-400">Name</label>
          <p className="text-white font-bold">{user.name}</p>
        </div>
        <div>
          <label className="text-xs text-gray-400">Email</label>
          <p className="text-white font-bold">{user.email}</p>
        </div>
        <div>
          <label className="text-xs text-gray-400">Role</label>
          <p className="text-white font-bold capitalize">{user.role}</p>
        </div>
        {user.family && (
          <div>
            <label className="text-xs text-gray-400">Guild</label>
            <p className="text-white font-bold">{user.family.name}</p>
            <p className="text-xs text-amber-400 font-mono">Code: {user.family.joinCode}</p>
          </div>
        )}
      </div>

      <button
        onClick={handleLogout}
        className="w-full py-3 rounded-xl bg-red-500/20 border border-red-500/30 text-red-400 font-bold hover:bg-red-500/30 transition-colors"
      >
        Logout
      </button>
    </div>
  );
}
