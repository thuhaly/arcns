"use client";
import { useState } from "react";

const CONTRACT_ADDRESS = "0x_YOUR_ARCNS_ADDRESS"; // Update after deploy
const ARCRPC = "https://rpc.testnet.arc.network";
const CHAIN_ID = 5042002;

export default function Home() {
  const [name, setName] = useState("");
  const [loading, setLoading] = useState(false);
  const [domain, setDomain] = useState<any>(null);
  const [error, setError] = useState("");
  const [tab, setTab] = useState<"search" | "register" | "manage">("search");

  // Register form
  const [regOwner, setRegOwner] = useState("");
  const [regYears, setRegYears] = useState(1);

  // Manage form
  const [resolvedAddr, setResolvedAddr] = useState("");
  const [textKey, setTextKey] = useState("");
  const [textValue, setTextValue] = useState("");

  const searchDomain = async () => {
    if (!name) return;
    setLoading(true);
    setError("");
    try {
      // TODO: connect to contract via ethers
      const resp = { owner: "0x...", expires: Date.now() + 365 * 86400 * 1000, resolvedAddr: "", tokenId: "1" };
      setDomain(resp);
    } catch (e: any) {
      setError(e.message || "Domain not found");
      setDomain(null);
    }
    setLoading(false);
  };

  const validateName = (n: string) => {
    if (n.length < 3) return "Too short (min 3)";
    if (n.length > 63) return "Too long (max 63)";
    if (!/^[a-z0-9-]+$/.test(n)) return "Only a-z, 0-9, hyphens allowed";
    if (n.startsWith("-") || n.endsWith("-")) return "Cannot start/end with hyphen";
    return null;
  };

  return (
    <main className="min-h-screen bg-gradient-to-br from-gray-950 via-gray-900 to-gray-950 text-white">
      {/* Hero */}
      <div className="max-w-4xl mx-auto px-6 py-20">
        <div className="text-center mb-16">
          <h1 className="text-5xl font-bold bg-gradient-to-r from-blue-400 to-purple-400 bg-clip-text text-transparent mb-4">
            ArcNS
          </h1>
          <p className="text-gray-400 text-lg">Arc Name Service — Your .arc identity onchain</p>
        </div>

        {/* Search bar */}
        <div className="max-w-xl mx-auto mb-10">
          <div className="flex gap-2">
            <div className="flex-1 relative">
              <input
                type="text"
                value={name}
                onChange={(e) => setName(e.target.value.toLowerCase())}
                onKeyDown={(e) => e.key === "Enter" && searchDomain()}
                placeholder="Search your .arc name..."
                className="w-full px-4 py-3 bg-gray-800/50 border border-gray-700 rounded-lg text-white placeholder-gray-500 focus:outline-none focus:border-blue-500 transition"
              />
              <span className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-500 text-sm">.arc</span>
            </div>
            <button
              onClick={searchDomain}
              disabled={loading}
              className="px-6 py-3 bg-blue-600 hover:bg-blue-500 rounded-lg font-medium transition disabled:opacity-50"
            >
              {loading ? "..." : "Search"}
            </button>
          </div>
          {error && <p className="text-red-400 mt-2 text-sm">{error}</p>}
        </div>

        {/* Tabs */}
        <div className="flex gap-1 bg-gray-800/50 rounded-lg p-1 max-w-md mx-auto mb-8">
          {(["search", "register", "manage"] as const).map((t) => (
            <button
              key={t}
              onClick={() => setTab(t)}
              className={`flex-1 py-2 rounded-md text-sm font-medium transition ${
                tab === t ? "bg-blue-600 text-white" : "text-gray-400 hover:text-white"
              }`}
            >
              {t === "search" ? "🔍 Lookup" : t === "register" ? "✨ Register" : "⚙️ Manage"}
            </button>
          ))}
        </div>

        {/* Tab content */}
        {tab === "search" && domain && (
          <div className="max-w-lg mx-auto bg-gray-800/30 border border-gray-700/50 rounded-xl p-6">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-12 h-12 bg-gradient-to-br from-blue-500 to-purple-500 rounded-full flex items-center justify-center text-xl">
                {name.slice(0, 2).toUpperCase()}
              </div>
              <div>
                <h3 className="text-xl font-bold">{name}.arc</h3>
                <p className="text-gray-400 text-sm">Registered domain</p>
              </div>
            </div>
            <div className="space-y-2 text-sm">
              <div className="flex justify-between py-2 border-b border-gray-700/50">
                <span className="text-gray-400">Owner</span>
                <span className="font-mono text-blue-300">{domain.owner?.slice(0, 6)}...{domain.owner?.slice(-4)}</span>
              </div>
              <div className="flex justify-between py-2 border-b border-gray-700/50">
                <span className="text-gray-400">Expires</span>
                <span>{new Date(domain.expires).toLocaleDateString()}</span>
              </div>
              <div className="flex justify-between py-2">
                <span className="text-gray-400">Resolved</span>
                <span className="font-mono text-green-300">
                  {domain.resolvedAddr ? `${domain.resolvedAddr.slice(0, 6)}...${domain.resolvedAddr.slice(-4)}` : "—"}
                </span>
              </div>
            </div>
          </div>
        )}

        {tab === "search" && !domain && !loading && (
          <div className="max-w-lg mx-auto bg-gray-800/30 border border-green-700/30 rounded-xl p-6 text-center">
            <p className="text-green-400 text-lg mb-2">✅ {name}.arc is available!</p>
            <p className="text-gray-400 text-sm mb-4">Register it now to secure your identity</p>
            <button onClick={() => setTab("register")} className="px-6 py-2 bg-green-600 hover:bg-green-500 rounded-lg font-medium transition">
              Register {name}.arc
            </button>
          </div>
        )}

        {tab === "register" && (
          <div className="max-w-lg mx-auto bg-gray-800/30 border border-gray-700/50 rounded-xl p-6">
            <h3 className="text-lg font-bold mb-4">Register {name}.arc</h3>
            <div className="space-y-4">
              <div>
                <label className="text-gray-400 text-sm block mb-1">Owner Address</label>
                <input
                  type="text"
                  value={regOwner}
                  onChange={(e) => setRegOwner(e.target.value)}
                  placeholder="0x..."
                  className="w-full px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-500 text-sm focus:outline-none focus:border-blue-500"
                />
              </div>
              <div>
                <label className="text-gray-400 text-sm block mb-1">Duration (years)</label>
                <select
                  value={regYears}
                  onChange={(e) => setRegYears(Number(e.target.value))}
                  className="w-full px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:outline-none focus:border-blue-500"
                >
                  {[1,2,3,4,5,6,7,8,9,10].map(y => (
                    <option key={y} value={y}>{y} year{y > 1 ? 's' : ''}</option>
                  ))}
                </select>
              </div>
              <div className="bg-gray-900/50 rounded-lg p-3 text-sm">
                <div className="flex justify-between text-gray-400">
                  <span>Registration</span><span>5 USDC</span>
                </div>
                <div className="flex justify-between text-gray-400">
                  <span>Renewal ({regYears}y)</span><span>{regYears * 2} USDC</span>
                </div>
                <div className="flex justify-between font-bold mt-2 pt-2 border-t border-gray-700">
                  <span>Total</span><span className="text-blue-400">{5 + regYears * 2} USDC</span>
                </div>
              </div>
              <button className="w-full py-3 bg-green-600 hover:bg-green-500 rounded-lg font-medium transition">
                Connect Wallet & Register
              </button>
            </div>
          </div>
        )}

        {tab === "manage" && (
          <div className="max-w-lg mx-auto bg-gray-800/30 border border-gray-700/50 rounded-xl p-6 space-y-6">
            <div>
              <h3 className="text-lg font-bold mb-3">Set Resolved Address</h3>
              <div className="flex gap-2">
                <input
                  type="text"
                  value={resolvedAddr}
                  onChange={(e) => setResolvedAddr(e.target.value)}
                  placeholder="0x..."
                  className="flex-1 px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-500 text-sm focus:outline-none focus:border-blue-500"
                />
                <button className="px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg font-medium text-sm transition">
                  Set
                </button>
              </div>
              <p className="text-gray-500 text-xs mt-1">Send USDC to {name}.arc instead of full address</p>
            </div>
            <div>
              <h3 className="text-lg font-bold mb-3">Set Text Record</h3>
              <div className="flex gap-2 mb-2">
                <input
                  type="text"
                  value={textKey}
                  onChange={(e) => setTextKey(e.target.value)}
                  placeholder="Key (email, url, twitter...)"
                  className="flex-1 px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-500 text-sm focus:outline-none focus:border-blue-500"
                />
              </div>
              <div className="flex gap-2">
                <input
                  type="text"
                  value={textValue}
                  onChange={(e) => setTextValue(e.target.value)}
                  placeholder="Value"
                  className="flex-1 px-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white placeholder-gray-500 text-sm focus:outline-none focus:border-blue-500"
                />
                <button className="px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg font-medium text-sm transition">
                  Set
                </button>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Footer */}
      <footer className="text-center py-8 text-gray-500 text-sm border-t border-gray-800/50">
        <p>ArcNS — Built on Arc Blockchain • Chain ID: {CHAIN_ID}</p>
        <p className="mt-1">Gas paid in USDC • Registration: 5 USDC + 2 USDC/year</p>
      </footer>
    </main>
  );
}
