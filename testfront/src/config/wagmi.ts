'use client';

import { http, createConfig } from 'wagmi';
import { sepolia, polygonAmoy } from 'wagmi/chains';
import { injected, walletConnect } from 'wagmi/connectors';

export const config = createConfig({
  chains: [sepolia, polygonAmoy],
  connectors: [
    injected(),
  ],
  transports: {
    [sepolia.id]: http('https://ethereum-sepolia-rpc.publicnode.com'),
    [polygonAmoy.id]: http('https://rpc-amoy.polygon.technology'),
  },
});
