'use client';

import { useState, useEffect } from 'react';
import { useAccount, useBalance, useReadContract, useWriteContract, useWaitForTransactionReceipt, useSwitchChain } from 'wagmi';
import { parseUnits, formatUnits } from 'ethers';
import { CONTRACTS, BLOCK_EXPLORERS } from '../config/contracts';
import { ERC20_ABI, BRIDGE_A_ABI, BRIDGE_B_ABI } from '../config/abis';

type Direction = 'sepolia-to-amoy' | 'amoy-to-sepolia';

export default function Bridge() {
  const { address, chainId } = useAccount();
  const { switchChain } = useSwitchChain();
  const [amount, setAmount] = useState('');
  const [direction, setDirection] = useState<Direction>('sepolia-to-amoy');
  const [status, setStatus] = useState('');
  const [txHash, setTxHash] = useState('');
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    setMounted(true);
  }, []);

  // Determine source and destination based on direction
  const isSepoliaToAmoy = direction === 'sepolia-to-amoy';
  const sourceChainId = isSepoliaToAmoy ? CONTRACTS.sepolia.chainId : CONTRACTS.amoy.chainId;
  const destChainId = isSepoliaToAmoy ? CONTRACTS.amoy.chainId : CONTRACTS.sepolia.chainId;

  const sourceTokenAddress = isSepoliaToAmoy ? CONTRACTS.sepolia.testToken : CONTRACTS.amoy.wrappedToken;
  const bridgeAddress = isSepoliaToAmoy ? CONTRACTS.sepolia.bridgeA : CONTRACTS.amoy.bridgeB;

  // Get token balance
  const { data: tokenBalance, isError: balanceError, isLoading: balanceLoading, error: balanceErrorDetails } = useReadContract({
    address: sourceTokenAddress as `0x${string}`,
    abi: ERC20_ABI,
    functionName: 'balanceOf',
    args: [address as `0x${string}`],
    chainId: sourceChainId,
  });

  // Get token symbol
  const { data: tokenSymbol } = useReadContract({
    address: sourceTokenAddress as `0x${string}`,
    abi: ERC20_ABI,
    functionName: 'symbol',
    chainId: sourceChainId,
  });

  // Get allowance
  const { data: allowance, refetch: refetchAllowance } = useReadContract({
    address: sourceTokenAddress as `0x${string}`,
    abi: ERC20_ABI,
    functionName: 'allowance',
    args: [address as `0x${string}`, bridgeAddress as `0x${string}`],
    chainId: sourceChainId,
  });

  // Contract write hooks
  const { writeContract: approve, data: approveData, error: approveError } = useWriteContract();
  const { writeContract: bridge, data: bridgeData, error: bridgeError } = useWriteContract();

  // Wait for transactions
  const { isLoading: isApproving, isSuccess: approveSuccess, error: approveReceiptError } = useWaitForTransactionReceipt({ hash: approveData });
  const { isLoading: isBridging, isSuccess: bridgeSuccess, error: bridgeReceiptError } = useWaitForTransactionReceipt({ hash: bridgeData });

  // Handle errors
  useEffect(() => {
    if (approveError) {
      setStatus(`Approval error: ${approveError.message}`);
    }
    if (approveReceiptError) {
      setStatus(`Approval receipt error: ${approveReceiptError.message}`);
    }
  }, [approveError, approveReceiptError]);

  // Handle approval success
  useEffect(() => {
    if (approveSuccess && approveData) {
      setStatus('Tokens approved! Refreshing allowance...');
      // Refetch allowance after approval
      setTimeout(async () => {
        await refetchAllowance();
        setStatus('Tokens approved! You can now bridge.');
      }, 2000);
    }
  }, [approveSuccess, approveData, refetchAllowance]);

  // Handle bridge success
  useEffect(() => {
    if (bridgeSuccess && bridgeData) {
      setStatus('Bridge transaction successful!');
      setTxHash(bridgeData);
      setAmount('');
    }
  }, [bridgeSuccess, bridgeData]);

  const handleApprove = async () => {
    if (!amount || !address) return;

    try {
      setStatus('Approving tokens...');
      const amountInWei = parseUnits(amount, 18);

      approve({
        address: sourceTokenAddress as `0x${string}`,
        abi: ERC20_ABI,
        functionName: 'approve',
        args: [bridgeAddress, amountInWei],
        chainId: sourceChainId,
      });
    } catch (error: any) {
      setStatus(`Error: ${error.message}`);
    }
  };

  const handleBridge = async () => {
    if (!amount || !address) return;

    try {
      setStatus('Initiating bridge transaction...');
      const amountInWei = parseUnits(amount, 18);

      if (chainId !== sourceChainId) {
        setStatus('Switching network...');
        await switchChain({ chainId: sourceChainId });
      }

      if (isSepoliaToAmoy) {
        // Lock tokens on Sepolia
        bridge({
          address: CONTRACTS.sepolia.bridgeA as `0x${string}`,
          abi: BRIDGE_A_ABI,
          functionName: 'lock',
          args: [amountInWei, address],
          chainId: sourceChainId,
        });
      } else {
        // Burn tokens on Amoy
        bridge({
          address: CONTRACTS.amoy.bridgeB as `0x${string}`,
          abi: BRIDGE_B_ABI,
          functionName: 'burn',
          args: [amountInWei, address],
          chainId: sourceChainId,
        });
      }
    } catch (error: any) {
      setStatus(`Error: ${error.message}`);
    }
  };

  const needsApproval = () => {
    // For Amoy → Sepolia (burn), no approval needed - BridgeB has BURNER_ROLE
    if (!isSepoliaToAmoy) return false;

    if (!amount) return false;
    try {
      const amountInWei = parseUnits(amount, 18);
      const currentAllowance = allowance ? BigInt(allowance.toString()) : BigInt(0);
      return currentAllowance < BigInt(amountInWei.toString());
    } catch {
      return false;
    }
  };

  const handleMaxClick = () => {
    if (tokenBalance) {
      setAmount(formatUnits(tokenBalance.toString(), 18));
    }
  };

  const switchDirection = () => {
    setDirection(prev => prev === 'sepolia-to-amoy' ? 'amoy-to-sepolia' : 'sepolia-to-amoy');
    setAmount('');
    setStatus('');
  };

  const getExplorerLink = (hash: string) => {
    return `${BLOCK_EXPLORERS[sourceChainId as keyof typeof BLOCK_EXPLORERS]}/tx/${hash}`;
  };

  if (!mounted) {
    return (
      <div className="max-w-md mx-auto mt-10 p-6 bg-white rounded-lg shadow-xl">
        <h2 className="text-2xl font-bold mb-6 text-center text-gray-800">
          Cross-Chain Bridge
        </h2>
        <div className="text-center text-gray-500 py-8">
          Loading bridge interface...
        </div>
      </div>
    );
  }

  return (
    <div className="max-w-md mx-auto mt-10 p-6 bg-white rounded-lg shadow-xl">
      <h2 className="text-2xl font-bold mb-6 text-center text-gray-800">
        Cross-Chain Bridge
      </h2>

      {/* Direction Toggle */}
      <div className="mb-6">
        <div className="flex items-center justify-between p-4 bg-gray-50 rounded-lg">
          <div className="text-center flex-1">
            <div className="text-sm text-gray-600">From</div>
            <div className="font-bold text-lg">
              {isSepoliaToAmoy ? 'Sepolia' : 'Amoy'}
            </div>
            <div className="text-xs text-gray-500">
              {isSepoliaToAmoy ? 'TBT' : 'WTBT'}
            </div>
          </div>

          <button
            onClick={switchDirection}
            className="mx-4 p-2 bg-blue-500 text-white rounded-full hover:bg-blue-600 transition-colors"
            title="Switch direction"
          >
            <svg className="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4" />
            </svg>
          </button>

          <div className="text-center flex-1">
            <div className="text-sm text-gray-600">To</div>
            <div className="font-bold text-lg">
              {isSepoliaToAmoy ? 'Amoy' : 'Sepolia'}
            </div>
            <div className="text-xs text-gray-500">
              {isSepoliaToAmoy ? 'WTBT' : 'TBT'}
            </div>
          </div>
        </div>
      </div>

      {/* Amount Input */}
      <div className="mb-4">
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Amount
        </label>
        <div className="relative">
          <input
            type="number"
            value={amount}
            onChange={(e) => setAmount(e.target.value)}
            placeholder="0.0"
            className="w-full p-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
          />
          <button
            onClick={handleMaxClick}
            className="absolute right-3 top-3 text-sm text-blue-500 hover:text-blue-600 font-medium"
          >
            MAX
          </button>
        </div>
        <div className="mt-2 text-sm text-gray-600">
          Balance: {balanceLoading ? 'Loading...' : tokenBalance ? formatUnits(tokenBalance.toString(), 18) : '0'} {tokenSymbol?.toString()}
          {balanceError && <span className="text-red-500 ml-2">(Error loading balance)</span>}
          {chainId !== sourceChainId && <span className="text-yellow-600 ml-2">(Wrong network)</span>}
        </div>
      </div>

      {/* Action Buttons */}
      <div className="space-y-3">
        {chainId !== sourceChainId && (
          <button
            onClick={() => switchChain({ chainId: sourceChainId })}
            className="w-full py-3 bg-yellow-500 text-white rounded-lg font-medium hover:bg-yellow-600 transition-colors"
          >
            Switch to {isSepoliaToAmoy ? 'Sepolia' : 'Amoy'}
          </button>
        )}

        {needsApproval() && chainId === sourceChainId && (
          <button
            onClick={handleApprove}
            disabled={isApproving || !address}
            className="w-full py-3 bg-blue-500 text-white rounded-lg font-medium hover:bg-blue-600 transition-colors disabled:bg-gray-400 disabled:cursor-not-allowed"
          >
            {isApproving ? 'Approving...' : 'Approve Tokens'}
          </button>
        )}

        <button
          onClick={handleBridge}
          disabled={isBridging || !address || !amount || needsApproval() || chainId !== sourceChainId}
          className="w-full py-3 bg-green-500 text-white rounded-lg font-medium hover:bg-green-600 transition-colors disabled:bg-gray-400 disabled:cursor-not-allowed"
        >
          {isBridging ? 'Processing...' : `Bridge to ${isSepoliaToAmoy ? 'Amoy' : 'Sepolia'}`}
        </button>
      </div>

      {/* Status Messages */}
      {status && (
        <div className={`mt-4 p-3 rounded-lg ${
          status.includes('Error') ? 'bg-red-100 text-red-700' : 'bg-blue-100 text-blue-700'
        }`}>
          {status}
        </div>
      )}

      {txHash && (
        <div className="mt-4 p-3 bg-green-100 rounded-lg">
          <div className="text-sm text-green-700">
            Transaction submitted!{' '}
            <a
              href={getExplorerLink(txHash)}
              target="_blank"
              rel="noopener noreferrer"
              className="underline hover:text-green-800"
            >
              View on Explorer
            </a>
          </div>
        </div>
      )}

      {/* Debug Info */}
      <div className="mt-4 p-3 bg-yellow-50 rounded-lg text-xs text-gray-700 border border-yellow-200">
        <div className="font-medium mb-1">🔍 Debug Info:</div>
        <div>Connected Address: {address}</div>
        <div>Current Chain ID: {chainId}</div>
        <div>Expected Chain ID: {sourceChainId}</div>
        <div>Token Address: {sourceTokenAddress}</div>
        <div>Balance (raw): {tokenBalance?.toString() || 'null'}</div>
        <div>Allowance (raw): {allowance?.toString() || 'null'}</div>
        <div>Bridge Address: {bridgeAddress}</div>
        <div>Balance Loading: {balanceLoading ? 'Yes' : 'No'}</div>
        <div>Balance Error: {balanceError ? 'Yes' : 'No'}</div>
        <div>Approving: {isApproving ? 'Yes' : 'No'}</div>
        <div>Approve Hash: {approveData || 'none'}</div>
        {balanceErrorDetails && <div className="text-red-600">Error: {balanceErrorDetails.message}</div>}
      </div>

      {/* Info Box */}
      <div className="mt-4 p-4 bg-gray-50 rounded-lg text-sm text-gray-600">
        <div className="font-medium mb-2">ℹ️ Important Notes:</div>
        <ul className="list-disc list-inside space-y-1">
          <li>This is a testnet bridge (Sepolia ↔ Amoy)</li>
          {isSepoliaToAmoy ? (
            <>
              <li>Step 1: Approve TBT tokens for BridgeA</li>
              <li>Step 2: Lock tokens on Sepolia</li>
            </>
          ) : (
            <>
              <li>Step 1: Burn WTBT on Amoy (no approval needed)</li>
            </>
          )}
          <li>Step {isSepoliaToAmoy ? '3' : '2'}: Run relayer script to complete bridge</li>
        </ul>
      </div>
    </div>
  );
}
