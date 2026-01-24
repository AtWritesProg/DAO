'use client';

import { useState, useEffect } from 'react';
import { useAccount, useConnect, useDisconnect } from 'wagmi';
import Bridge from '../components/Bridge';

export default function Home() {
  const { address, isConnected } = useAccount();
  const { connect, connectors } = useConnect();
  const { disconnect } = useDisconnect();
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    setMounted(true);
  }, []);

  if (!mounted) {
    return (
      <main className="min-h-screen bg-gradient-to-br from-blue-50 to-indigo-100">
        <div className="container mx-auto px-4 py-8">
          <header className="flex justify-between items-center mb-8">
            <h1 className="text-3xl font-bold text-gray-800">
              🌉 Cross-Chain Bridge
            </h1>
            <div className="px-6 py-2 bg-gray-200 text-gray-400 rounded-lg font-medium">
              Loading...
            </div>
          </header>
        </div>
      </main>
    );
  }

  return (
    <main className="min-h-screen bg-gradient-to-br from-blue-50 to-indigo-100">
      <div className="container mx-auto px-4 py-8">
        {/* Header */}
        <header className="flex justify-between items-center mb-8">
          <h1 className="text-3xl font-bold text-gray-800">
            🌉 Cross-Chain Bridge
          </h1>

          {isConnected ? (
            <div className="flex items-center gap-4">
              <div className="text-sm text-gray-600">
                {address?.slice(0, 6)}...{address?.slice(-4)}
              </div>
              <button
                onClick={() => disconnect()}
                className="px-4 py-2 bg-red-500 text-white rounded-lg hover:bg-red-600 transition-colors"
              >
                Disconnect
              </button>
            </div>
          ) : (
            <button
              onClick={() => connectors[0] && connect({ connector: connectors[0] })}
              disabled={!connectors[0]}
              className="px-6 py-2 bg-blue-500 text-white rounded-lg hover:bg-blue-600 transition-colors font-medium disabled:bg-gray-400"
            >
              Connect Wallet
            </button>
          )}
        </header>

        {/* Main Content */}
        {isConnected ? (
          <Bridge />
        ) : (
          <div className="max-w-md mx-auto mt-20 p-8 bg-white rounded-lg shadow-xl text-center">
            <h2 className="text-2xl font-bold mb-4 text-gray-800">
              Welcome to the Bridge
            </h2>
            <p className="text-gray-600 mb-6">
              Connect your wallet to start bridging tokens between Sepolia and Polygon Amoy testnets.
            </p>
            <button
              onClick={() => connectors[0] && connect({ connector: connectors[0] })}
              disabled={!connectors[0]}
              className="px-8 py-3 bg-blue-500 text-white rounded-lg hover:bg-blue-600 transition-colors font-medium disabled:bg-gray-400"
            >
              Connect Wallet
            </button>
          </div>
        )}

        {/* Footer */}
        <footer className="mt-16 text-center text-gray-600 text-sm">
          <p>Testnet Bridge - Sepolia ↔ Polygon Amoy</p>
          <div className="mt-2 space-x-4">
            <a
              href="https://sepolia.etherscan.io"
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-blue-600"
            >
              Sepolia Explorer
            </a>
            <span>•</span>
            <a
              href="https://amoy.polygonscan.com"
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-blue-600"
            >
              Amoy Explorer
            </a>
          </div>
        </footer>
      </div>
    </main>
  );
}
