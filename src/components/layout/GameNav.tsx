import { Link, useLocation } from "@tanstack/react-router";

const navItems = [
  { path: "/dashboard", label: "Home", emoji: "\uD83C\uDFE0" },
  { path: "/quest-board", label: "Quests", emoji: "\uD83D\uDCDC" },
  { path: "/world-map", label: "Map", emoji: "\uD83D\uDDFA\uFE0F" },
  { path: "/boss-battle", label: "Boss", emoji: "\u2694\uFE0F" },
  { path: "/shop", label: "Shop", emoji: "\uD83D\uDED2" },
  { path: "/spin-wheel", label: "Spin", emoji: "\uD83C\uDFA1" },
  { path: "/achievements", label: "Badges", emoji: "\uD83C\uDFC6" },
  { path: "/pet", label: "Pet", emoji: "\uD83D\uDC3E" },
  { path: "/leaderboard", label: "Ranks", emoji: "\uD83D\uDCC8" },
  { path: "/settings", label: "Settings", emoji: "\u2699\uFE0F" },
];

const parentNavItems = [
  { path: "/parent", label: "Command", emoji: "\uD83D\uDCCA" },
  { path: "/quest-board", label: "Chores", emoji: "\uD83D\uDCDC" },
  { path: "/boss-battle", label: "Boss", emoji: "\u2694\uFE0F" },
  { path: "/leaderboard", label: "Ranks", emoji: "\uD83D\uDCC8" },
  { path: "/settings", label: "Settings", emoji: "\u2699\uFE0F" },
];

interface GameNavProps {
  role: "parent" | "kid";
}

export function GameNav({ role }: GameNavProps) {
  const location = useLocation();
  const items = role === "parent" ? parentNavItems : navItems;

  return (
    <>
      {/* Desktop sidebar */}
      <nav className="hidden md:flex fixed left-0 top-16 bottom-0 w-20 bg-gray-900/95 backdrop-blur border-r border-purple-500/20 flex-col items-center py-4 gap-2 z-30 overflow-y-auto">
        {items.map((item) => {
          const isActive = location.pathname === item.path;
          return (
            <Link
              key={item.path}
              to={item.path}
              className={`flex flex-col items-center gap-1 p-2 rounded-xl w-16 transition-all ${
                isActive
                  ? "bg-purple-500/20 text-purple-400 shadow-lg shadow-purple-500/10"
                  : "text-gray-400 hover:text-white hover:bg-gray-800"
              }`}
            >
              <span className="text-xl">{item.emoji}</span>
              <span className="text-[10px] font-bold">{item.label}</span>
            </Link>
          );
        })}
      </nav>

      {/* Mobile bottom nav - horizontally scrollable to show all items */}
      <nav className="md:hidden fixed bottom-0 left-0 right-0 bg-gray-900/95 backdrop-blur border-t border-purple-500/20 z-30 safe-area-bottom">
        <div className="flex items-center overflow-x-auto scrollbar-hide px-1 py-1 gap-1">
          {items.map((item) => {
            const isActive = location.pathname === item.path;
            return (
              <Link
                key={item.path}
                to={item.path}
                className={`flex flex-col items-center gap-0.5 p-1.5 rounded-xl min-w-[56px] flex-shrink-0 transition-all ${
                  isActive
                    ? "text-purple-400 bg-purple-500/15"
                    : "text-gray-500 active:text-gray-300"
                }`}
              >
                <span className="text-lg">{item.emoji}</span>
                <span className="text-[9px] font-bold">{item.label}</span>
              </Link>
            );
          })}
        </div>
      </nav>
    </>
  );
}
