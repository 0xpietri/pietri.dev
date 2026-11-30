/// <reference types="vitest/config" />
import { readFileSync, realpathSync } from 'node:fs';
import react from '@vitejs/plugin-react';
import { defineConfig, searchForWorkspaceRoot } from 'vite';
import { skyDev } from './server/skyDev.ts';
import type { SiteData } from './src/ship/types.ts';

const site = JSON.parse(readFileSync('data/site.json', 'utf8')) as SiteData;
/** The shared sky package (`@origen/sky`, linked from the origen repository) lives outside. */
const skyPackage = realpathSync('node_modules/@origen/sky');

export default defineConfig({
  plugins: [react(), skyDev(site)],
  resolve: {
    // One copy of each, whichever folder imports them (the sky package has its own for tests).
    dedupe: ['three', 'react', 'react-dom', '@react-three/fiber'],
  },
  server: {
    port: 5174,
    fs: { allow: [searchForWorkspaceRoot(process.cwd()), skyPackage] },
  },
  preview: { port: 4174 },
  build: { target: 'es2022', chunkSizeWarningLimit: 1200 },
  test: {
    include: ['src/**/*.test.ts', 'tests/**/*.test.ts'],
    environment: 'node',
  },
});
