# Cross-Chain Bridge Frontend

A Next.js frontend application for bridging tokens between Ethereum Sepolia and Polygon Amoy testnets.

## 🚀 Features

- **Wallet Connection**: Connect with MetaMask or other Web3 wallets
- **Bi-directional Bridge**: Bridge tokens from Sepolia to Amoy and vice versa
- **Token Approval**: Automatic token approval workflow
- **Real-time Balance**: View your token balances on both chains
- **Transaction Tracking**: Track your bridge transactions on block explorers
- **Network Switching**: Automatic network switching support

## 📋 Prerequisites

Before you begin, ensure you have:

1. **Node.js** (v18 or higher)
2. **npm** or **yarn**
3. **MetaMask** or another Web3 wallet installed
4. **Testnet Tokens**:
   - Sepolia ETH for gas (get from [Sepolia Faucet](https://sepoliafaucet.com/))
   - Amoy MATIC for gas (get from [Polygon Faucet](https://faucet.polygon.technology/))
   - Test Bridge Tokens (TBT) on Sepolia

## 🛠️ Installation

1. Navigate to the frontend directory:
```bash
cd frontend
```

2. Install dependencies:
```bash
npm install
# or
yarn install
```

## ⚙️ Configuration

The contract addresses are already configured in `src/config/contracts.ts`:

```typescript
export const CONTRACTS = {
  sepolia: {
    testToken: '0x7aCaC589D9e21d4535552C7b2313c74448f6428a',
    bridgeA: '0x18356973a4905B6E2313A1b29F448d3630b307C5',
    chainId: 11155111,
  },
  amoy: {
    wrappedToken: '0xf7C167E47A90c6De2Ea9a533AE2c55E18A0d91C3',
    bridgeB: '0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822',
    chainId: 80002,
  },
};
```

## 🚀 Running the Application

1. Start the development server:
```bash
npm run dev
# or
yarn dev
```

2. Open your browser and navigate to:
```
http://localhost:3000
```

## 📖 How to Use the Bridge

### Bridge from Sepolia to Amoy:

1. **Connect Wallet**: Click "Connect Wallet" and select MetaMask
2. **Switch to Sepolia**: Ensure you're on Sepolia network
3. **Enter Amount**: Enter the amount of TBT tokens to bridge
4. **Approve Tokens**: Click "Approve Tokens" (first time only)
5. **Bridge**: Click "Bridge to Amoy"
6. **Confirm Transaction**: Confirm in MetaMask
7. **Wait for Relayer**: The relayer will process your request (manual for testing)

### Bridge from Amoy to Sepolia:

1. **Switch Direction**: Click the swap icon to switch direction
2. **Switch to Amoy**: Ensure you're on Amoy network
3. **Enter Amount**: Enter the amount of WTBT tokens to bridge back
4. **Approve Tokens**: Click "Approve Tokens" (first time only)
5. **Bridge**: Click "Bridge to Sepolia"
6. **Confirm Transaction**: Confirm in MetaMask
7. **Wait for Relayer**: The relayer will process your request

## 🔧 Setup MetaMask Networks

### Add Sepolia Testnet:
- Network Name: `Sepolia`
- RPC URL: `https://ethereum-sepolia-rpc.publicnode.com`
- Chain ID: `11155111`
- Currency Symbol: `ETH`
- Block Explorer: `https://sepolia.etherscan.io`

### Add Polygon Amoy Testnet:
- Network Name: `Polygon Amoy`
- RPC URL: `https://rpc-amoy.polygon.technology`
- Chain ID: `80002`
- Currency Symbol: `MATIC`
- Block Explorer: `https://amoy.polygonscan.com`

## 📝 Important Notes

### Testing Flow:

1. **Lock Tokens on Sepolia**:
   - User locks TBT tokens on BridgeA
   - Transaction emits `Locked` event with nonce

2. **Manual Relayer Step** (For Testing):
   - Copy the transaction hash
   - Find the `Locked` event with user address, amount, and nonce
   - Use the relayer private key to sign the message
   - Call `mintWrapped` on BridgeB with the signature

3. **Burn & Unlock**:
   - User burns WTBT on Amoy (BridgeB)
   - Relayer signs burn proof
   - Call `unlock` on Sepolia (BridgeA)

### Production Notes:

- This is a **testnet-only** application
- Relayer automation is not included (manual for testing)
- Never use testnet private keys on mainnet
- Always verify transactions on block explorers

## 🎨 Tech Stack

- **Framework**: Next.js 14 (App Router)
- **Web3 Library**: Wagmi v2 + Viem
- **UI**: Tailwind CSS
- **TypeScript**: Full type safety
- **State Management**: TanStack Query (React Query)

## 📁 Project Structure

```
frontend/
├── src/
│   ├── app/
│   │   ├── layout.tsx       # Root layout
│   │   ├── page.tsx         # Home page
│   │   ├── providers.tsx    # Web3 providers
│   │   └── globals.css      # Global styles
│   ├── components/
│   │   └── Bridge.tsx       # Main bridge component
│   └── config/
│       ├── contracts.ts     # Contract addresses
│       ├── abis.ts         # Contract ABIs
│       └── wagmi.ts        # Wagmi configuration
├── package.json
└── README.md
```

## 🐛 Troubleshooting

### Wallet Connection Issues:
- Ensure MetaMask is installed and unlocked
- Try refreshing the page
- Clear browser cache

### Transaction Failures:
- Check you have enough gas tokens (ETH on Sepolia, MATIC on Amoy)
- Verify you're on the correct network
- Ensure token approval is completed

### Network Issues:
- Verify RPC endpoints are accessible
- Try switching networks in MetaMask manually

## 🔗 Useful Links

- [Sepolia Etherscan](https://sepolia.etherscan.io)
- [Amoy Polygonscan](https://amoy.polygonscan.com)
- [Sepolia Faucet](https://sepoliafaucet.com/)
- [Polygon Faucet](https://faucet.polygon.technology/)

## 📄 Contract Addresses

### Sepolia (Chain ID: 11155111)
- Test Token (TBT): `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`
- BridgeA: `0x18356973a4905B6E2313A1b29F448d3630b307C5`

### Polygon Amoy (Chain ID: 80002)
- Wrapped Token (WTBT): `0xf7C167E47A90c6De2Ea9a533AE2c55E18A0d91C3`
- BridgeB: `0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822`

## 🚧 Future Enhancements

- [ ] Automated relayer service
- [ ] Transaction history
- [ ] Pending transactions tracker
- [ ] Gas estimation
- [ ] Multi-wallet support (WalletConnect, Coinbase Wallet)
- [ ] Mobile responsiveness improvements

## 📞 Support

For issues or questions, please refer to the smart contract documentation or check the transaction on the respective block explorer.

---

Built with ❤️ for cross-chain bridge testing
