import { ethers } from 'ethers';
import * as dotenv from 'dotenv';

// Load environment variables
dotenv.config();

const SEPOLIA_RPC = 'https://ethereum-sepolia-rpc.publicnode.com';
const AMOY_RPC = 'https://rpc-amoy.polygon.technology';

const BRIDGE_A_ADDRESS = '0x18356973a4905B6E2313A1b29F448d3630b307C5';
const BRIDGE_B_ADDRESS = '0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822';

const BRIDGE_A_ABI = [
  'event Locked(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)',
  'function unlock(address user, uint256 amount, uint256 burnNonce, bytes memory signature)',
  'function destinationChainId() view returns (uint256)',
  'function relayer() view returns (address)',
  'function processedUnlockNonces(uint256) view returns (bool)',
];

const BRIDGE_B_ABI = [
  'event Burned(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)',
  'function mintWrapped(address user, uint256 amount, uint256 lockNonce, bytes memory signature)',
  'function sourceChainId() view returns (uint256)',
  'function relayer() view returns (address)',
  'function processedMintNonces(uint256) view returns (bool)',
];

// Polling interval in milliseconds
const POLL_INTERVAL = 15000; // 15 seconds

// Track last processed blocks
let lastSepoliaBlock = 0;
let lastAmoyBlock = 0;

// Track processed nonces
const processedLockNonces = new Set<string>();
const processedBurnNonces = new Set<string>();

