import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { ShopItem } from "~/components/shop/ShopItem";
import { SHOP_CATALOG } from "~/server/lib/loot-tables";

export const Route = createFileRoute("/_authed/shop")({
  component: ShopPage,
});

function ShopPage() {
  const { user } = Route.useRouteContext();
  const character = user.character;
  const [category, setCategory] = useState("all");
  const [ownedItems, setOwnedItems] = useState<Set<string>>(new Set());

  if (!character) return <div className="text-center text-gray-500 py-20">Create a character first!</div>;

  const categories = ["all", "hat", "border", "background", "title", "particle", "pet_food"];
  const filtered = category === "all" ? SHOP_CATALOG : SHOP_CATALOG.filter((i) => i.category === category);

  const handleBuy = (item: typeof SHOP_CATALOG[number]) => {
    // In a real app, this would call a server function
    setOwnedItems((prev) => new Set([...prev, item.imageKey]));
  };

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-black text-white">&#128722; Shop</h1>
        <div className="flex items-center gap-1 bg-amber-500/10 px-4 py-2 rounded-full border border-amber-500/30">
          <span className="text-amber-400">&#129689;</span>
          <span className="font-bold text-amber-400">{character.gold}</span>
        </div>
      </div>

      {/* Category filter */}
      <div className="flex gap-2 overflow-x-auto pb-2">
        {categories.map((cat) => (
          <button key={cat} onClick={() => setCategory(cat)}
            className={`px-4 py-1.5 rounded-xl text-sm font-bold capitalize whitespace-nowrap transition-all ${
              category === cat ? "bg-purple-500 text-white" : "bg-gray-800 text-gray-400 hover:bg-gray-700"
            }`}>{cat === "pet_food" ? "Pet Food" : cat}</button>
        ))}
      </div>

      {/* Item grid */}
      <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
        {filtered.map((item, i) => (
          <ShopItem
            key={item.imageKey}
            {...item}
            characterLevel={character.level}
            characterGold={character.gold}
            owned={ownedItems.has(item.imageKey)}
            onBuy={() => handleBuy(item)}
            index={i}
          />
        ))}
      </div>
    </div>
  );
}
