import { ethers } from 'ethers';
import * as dotenv from 'dotenv';
import * as path from 'path';

// Load environment variables from the root .env file
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const SEPOLIA_RPC = 'https://ethereum-sepolia-rpc.publicnode.com';
const AMOY_RPC = 'https://rpc-amoy.polygon.technology';

const BRIDGE_A_ADDRESS = '0x18356973a4905B6E2313A1b29F448d3630b307C5';
const BRIDGE_B_ADDRESS = '0xbBa9FfF7D87bB847556F62E5b6E29Fc361105822';

// Event signature: Locked(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)
const BRIDGE_A_ABI = [
  'event Locked(address indexed user, uint256 amount, uint256 indexed nonce, address indexed destinationAddress)',
];

const BRIDGE_B_ABI = [
  'function mintWrapped(address user, uint256 amount, uint256 lockNonce, bytes memory signature)',
  'function sourceChainId() view returns (uint256)',
  'function relayer() view returns (address)',
  'function minBridgeAmount() view returns (uint256)',
  'function maxBridgeAmount() view returns (uint256)',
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
    console.error('❌ Please provide a transaction hash!');
    console.log('\nUsage: npm run relayer-tx <transaction-hash>');
    console.log('Example: npm run relayer-tx 0x77e724a121d633bb6ddf0254ead6d8b094f74ccab7a4464cab6fd22f6f489f85\n');
    process.exit(1);
  }

  console.log('🌉 Cross-Chain Bridge Relayer (By Transaction)\n');
  console.log('================================\n');

  // Connect to both networks
  const sepoliaProvider = new ethers.JsonRpcProvider(SEPOLIA_RPC);
  const amoyProvider = new ethers.JsonRpcProvider(AMOY_RPC);
  const relayerWallet = new ethers.Wallet(relayerPrivateKey, amoyProvider);

  console.log(`📝 Relayer Address: ${relayerWallet.address}\n`);
  console.log(`🔍 Looking up transaction: ${txHash}\n`);

  // Get transaction receipt
  const receipt = await sepoliaProvider.getTransactionReceipt(txHash);

  if (!receipt) {
    console.error('❌ Transaction not found or not confirmed yet!');
    process.exit(1);
  }

  console.log(`✅ Transaction found in block ${receipt.blockNumber}\n`);

  // Parse logs to find the Locked event
  const bridgeInterface = new ethers.Interface(BRIDGE_A_ABI);
  let lockedEvent = null;

  for (const log of receipt.logs) {
    if (log.address.toLowerCase() === BRIDGE_A_ADDRESS.toLowerCase()) {
      try {
        const parsed = bridgeInterface.parseLog({
          topics: log.topics as string[],
          data: log.data,
        });

        if (parsed && parsed.name === 'Locked') {
          lockedEvent = parsed;
          break;
        }
      } catch (e) {
        // Not the event we're looking for
        console.log('Parse error:', e);
      }
    }
  }

  if (!lockedEvent) {
    console.error('❌ No Locked event found in this transaction!');
    console.log('Make sure this is a valid lock transaction.\n');

    // Debug: show all logs
    console.log('Debug - Transaction logs:');
    for (const log of receipt.logs) {
      console.log(`  Address: ${log.address}`);
      console.log(`  Topics: ${log.topics.join(', ')}`);
      console.log(`  Data: ${log.data}\n`);
    }
    process.exit(1);
  }

  const { user, amount, nonce, destinationAddress } = lockedEvent.args;

  console.log('✅ Found lock event:');
  console.log(`   User: ${user}`);
  console.log(`   Amount: ${ethers.formatEther(amount)} TBT`);
  console.log(`   Nonce: ${nonce}`);
  console.log(`   Destination: ${destinationAddress}\n`);

  // Verify BridgeB settings
  const bridgeB = new ethers.Contract(BRIDGE_B_ADDRESS, BRIDGE_B_ABI, relayerWallet);

  const [contractRelayer, sourceChainId, minAmount, maxAmount] = await Promise.all([
    bridgeB.relayer(),
    bridgeB.sourceChainId(),
    bridgeB.minBridgeAmount(),
    bridgeB.maxBridgeAmount(),
  ]);

  console.log('📋 BridgeB Settings:');
  console.log(`   Relayer: ${contractRelayer}`);
  console.log(`   Source Chain ID: ${sourceChainId}`);
  console.log(`   Min Amount: ${ethers.formatEther(minAmount)} WTBT`);
  console.log(`   Max Amount: ${ethers.formatEther(maxAmount)} WTBT\n`);

  // Check if our relayer matches
  if (contractRelayer.toLowerCase() !== relayerWallet.address.toLowerCase()) {
    console.error('❌ Your relayer address does not match the contract relayer!');
    console.log(`   Your address: ${relayerWallet.address}`);
    console.log(`   Contract expects: ${contractRelayer}`);
    process.exit(1);
  }

  // Create the message to sign (must match the contract's verification)
  // BridgeB expects: keccak256(user, amount, lockNonce, sourceChainId)
  const messageHash = ethers.solidityPackedKeccak256(
    ['address', 'uint256', 'uint256', 'uint256'],
    [destinationAddress, amount, nonce, sourceChainId]
  );

  console.log(`📝 Message Hash: ${messageHash}\n`);

  // Sign the message (ethers automatically adds the Ethereum signed message prefix)
  const signature = await relayerWallet.signMessage(ethers.getBytes(messageHash));
  console.log(`✍️  Signature: ${signature}\n`);

  console.log('🚀 Calling mintWrapped on Amoy...\n');

  try {
    const tx = await bridgeB.mintWrapped(destinationAddress, amount, nonce, signature);
    console.log(`📤 Transaction sent: ${tx.hash}`);
    console.log(`🔗 View on Amoy Explorer: https://amoy.polygonscan.com/tx/${tx.hash}\n`);

    console.log('⏳ Waiting for confirmation...\n');
    const mintReceipt = await tx.wait();

    console.log('✅ Transaction confirmed!');
    console.log(`   Block: ${mintReceipt.blockNumber}`);
    console.log(`   Gas Used: ${mintReceipt.gasUsed.toString()}\n`);

    console.log('🎉 Success! WTBT tokens have been minted on Amoy!');
    console.log(`\n💡 You can now see your WTBT balance on the frontend by:`);
    console.log(`   1. Switching to Polygon Amoy network in MetaMask`);
    console.log(`   2. The balance should update automatically\n`);

  } catch (error: any) {
    console.error('❌ Error minting tokens:', error.message);

    if (error.message.includes('InvalidSignature')) {
      console.log('\n💡 This usually means:');
      console.log('   - The signature format/content is incorrect');
      console.log('   - Double check the message hash matches the contract expectation');
    } else if (error.message.includes('NonceAlreadyProcessed')) {
      console.log('\n💡 These tokens have already been minted for this lock event');
    } else if (error.message.includes('AmountBelowMinimum')) {
      console.log('\n💡 Amount is below the minimum bridge amount');
    } else if (error.message.includes('AmountAboveMaximum')) {
      console.log('\n💡 Amount exceeds the maximum bridge amount');
    }

    process.exit(1);
  }
}

main().catch((error) => {
  console.error('Error:', error);
  process.exit(1);
});
