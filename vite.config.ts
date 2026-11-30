import { defineConfig } from 'vite';

// base relativo para funcionar no GitHub Pages (/rpg-pixel/)
export default defineConfig({
  base: './',
  build: { outDir: 'dist', chunkSizeWarningLimit: 2000 },
});
