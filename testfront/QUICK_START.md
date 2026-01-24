# 🚀 Quick Start Guide

Get your bridge frontend running in 5 minutes!

## Step 1: Install Dependencies

```bash
cd frontend
npm install
```

## Step 2: Start the Development Server

```bash
npm run dev
```

The app will be available at `http://localhost:3000`

## Step 3: Setup MetaMask

### Add Sepolia Network:
1. Open MetaMask
2. Click network dropdown → "Add Network" → "Add Network Manually"
3. Enter:
   - Network Name: `Sepolia`
   - RPC URL: `https://ethereum-sepolia-rpc.publicnode.com`
   - Chain ID: `11155111`
   - Currency: `ETH`

### Add Polygon Amoy Network:
1. Click "Add Network Manually" again
2. Enter:
   - Network Name: `Polygon Amoy`
   - RPC URL: `https://rpc-amoy.polygon.technology`
   - Chain ID: `80002`
   - Currency: `MATIC`

## Step 4: Get Test Tokens

### Get Sepolia ETH (for gas):
- Visit: https://sepoliafaucet.com/
- Enter your wallet address
- Complete captcha and claim

### Get Amoy MATIC (for gas):
- Visit: https://faucet.polygon.technology/
- Select "Polygon Amoy"
- Enter your wallet address and claim

### Get Test Bridge Tokens (TBT):
Your deployed account already has 10,000 TBT tokens on Sepolia!
- Token Address: `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`

To add TBT to MetaMask:
1. Switch to Sepolia network
2. Click "Import tokens"
3. Paste token address: `0x7aCaC589D9e21d4535552C7b2313c74448f6428a`
4. Click "Add"

## Step 5: Test the Bridge

### Bridge from Sepolia → Amoy:

1. Open `http://localhost:3000`
2. Click "Connect Wallet"
3. Switch to Sepolia network
4. Enter amount (e.g., `10`)
5. Click "Approve Tokens" → Confirm in MetaMask
6. Wait for approval transaction
7. Click "Bridge to Amoy" → Confirm in MetaMask
8. ✅ Tokens locked on Sepolia!

### Complete the Bridge (Manual Relayer Step):

**Note**: For testing, you need to manually complete the bridge by calling the mint function on Amoy.

You can use Cast (from Foundry) or the Polygonscan UI:

```bash
# Using Cast (replace values with your actual transaction data)
cast send 0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822 \
  "mintWrapped(address,uint256,uint256,bytes)" \
  <user_address> \
  <amount> \
  <nonce> \
  <signature> \
  --rpc-url $AMOY_RPC_URL \
  --private-key $RELAYER_PRIVATE_KEY
```

### Bridge back from Amoy → Sepolia:

1. Click the swap icon to switch direction
2. Switch to Amoy network in MetaMask
3. Enter amount
4. Click "Approve Tokens" → Confirm
5. Click "Bridge to Sepolia" → Confirm
6. Follow similar manual relayer steps for unlock

## 🎉 You're Ready!

Your bridge frontend is now running. You can:
- ✅ Connect your wallet
- ✅ View token balances
- ✅ Approve tokens
- ✅ Bridge tokens between chains
- ✅ Track transactions on block explorers

## 🔍 Verify Transactions

### Sepolia:
- Test Token: https://sepolia.etherscan.io/address/0x7aCaC589D9e21d4535552C7b2313c74448f6428a
- BridgeA: https://sepolia.etherscan.io/address/0x18356973a4905B6E2313A1b29F448d3630b307C5

### Amoy:
- Wrapped Token: https://amoy.polygonscan.com/address/0xf7C167E47A90c6De2Ea9a533AE2c55E18A0d91C3
- BridgeB: https://amoy.polygonscan.com/address/0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822

## 💡 Tips

1. **Always check your gas balance** on both networks
2. **Start with small amounts** for testing (1-10 tokens)
3. **Wait for confirmations** before manual relayer steps
4. **Check block explorers** to verify each step
5. **Keep your private keys safe** (testnet only!)

## ❓ Common Issues

**"Insufficient funds for gas"**
→ Get more testnet ETH/MATIC from faucets

**"User rejected transaction"**
→ Check MetaMask and try again

**"Wrong network"**
→ Switch networks in MetaMask

**Can't see tokens**
→ Import token addresses manually in MetaMask

---

Happy Bridging! 🌉
