import { ethers } from 'ethers';
import * as dotenv from 'dotenv';
import * as path from 'path';

// Load environment variables from the root .env file
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const SEPOLIA_RPC = 'https://ethereum-sepolia-rpc.publicnode.com';
const AMOY_RPC = 'https://rpc-amoy.polygon.technology';

const BRIDGE_A_ADDRESS = '0x18356973a4905B6E2313A1b29F448d3630b307C5';
const BRIDGE_B_ADDRESS = '0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822';

// Amoy chain ID (destination chain for unlock)
const AMOY_CHAIN_ID = 80002;

// Event signature: Burned(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)
const BRIDGE_B_ABI = [
  'event Burned(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)',
];

const BRIDGE_A_ABI = [
  'function unlock(address user, uint256 amount, uint256 burnNonce, bytes memory signature)',
  'function destinationChainId() view returns (uint256)',
  'function relayer() view returns (address)',
];

async function main() {
  const relayerPrivateKey = process.env.RELAYER_PRIVATE_KEY;

  if (!relayerPrivateKey) {
    console.error('❌ RELAYER_PRIVATE_KEY not found in .env file');
    process.exit(1);
  }

  // Get transaction hash from command line argument
  const txHash = process.argv[2];

  if (!txHash) {
    console.error('❌ Please provide a burn transaction hash from Amoy!');
    console.log('\nUsage: npm run relayer-unlock <transaction-hash>');
    console.log('Example: npm run relayer-unlock 0x123...\n');
    process.exit(1);
  }

  console.log('🌉 Cross-Chain Bridge Reverse Relayer (Unlock)\n');
  console.log('================================\n');

  // Connect to both networks
  const sepoliaProvider = new ethers.JsonRpcProvider(SEPOLIA_RPC);
  const amoyProvider = new ethers.JsonRpcProvider(AMOY_RPC);
  const relayerWallet = new ethers.Wallet(relayerPrivateKey, sepoliaProvider);

  console.log(`📝 Relayer Address: ${relayerWallet.address}\n`);
  console.log(`🔍 Looking up burn transaction on Amoy: ${txHash}\n`);

  // Get transaction receipt from Amoy
  const receipt = await amoyProvider.getTransactionReceipt(txHash);

  if (!receipt) {
    console.error('❌ Transaction not found or not confirmed yet on Amoy!');
    process.exit(1);
  }

  console.log(`✅ Transaction found in block ${receipt.blockNumber}\n`);

  // Parse logs to find the Burned event
  const bridgeInterface = new ethers.Interface(BRIDGE_B_ABI);
  let burnedEvent = null;

  for (const log of receipt.logs) {
    if (log.address.toLowerCase() === BRIDGE_B_ADDRESS.toLowerCase()) {
      try {
        const parsed = bridgeInterface.parseLog({
          topics: log.topics as string[],
          data: log.data,
        });

        if (parsed && parsed.name === 'Burned') {
          burnedEvent = parsed;
          break;
        }
      } catch (e) {
        // Not the event we're looking for
      }
    }
  }

  if (!burnedEvent) {
    console.error('❌ No Burned event found in this transaction!');
    console.log('Make sure this is a valid burn transaction on Amoy.\n');

    // Debug: show all logs
    console.log('Debug - Transaction logs:');
    for (const log of receipt.logs) {
      console.log(`  Address: ${log.address}`);
      console.log(`  Topics: ${log.topics.join(', ')}`);
      console.log(`  Data: ${log.data}\n`);
    }
    process.exit(1);
  }

  const { user, amount, nonce, destinationAddress } = burnedEvent.args;

  console.log('✅ Found burn event:');
  console.log(`   User: ${user}`);
  console.log(`   Amount: ${ethers.formatEther(amount)} WTBT`);
  console.log(`   Nonce: ${nonce}`);
  console.log(`   Destination: ${destinationAddress}\n`);

  // Verify BridgeA settings
  const bridgeA = new ethers.Contract(BRIDGE_A_ADDRESS, BRIDGE_A_ABI, relayerWallet);

  const [contractRelayer, destinationChainId] = await Promise.all([
    bridgeA.relayer(),
    bridgeA.destinationChainId(),
  ]);

  console.log('📋 BridgeA Settings:');
  console.log(`   Relayer: ${contractRelayer}`);
  console.log(`   Destination Chain ID: ${destinationChainId}\n`);

  // Check if our relayer matches
  if (contractRelayer.toLowerCase() !== relayerWallet.address.toLowerCase()) {
    console.error('❌ Your relayer address does not match the contract relayer!');
    console.log(`   Your address: ${relayerWallet.address}`);
    console.log(`   Contract expects: ${contractRelayer}`);
    process.exit(1);
  }

  // Create the message to sign (must match the contract's verification)
  // BridgeA expects: keccak256(user, amount, burnNonce, destinationChainId)
  const messageHash = ethers.solidityPackedKeccak256(
    ['address', 'uint256', 'uint256', 'uint256'],
    [destinationAddress, amount, nonce, destinationChainId]
  );

  console.log(`📝 Message Hash: ${messageHash}\n`);

  // Sign the message
  const signature = await relayerWallet.signMessage(ethers.getBytes(messageHash));
  console.log(`✍️  Signature: ${signature}\n`);

  console.log('🚀 Calling unlock on Sepolia...\n');

  try {
    const tx = await bridgeA.unlock(destinationAddress, amount, nonce, signature);
    console.log(`📤 Transaction sent: ${tx.hash}`);
    console.log(`🔗 View on Sepolia Explorer: https://sepolia.etherscan.io/tx/${tx.hash}\n`);

    console.log('⏳ Waiting for confirmation...\n');
    const unlockReceipt = await tx.wait();

    console.log('✅ Transaction confirmed!');
    console.log(`   Block: ${unlockReceipt.blockNumber}`);
    console.log(`   Gas Used: ${unlockReceipt.gasUsed.toString()}\n`);

    console.log('🎉 Success! TBT tokens have been unlocked on Sepolia!');
    console.log(`\n💡 You can now see your TBT balance on the frontend by:`);
    console.log(`   1. Switching to Sepolia network in MetaMask`);
    console.log(`   2. The balance should update automatically\n`);

  } catch (error: any) {
    console.error('❌ Error unlocking tokens:', error.message);

    if (error.message.includes('InvalidSignature')) {
      console.log('\n💡 This usually means:');
      console.log('   - The signature format/content is incorrect');
    } else if (error.message.includes('NonceAlreadyProcessed')) {
      console.log('\n💡 These tokens have already been unlocked for this burn event');
    }

    process.exit(1);
  }
}

main().catch((error) => {
  console.error('Error:', error);
  process.exit(1);
});
