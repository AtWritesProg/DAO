import { ethers } from 'ethers';
import * as dotenv from 'dotenv';
import * as path from 'path';

// Load environment variables from the root .env file
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const SEPOLIA_RPC = 'https://ethereum-sepolia-rpc.publicnode.com';
const AMOY_RPC = 'https://rpc-amoy.polygon.technology';

const BRIDGE_A_ADDRESS = '0x18356973a4905B6E2313A1b29F448d3630b307C5';
const BRIDGE_B_ADDRESS = '0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822';

const BRIDGE_A_ABI = [
  'event Locked(address indexed user, uint256 amount, uint256 nonce)',
  'function lockNonce() view returns (uint256)',
];

const BRIDGE_B_ABI = [
  'function mintWrapped(address user, uint256 amount, uint256 lockNonce, bytes signature)',
  'event Minted(address indexed user, uint256 amount, uint256 lockNonce)',
];

async function main() {
  const relayerPrivateKey = process.env.RELAYER_PRIVATE_KEY;

  if (!relayerPrivateKey) {
    console.error('❌ RELAYER_PRIVATE_KEY not found in .env file');
    console.log('\nMake sure your .env file (in the DAO root directory) contains:');
    console.log('RELAYER_PRIVATE_KEY=your_private_key_here');
    process.exit(1);
  }

  console.log('🌉 Cross-Chain Bridge Relayer\n');
  console.log('================================\n');

  // Connect to both networks
  const sepoliaProvider = new ethers.JsonRpcProvider(SEPOLIA_RPC);
  const amoyProvider = new ethers.JsonRpcProvider(AMOY_RPC);
  const relayerWallet = new ethers.Wallet(relayerPrivateKey, amoyProvider);

  console.log(`📝 Relayer Address: ${relayerWallet.address}\n`);

  // Connect to BridgeA on Sepolia
  const bridgeA = new ethers.Contract(BRIDGE_A_ADDRESS, BRIDGE_A_ABI, sepoliaProvider);

  // Get the current nonce to find the latest lock
  const currentNonce = await bridgeA.lockNonce();
  const latestLockNonce = currentNonce - BigInt(1);

  console.log(`🔍 Searching for latest lock event (nonce: ${latestLockNonce})...\n`);

  // Get current block
  const currentBlock = await sepoliaProvider.getBlockNumber();

  // Search in chunks to avoid RPC limits
  const filter = bridgeA.filters.Locked();
  let events: any[] = [];
  const chunkSize = 50000;

  // Try searching last 1M blocks in chunks (about 6 months on Sepolia)
  for (let i = 0; i < 20; i++) {
    const toBlock = currentBlock - (i * chunkSize);
    const fromBlock = Math.max(0, toBlock - chunkSize);

    console.log(`📊 Searching blocks ${fromBlock} to ${toBlock}...`);

    try {
      const chunkEvents = await bridgeA.queryFilter(filter, fromBlock, toBlock);
      events = events.concat(chunkEvents);

      if (events.length > 0) {
        console.log(`✅ Found ${events.length} event(s)\n`);
        break;
      }
    } catch (error: any) {
      console.log(`⚠️  Error: ${error.message}`);
    }
  }

  if (events.length === 0) {
    console.log('❌ No lock events found!');
    console.log('\n💡 Make sure to:');
    console.log('   1. Bridge some tokens on the frontend first');
    console.log('   2. Wait for the transaction to confirm on Sepolia');
    console.log('   3. Then run this script again\n');
    process.exit(0);
  }

  // Get the latest event
  const latestEvent = events[events.length - 1];
  const { user, amount, nonce } = latestEvent.args as any;

  console.log('✅ Found lock event:');
  console.log(`   User: ${user}`);
  console.log(`   Amount: ${ethers.formatEther(amount)} TBT`);
  console.log(`   Nonce: ${nonce}\n`);

  // Create the message to sign (must match the contract's verification)
  const messageHash = ethers.solidityPackedKeccak256(
    ['address', 'uint256', 'uint256'],
    [user, amount, nonce]
  );

  console.log(`📝 Message Hash: ${messageHash}\n`);

  // Sign the message
  const signature = await relayerWallet.signMessage(ethers.getBytes(messageHash));
  console.log(`✍️  Signature: ${signature}\n`);

  // Connect to BridgeB on Amoy
  const bridgeB = new ethers.Contract(BRIDGE_B_ADDRESS, BRIDGE_B_ABI, relayerWallet);

  console.log('🚀 Calling mintWrapped on Amoy...\n');

  try {
    const tx = await bridgeB.mintWrapped(user, amount, nonce, signature);
    console.log(`📤 Transaction sent: ${tx.hash}`);
    console.log(`🔗 View on Amoy Explorer: https://amoy.polygonscan.com/tx/${tx.hash}\n`);

    console.log('⏳ Waiting for confirmation...\n');
    const receipt = await tx.wait();

    console.log('✅ Transaction confirmed!');
    console.log(`   Block: ${receipt.blockNumber}`);
    console.log(`   Gas Used: ${receipt.gasUsed.toString()}\n`);

    console.log('🎉 Success! WTBT tokens have been minted on Amoy!');
    console.log(`\n💡 You can now see your WTBT balance on the frontend by:`);
    console.log(`   1. Switching to Polygon Amoy network in MetaMask`);
    console.log(`   2. The balance should update automatically\n`);

  } catch (error: any) {
    console.error('❌ Error minting tokens:', error.message);

    if (error.message.includes('Invalid signature')) {
      console.log('\n💡 This usually means:');
      console.log('   - The relayer address in the contract is different');
      console.log('   - The signature format is incorrect');
    } else if (error.message.includes('Already minted')) {
      console.log('\n💡 These tokens have already been minted for this lock event');
    }

    process.exit(1);
  }
}

main().catch((error) => {
  console.error('Error:', error);
  process.exit(1);
});
