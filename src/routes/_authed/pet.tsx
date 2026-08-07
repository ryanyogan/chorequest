import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { getPet, adoptPet, feedPet } from "~/server/functions/pets";
import { PetDisplay } from "~/components/pet/PetDisplay";

const petSpecies = [
  { id: "dragon" as const, name: "Dragon", emoji: "\uD83D\uDC09", description: "Fierce and loyal" },
  { id: "phoenix" as const, name: "Phoenix", emoji: "\uD83E\uDDA5", description: "Rises from ashes" },
  { id: "unicorn" as const, name: "Unicorn", emoji: "\uD83E\uDD84", description: "Magical and pure" },
  { id: "wolf" as const, name: "Wolf", emoji: "\uD83D\uDC3A", description: "Pack-minded protector" },
  { id: "owl" as const, name: "Owl", emoji: "\uD83E\uDD89", description: "Wise and watchful" },
  { id: "cat" as const, name: "Cat", emoji: "\uD83D\uDC31", description: "Independent and crafty" },
];

export const Route = createFileRoute("/_authed/pet")({
  loader: async ({ context }) => {
    const character = context.user.character;
    if (!character) return { pet: null };
    const pet = await getPet({ data: { characterId: character.id } });
    return { pet };
  },
  component: PetPage,
});

function PetPage() {
  const { pet: initialPet } = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const character = user.character;
  const [pet, setPet] = useState(initialPet);
  const [adoptForm, setAdoptForm] = useState({ name: "", species: "" as any });

  if (!character) return <div className="text-center text-gray-500 py-20">Create a character first!</div>;

  const handleAdopt = async () => {
    if (!adoptForm.name || !adoptForm.species) return;
    const newPet = await adoptPet({
      data: { characterId: character.id, name: adoptForm.name, species: adoptForm.species },
    });
    setPet({ ...newPet, currentHunger: 100, currentHappiness: 100, xpToNextStage: 50 });
  };

  const handleFeed = async (quality: "basic" | "gourmet" | "golden") => {
    if (!pet) return;
    try {
      const result = await feedPet({
        data: { petId: pet.id, characterId: character.id, foodQuality: quality },
      });
      setPet({
        ...pet,
        hunger: result.newHunger,
        currentHunger: result.newHunger,
        happiness: result.newHappiness,
        currentHappiness: result.newHappiness,
        stage: result.newStage,
      });
    } catch (err: any) {
      alert(err.message || "Couldn't feed pet!");
    }
  };

  if (!pet) {
    return (
      <div className="space-y-6">
        <h1 className="text-2xl font-black text-white text-center">&#128062; Adopt a Pet!</h1>
        <p className="text-center text-gray-400">Choose a companion to join your adventures!</p>

        <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
          {petSpecies.map((species) => (
            <button
              key={species.id}
              onClick={() => setAdoptForm({ ...adoptForm, species: species.id })}
              className={`p-4 rounded-2xl border-2 text-center transition-all hover:scale-105 ${
                adoptForm.species === species.id
                  ? "border-amber-400 bg-amber-500/10 shadow-lg shadow-amber-400/20"
                  : "border-gray-700 bg-gray-800/50 hover:border-gray-600"
              }`}
            >
              <div className="text-4xl mb-2">{species.emoji}</div>
              <div className="text-sm font-bold text-white">{species.name}</div>
              <div className="text-[10px] text-gray-400">{species.description}</div>
            </button>
          ))}
        </div>

        {adoptForm.species && (
          <div className="text-center space-y-4">
            <input
              type="text"
              placeholder="Name your pet..."
              value={adoptForm.name}
              onChange={(e) => setAdoptForm({ ...adoptForm, name: e.target.value })}
              className="px-6 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white text-center font-bold"
              maxLength={15}
            />
            <div>
              <button
                onClick={handleAdopt}
                disabled={!adoptForm.name.trim()}
                className="px-8 py-3 rounded-xl bg-gradient-to-r from-pink-500 to-rose-600 text-white font-black text-lg disabled:opacity-50 hover:from-pink-400 hover:to-rose-500 transition-all shadow-lg"
              >
                &#128062; Adopt!
              </button>
            </div>
          </div>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-black text-white text-center">&#128062; My Pet</h1>
      <div className="bg-gray-900/60 backdrop-blur rounded-3xl border border-purple-500/20 p-6 shadow-xl">
        <PetDisplay
          name={pet.name}
          species={pet.species}
          stage={pet.stage}
          happiness={pet.currentHappiness}
          hunger={pet.currentHunger}
          xp={pet.xp}
          onFeed={handleFeed}
        />
      </div>
      <div className="text-center text-sm text-gray-400">
        {pet.xpToNextStage > 0
          ? `${pet.xpToNextStage} XP until next evolution!`
          : "Max stage reached! &#127881;"}
      </div>
    </div>
  );
}
