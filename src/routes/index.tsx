import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useState, useRef } from "react";
import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { login, register, getSession } from "~/server/functions/auth";

export const Route = createFileRoute("/")({
  loader: async () => {
    const session = await getSession();
    return { user: session };
  },
  component: LandingPage,
});

function LandingPage() {
  const { user } = Route.useLoaderData();
  const navigate = useNavigate();
  const [mode, setMode] = useState<"landing" | "login" | "register">("landing");
  const [form, setForm] = useState({
    email: "",
    password: "",
    name: "",
    role: "kid" as "parent" | "kid",
    familyAction: "create" as "create" | "join",
    familyName: "",
    joinCode: "",
  });
  const [error, setError] = useState("");
  const heroRef = useRef<HTMLDivElement>(null);
  const titleRef = useRef<HTMLHeadingElement>(null);

  // If logged in, redirect
  if (user) {
    navigate({ to: user.character ? "/dashboard" : "/character" });
  }

  useGSAP(() => {
    const tl = gsap.timeline();
    tl.fromTo(titleRef.current, { y: -50, opacity: 0 }, { y: 0, opacity: 1, duration: 0.8, ease: "back.out(2)" });
    tl.fromTo(".hero-subtitle", { y: 20, opacity: 0 }, { y: 0, opacity: 1, duration: 0.5 }, "-=0.3");
    tl.fromTo(".hero-buttons", { y: 30, opacity: 0 }, { y: 0, opacity: 1, duration: 0.5 }, "-=0.2");
    tl.fromTo(".floating-emoji", { y: 20, opacity: 0 }, { y: 0, opacity: 1, stagger: 0.1, duration: 0.4, ease: "back.out(2)" }, "-=0.3");

    // Float the emojis
    gsap.to(".floating-emoji", { y: -15, duration: 2, ease: "sine.inOut", yoyo: true, repeat: -1, stagger: 0.3 });
  }, []);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    try {
      if (mode === "login") {
        await login({ data: { email: form.email, password: form.password } });
      } else {
        await register({ data: form });
      }
      navigate({ to: "/character" });
    } catch (err: any) {
      setError(err.message || "Something went wrong");
    }
  };

  if (mode !== "landing") {
    return (
      <div className="min-h-screen flex items-center justify-center p-4 bg-gradient-to-b from-indigo-950 via-purple-950 to-gray-950">
        <div className="w-full max-w-md">
          <div className="text-center mb-8">
            <h1 className="text-3xl font-black bg-gradient-to-r from-amber-400 to-orange-500 bg-clip-text text-transparent">
              {mode === "login" ? "Welcome Back, Hero!" : "Begin Your Quest!"}
            </h1>
          </div>

          <form onSubmit={handleSubmit} className="bg-gray-900/80 backdrop-blur rounded-3xl border border-purple-500/20 p-6 space-y-4 shadow-xl">
            {mode === "register" && (
              <>
                <input
                  type="text"
                  placeholder="Your Hero Name"
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                  className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white placeholder-gray-500 focus:border-purple-500 focus:outline-none"
                  required
                />

                <div className="flex gap-2">
                  <button type="button" onClick={() => setForm({ ...form, role: "kid" })}
                    className={`flex-1 py-2 rounded-xl font-bold text-sm ${form.role === "kid" ? "bg-purple-500 text-white" : "bg-gray-800 text-gray-400"}`}>
                    &#9876;&#65039; I'm a Kid
                  </button>
                  <button type="button" onClick={() => setForm({ ...form, role: "parent" })}
                    className={`flex-1 py-2 rounded-xl font-bold text-sm ${form.role === "parent" ? "bg-purple-500 text-white" : "bg-gray-800 text-gray-400"}`}>
                    &#128081; I'm a Parent
                  </button>
                </div>

                <div className="flex gap-2">
                  <button type="button" onClick={() => setForm({ ...form, familyAction: "create" })}
                    className={`flex-1 py-2 rounded-xl font-bold text-sm ${form.familyAction === "create" ? "bg-amber-500 text-white" : "bg-gray-800 text-gray-400"}`}>
                    Create Guild
                  </button>
                  <button type="button" onClick={() => setForm({ ...form, familyAction: "join" })}
                    className={`flex-1 py-2 rounded-xl font-bold text-sm ${form.familyAction === "join" ? "bg-amber-500 text-white" : "bg-gray-800 text-gray-400"}`}>
                    Join Guild
                  </button>
                </div>

                {form.familyAction === "create" && (
                  <input type="text" placeholder="Guild Name (e.g. The Smiths)" value={form.familyName}
                    onChange={(e) => setForm({ ...form, familyName: e.target.value })}
                    className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white placeholder-gray-500 focus:border-purple-500 focus:outline-none" required />
                )}
                {form.familyAction === "join" && (
                  <input type="text" placeholder="Guild Join Code" value={form.joinCode}
                    onChange={(e) => setForm({ ...form, joinCode: e.target.value })}
                    className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white placeholder-gray-500 focus:border-purple-500 focus:outline-none uppercase" required />
                )}
              </>
            )}

            <input type="email" placeholder="Email" value={form.email}
              onChange={(e) => setForm({ ...form, email: e.target.value })}
              className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white placeholder-gray-500 focus:border-purple-500 focus:outline-none" required />

            <input type="password" placeholder="Password" value={form.password}
              onChange={(e) => setForm({ ...form, password: e.target.value })}
              className="w-full px-4 py-3 rounded-xl bg-gray-800 border border-gray-700 text-white placeholder-gray-500 focus:border-purple-500 focus:outline-none" required />

            {error && <p className="text-red-400 text-sm text-center">{error}</p>}

            <button type="submit"
              className="w-full py-3 rounded-xl bg-gradient-to-r from-purple-500 to-indigo-600 text-white font-black text-lg hover:from-purple-400 hover:to-indigo-500 transform hover:scale-[1.02] active:scale-[0.98] transition-all shadow-lg shadow-purple-500/20">
              {mode === "login" ? "Enter the Realm!" : "Start Your Quest!"}
            </button>

            <button type="button" onClick={() => setMode(mode === "login" ? "register" : "login")}
              className="w-full text-center text-sm text-purple-400 hover:text-purple-300">
              {mode === "login" ? "New hero? Register here" : "Already have an account? Login"}
            </button>

            <button type="button" onClick={() => setMode("landing")}
              className="w-full text-center text-sm text-gray-500 hover:text-gray-400">
              &#8592; Back
            </button>
          </form>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen flex flex-col items-center justify-center p-4 bg-gradient-to-b from-indigo-950 via-purple-950 to-gray-950 relative overflow-hidden">
      {/* Background particles */}
      <div className="absolute inset-0 pointer-events-none">
        {Array.from({ length: 20 }).map((_, i) => (
          <div key={i} className="absolute w-1 h-1 bg-purple-400/30 rounded-full animate-sparkle"
            style={{ left: `${Math.random() * 100}%`, top: `${Math.random() * 100}%`, animationDelay: `${Math.random() * 3}s` }} />
        ))}
      </div>

      <div ref={heroRef} className="text-center max-w-lg relative z-10">
        {/* Floating emojis */}
        <div className="flex justify-center gap-6 mb-6">
          {["\u2694\uFE0F", "\uD83D\uDEE1\uFE0F", "\uD83C\uDFC6", "\uD83D\uDC09", "\u2728"].map((emoji, i) => (
            <span key={i} className="floating-emoji text-4xl">{emoji}</span>
          ))}
        </div>

        <h1 ref={titleRef} className="text-5xl md:text-7xl font-black mb-4">
          <span className="bg-gradient-to-r from-amber-400 via-orange-500 to-red-500 bg-clip-text text-transparent">
            ChoreQuest
          </span>
        </h1>

        <p className="hero-subtitle text-lg text-purple-300/80 mb-8">
          Turn chores into epic quests. Earn XP, level up your hero, battle bosses, and become a household legend!
        </p>

        <div className="hero-buttons flex flex-col sm:flex-row gap-4 justify-center">
          <button onClick={() => setMode("register")}
            className="px-8 py-4 rounded-2xl bg-gradient-to-r from-amber-500 to-orange-600 text-white font-black text-lg shadow-xl shadow-amber-500/20 hover:from-amber-400 hover:to-orange-500 transform hover:scale-105 active:scale-95 transition-all">
            &#9876;&#65039; Start Your Quest!
          </button>
          <button onClick={() => setMode("login")}
            className="px-8 py-4 rounded-2xl bg-gray-800/80 border border-purple-500/30 text-purple-300 font-bold text-lg hover:bg-gray-700 transform hover:scale-105 active:scale-95 transition-all">
            &#128274; Login
          </button>
        </div>
      </div>
    </div>
  );
}