async function main() {
  const relayerPrivateKey = process.env.RELAYER_PRIVATE_KEY;

  if (!relayerPrivateKey) {
    console.error('❌ RELAYER_PRIVATE_KEY not found in .env file');
    process.exit(1);
  }

  console.log('🤖 Automated Cross-Chain Bridge Relayer (Polling Mode)\n');
  console.log('======================================================\n');

  // Connect to both networks
  const sepoliaProvider = new ethers.JsonRpcProvider(SEPOLIA_RPC);
  const amoyProvider = new ethers.JsonRpcProvider(AMOY_RPC);

  // Create wallets for both chains
  const sepoliaWallet = new ethers.Wallet(relayerPrivateKey, sepoliaProvider);
  const amoyWallet = new ethers.Wallet(relayerPrivateKey, amoyProvider);

  console.log(`📝 Relayer Address: ${sepoliaWallet.address}\n`);

  // Connect to contracts
  const bridgeA = new ethers.Contract(BRIDGE_A_ADDRESS, BRIDGE_A_ABI, sepoliaWallet);
  const bridgeB = new ethers.Contract(BRIDGE_B_ADDRESS, BRIDGE_B_ABI, amoyWallet);

  // Get chain IDs
  const [sourceChainId, destinationChainId] = await Promise.all([
    bridgeB.sourceChainId(),
    bridgeA.destinationChainId(),
  ]);

  // Initialize last blocks to current - 100 (to catch recent events)
  const [currentSepoliaBlock, currentAmoyBlock] = await Promise.all([
    sepoliaProvider.getBlockNumber(),
    amoyProvider.getBlockNumber(),
  ]);

  lastSepoliaBlock = currentSepoliaBlock - 100;
  lastAmoyBlock = currentAmoyBlock - 100;

  console.log(`🔗 Monitoring bridges:`);
  console.log(`   Sepolia (Chain ${sourceChainId}) → Amoy: Lock → Mint`);
  console.log(`   Amoy (Chain ${destinationChainId}) → Sepolia: Burn → Unlock\n`);
  console.log(`📊 Starting from blocks: Sepolia=${lastSepoliaBlock}, Amoy=${lastAmoyBlock}`);
  console.log(`⏱️  Polling every ${POLL_INTERVAL / 1000} seconds\n`);
  console.log('─'.repeat(60) + '\n');

  // Polling function for Sepolia (Locked events)
  async function pollSepolia() {
    try {
      const currentBlock = await sepoliaProvider.getBlockNumber();
      if (currentBlock <= lastSepoliaBlock) return;

      const fromBlock = lastSepoliaBlock + 1;
      const toBlock = currentBlock;

      // Query Locked events
      const filter = bridgeA.filters.Locked();
      const events = await bridgeA.queryFilter(filter, fromBlock, toBlock);

      for (const event of events) {
        const { user, amount, nonce, destinationAddress } = (event as any).args;
        const nonceKey = nonce.toString();

        if (processedLockNonces.has(nonceKey)) continue;

        console.log(`\n🔒 [LOCKED] Detected on Sepolia!`);
        console.log(`   User: ${user}`);
        console.log(`   Amount: ${ethers.formatEther(amount)} TBT`);
        console.log(`   Nonce: ${nonce}`);
        console.log(`   Destination: ${destinationAddress}`);
        console.log(`   Tx: ${event.transactionHash}\n`);

        try {
          // Check if already processed on-chain
          const alreadyProcessed = await bridgeB.processedMintNonces(nonce);
          if (alreadyProcessed) {
            console.log(`   ⏭️  Already minted on-chain, skipping...\n`);
            processedLockNonces.add(nonceKey);
            continue;
          }

          // Create signature for mintWrapped
          const messageHash = ethers.solidityPackedKeccak256(
            ['address', 'uint256', 'uint256', 'uint256'],
            [destinationAddress, amount, nonce, sourceChainId]
          );
          const signature = await amoyWallet.signMessage(ethers.getBytes(messageHash));

          console.log(`   ✍️  Signing and calling mintWrapped on Amoy...`);

          const tx = await bridgeB.mintWrapped(destinationAddress, amount, nonce, signature);
          console.log(`   📤 Tx sent: ${tx.hash}`);

          const receipt = await tx.wait();
          console.log(`   ✅ Minted! Block: ${receipt.blockNumber}`);
          console.log(`   🔗 https://amoy.polygonscan.com/tx/${tx.hash}\n`);

          processedLockNonces.add(nonceKey);
        } catch (error: any) {
          console.error(`   ❌ Error minting: ${error.message}\n`);
          if (error.message.includes('NonceAlreadyProcessed')) {
            processedLockNonces.add(nonceKey);
          }
        }
      }

      lastSepoliaBlock = currentBlock;
    } catch (error: any) {
      console.error(`Sepolia poll error: ${error.message}`);
    }
  }

  // Polling function for Amoy (Burned events)
  async function pollAmoy() {
    try {
      const currentBlock = await amoyProvider.getBlockNumber();
      if (currentBlock <= lastAmoyBlock) return;

      const fromBlock = lastAmoyBlock + 1;
      const toBlock = currentBlock;

      // Query Burned events
      const filter = bridgeB.filters.Burned();
      const events = await bridgeB.queryFilter(filter, fromBlock, toBlock);

      for (const event of events) {
        const { user, amount, nonce, destinationAddress } = (event as any).args;
        const nonceKey = nonce.toString();

        if (processedBurnNonces.has(nonceKey)) continue;

        console.log(`\n🔥 [BURNED] Detected on Amoy!`);
        console.log(`   User: ${user}`);
        console.log(`   Amount: ${ethers.formatEther(amount)} WTBT`);
        console.log(`   Nonce: ${nonce}`);
        console.log(`   Destination: ${destinationAddress}`);
        console.log(`   Tx: ${event.transactionHash}\n`);

        try {
          // Check if already processed on-chain
          const alreadyProcessed = await bridgeA.processedUnlockNonces(nonce);
          if (alreadyProcessed) {
            console.log(`   ⏭️  Already unlocked on-chain, skipping...\n`);
            processedBurnNonces.add(nonceKey);
            continue;
          }

          // Create signature for unlock
          const messageHash = ethers.solidityPackedKeccak256(
            ['address', 'uint256', 'uint256', 'uint256'],
            [destinationAddress, amount, nonce, destinationChainId]
          );
          const signature = await sepoliaWallet.signMessage(ethers.getBytes(messageHash));

          console.log(`   ✍️  Signing and calling unlock on Sepolia...`);

          const tx = await bridgeA.unlock(destinationAddress, amount, nonce, signature);
          console.log(`   📤 Tx sent: ${tx.hash}`);

          const receipt = await tx.wait();
          console.log(`   ✅ Unlocked! Block: ${receipt.blockNumber}`);
          console.log(`   🔗 https://sepolia.etherscan.io/tx/${tx.hash}\n`);

          processedBurnNonces.add(nonceKey);
        } catch (error: any) {
          console.error(`   ❌ Error unlocking: ${error.message}\n`);
          if (error.message.includes('NonceAlreadyProcessed')) {
            processedBurnNonces.add(nonceKey);
          }
        }
      }

      lastAmoyBlock = currentBlock;
    } catch (error: any) {
      console.error(`Amoy poll error: ${error.message}`);
    }
  }

  // Initial poll to catch any pending events
  console.log('🔍 Initial scan for pending events...\n');
  await Promise.all([pollSepolia(), pollAmoy()]);

  // Start polling loop
  console.log('👀 Starting continuous monitoring...\n');
  console.log('💡 Press Ctrl+C to stop the relayer\n');

  setInterval(async () => {
    await Promise.all([pollSepolia(), pollAmoy()]);
  }, POLL_INTERVAL);

  // Heartbeat
  setInterval(() => {
    const now = new Date().toLocaleTimeString();
    process.stdout.write(`\r⏰ [${now}] Relayer running... Blocks: Sepolia=${lastSepoliaBlock}, Amoy=${lastAmoyBlock} | Processed: ${processedLockNonces.size} locks, ${processedBurnNonces.size} burns`);
  }, 5000);

  // Handle graceful shutdown
  process.on('SIGINT', () => {
    console.log('\n\n👋 Shutting down relayer...');
    process.exit(0);
  });
}

main().catch((error) => {
  console.error('Fatal error:', error);
  process.exit(1);
});
