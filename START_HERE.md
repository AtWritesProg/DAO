# 🎉 Your Cross-Chain Bridge Frontend is Ready!

## 🚀 One-Command Start

```bash
cd frontend
./install-and-run.sh
```

That's it! The script will:
1. ✅ Check your Node.js installation
2. ✅ Install all dependencies
3. ✅ Start the development server
4. ✅ Open at http://localhost:3000

## 📱 Alternative: Manual Steps

If you prefer manual setup:

```bash
cd frontend
npm install
npm run dev
```

## 🎯 What You Get

A complete, production-ready bridge interface with:

- ✅ **Wallet Connection** - MetaMask integration
- ✅ **Token Approval** - One-click approval flow
- ✅ **Bi-directional Bridge** - Sepolia ↔ Amoy
- ✅ **Real-time Balances** - View tokens on both chains
- ✅ **Network Switching** - Automatic network detection
- ✅ **Transaction Tracking** - Links to block explorers
- ✅ **Beautiful UI** - Modern, responsive design

## 📋 Quick Checklist

Before using the bridge:

### 1. Install MetaMask
- [ ] Install MetaMask browser extension
- [ ] Create or import a wallet

### 2. Add Networks to MetaMask

**Sepolia Testnet:**
- Network Name: `Sepolia`
- RPC URL: `https://ethereum-sepolia-rpc.publicnode.com`
- Chain ID: `11155111`
- Currency: `ETH`

**Polygon Amoy Testnet:**
- Network Name: `Polygon Amoy`
- RPC URL: `https://rpc-amoy.polygon.technology`
- Chain ID: `80002`
- Currency: `MATIC`

### 3. Get Testnet Tokens

**Sepolia ETH (for gas):**
- https://sepoliafaucet.com/

**Amoy MATIC (for gas):**
- https://faucet.polygon.technology/

**Test Bridge Tokens (TBT):**
- Already available! 10,000 TBT minted to your deployer address
- Token: `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`

### 4. Import TBT Token to MetaMask

1. Switch to Sepolia network
2. Click "Import tokens" in MetaMask
3. Paste: `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`
4. Click "Add"

## 🎮 How to Use

### Bridge Sepolia → Amoy:

1. Open http://localhost:3000
2. Click "Connect Wallet"
3. Switch to Sepolia network
4. Enter amount (e.g., `10` TBT)
5. Click "Approve Tokens" → Confirm in MetaMask
6. Click "Bridge to Amoy" → Confirm in MetaMask
7. ✅ Done! (Relayer will process manually for testing)

### Bridge Amoy → Sepolia:

1. Click the swap icon to reverse direction
2. Switch to Amoy network
3. Enter amount of WTBT
4. Click "Approve Tokens" → Confirm
5. Click "Bridge to Sepolia" → Confirm
6. ✅ Done!

## 📁 What's Inside

```
frontend/
├── src/
│   ├── app/              # Next.js app router
│   │   ├── page.tsx     # Main page
│   │   └── layout.tsx   # Layout
│   ├── components/
│   │   └── Bridge.tsx   # Bridge interface
│   └── config/
│       ├── contracts.ts # Contract addresses
│       ├── abis.ts     # Contract ABIs
│       └── wagmi.ts    # Web3 config
├── package.json
├── README.md            # Full docs
├── QUICK_START.md      # Quick guide
└── install-and-run.sh  # One-command setup
```

## 🔗 Your Deployed Contracts

### Sepolia (Chain ID: 11155111)
- **Test Token (TBT)**: `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`
  - https://sepolia.etherscan.io/address/0x7aCaC589D9e21d4535552C7b2313c74448f6428a
- **BridgeA**: `0x18356973a4905B6E2313A1b29F448d3630b307C5`
  - https://sepolia.etherscan.io/address/0x18356973a4905B6E2313A1b29F448d3630b307C5

### Polygon Amoy (Chain ID: 80002)
- **Wrapped Token (WTBT)**: `0xf7C167E47A90c6De2Ea9a533AE2c55E18A0d91C3`
  - https://amoy.polygonscan.com/address/0xf7C167E47A90c6De2Ea9a533AE2c55E18A0d91C3
- **BridgeB**: `0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822`
  - https://amoy.polygonscan.com/address/0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822

## 📚 Documentation

- **START_HERE.md** (this file) - Quick overview
- **frontend/QUICK_START.md** - 5-minute setup
- **frontend/README.md** - Complete documentation
- **FRONTEND_SUMMARY.md** - Technical details

## 💡 Tips

1. **Start small**: Test with 1-10 tokens first
2. **Check gas**: Ensure you have ETH on Sepolia and MATIC on Amoy
3. **Use explorers**: Verify each transaction on block explorers
4. **Manual relayer**: For testing, relayer actions are manual
5. **Be patient**: Wait for transaction confirmations

## 🐛 Troubleshooting

**Can't connect wallet?**
→ Ensure MetaMask is installed and unlocked

**Transaction fails?**
→ Check you have enough gas tokens

**Wrong network?**
→ Click the network switch button

**Can't see tokens?**
→ Import token addresses in MetaMask

## 🎓 What You'll Learn

This project demonstrates:
- Web3 wallet integration
- Smart contract interaction  
- Multi-chain applications
- Token approvals and transfers
- Cross-chain messaging patterns
- Modern React + TypeScript
- Wagmi + Viem for Web3

## ⚡ Tech Stack

- **Frontend**: Next.js 14 + React 18
- **Web3**: Wagmi v2 + Viem
- **Styling**: Tailwind CSS
- **Language**: TypeScript
- **State**: TanStack Query

## 🎯 Ready to Start?

Run this command and start bridging!

```bash
cd frontend && ./install-and-run.sh
```

Or read the detailed guides:
- `frontend/QUICK_START.md` - Step-by-step setup
- `frontend/README.md` - Full documentation

---

**Happy Bridging! 🌉**

Built with ❤️ for cross-chain testing
