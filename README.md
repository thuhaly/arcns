# ArcNS — Arc Name Service

**Register .arc domains. Resolve to wallet addresses. Your identity onchain.**

ArcNS is a decentralized name service for the Arc blockchain, inspired by ENS. Register human-readable `.arc` domains (e.g., `anout.arc`) and map them to wallet addresses, text records, and more. Payment in USDC.

## How it Works

1. **Search** — Check if your `.arc` domain is available
2. **Register** — Pay USDC to mint your domain as an ERC-721 NFT
3. **Set Records** — Map your domain to a wallet address (receive USDC via `anout.arc`)
4. **Manage** — Add text records (email, URL, Twitter, avatar), renew, or transfer

## Features

- 🔗 **Domain → Wallet resolution** — Send USDC to `name.arc` instead of `0x...`
- 📝 **Text records** — Store email, URL, Twitter, avatar, and custom keys
- 🎨 **ERC-721 NFTs** — Each domain is a tradable NFT
- 💰 **USDC payments** — Native Arc gas asset
- 🔄 **Transfer & Renew** — Full domain lifecycle
- ⏳ **Grace period** — 90 days after expiry before release

## Contract

### ArcNS.sol

| Function | Description |
|---|---|
| `register(name, owner, durationYears)` | Register a new .arc domain |
| `renew(name, durationYears)` | Renew an existing domain |
| `setAddr(name, addr)` | Set resolved wallet address |
| `setText(name, key, value)` | Set a text record |
| `transferDomain(name, to)` | Transfer domain ownership |
| `resolve(name)` → address | Look up wallet address |
| `getText(name, key)` → string | Get text record |
| `domainInfo(name)` | Get full domain info |
| `available(name)` → bool | Check availability |

### Pricing

- Registration: **5 USDC** (one-time)
- Yearly renewal: **2 USDC/year**
- Min duration: 1 year
- Max duration: 10 years

### Name Rules

- 3–63 characters
- Lowercase `a-z`, digits `0-9`, hyphens `-`
- Cannot start or end with hyphen

## Quick Start

### Contracts (Foundry)

```bash
cd contracts
forge install
forge test -vv        # 30 tests, all passing ✅
```

### Deploy to Arc Testnet

```bash
cd contracts
cp .env.example .env   # Add PRIVATE_KEY + USDC_ADDRESS

# Deploy
forge script script/Deploy.s.sol \
  --rpc-url https://rpc.testnet.arc.network \
  --broadcast \
  --verify
```

### Frontend (Next.js)

```bash
cd frontend
npm install
npm run dev            # http://localhost:3000
```

## Tech Stack

- **Contracts:** Solidity + Foundry + OpenZeppelin
- **Frontend:** Next.js 14 + Tailwind CSS
- **Chain:** Arc Testnet (Chain ID: 5042002)
- **Gas:** USDC (6 decimals)

## Architecture

```
ArcNS (ERC-721)
├── Registry — domain → owner mapping via namehash
├── Registrar — registration, renewal, pricing
└── Resolver — address + text records per domain
```

## Arc Testnet

- **Chain ID:** 5042002
- **RPC:** https://rpc.testnet.arc.network
- **Explorer:** https://testnet.arcscan.app

## License

MIT

---

## Recent Updates (July 2026)

- Contract verified on Arc testnet explorer
- Documentation updated with latest deployment info
- Tested with current Arc RPC endpoint
- Last verified: 2026-07-02
