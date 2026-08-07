import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { SpinWheel } from "~/components/game-ui/SpinWheel";
import { canSpin, spinWheel } from "~/server/functions/spin-wheel";

export const Route = createFileRoute("/_authed/spin-wheel")({
  loader: async ({ context }) => {
    const result = await canSpin({ data: { userId: context.user.id } });
    return result;
  },
  component: SpinWheelPage,
});

function SpinWheelPage() {
  const initialData = Route.useLoaderData();
  const { user } = Route.useRouteContext();
  const [canSpinToday, setCanSpinToday] = useState(initialData.canSpin);
  const [lastResult, setLastResult] = useState(initialData.lastResult);

  const handleSpin = async () => {
    const result = await spinWheel({ data: { userId: user.id } });
    setCanSpinToday(false);
    setLastResult(result);
    return result;
  };

  return (
    <div className="space-y-6">
      <div className="text-center">
        <h1 className="text-2xl font-black text-white">&#127905; Daily Spin</h1>
        <p className="text-sm text-gray-400 mt-1">Spin once per day for bonus rewards!</p>
      </div>

      <div className="flex justify-center py-8">
        <SpinWheel onSpin={handleSpin} disabled={!canSpinToday} />
      </div>

      {lastResult && !canSpinToday && (
        <div className="text-center text-gray-400 text-sm">
          Today's spin: <span className="text-amber-400 font-bold">{(lastResult as any).resultType}</span>
          {" "}({(lastResult as any).resultValue})
        </div>
      )}
    </div>
  );
}
