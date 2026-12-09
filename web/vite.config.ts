import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
export default defineConfig({
  plugins: [react()],
  server: { proxy: { '/api': { target: 'https://shopmate-workers.uw1o5j.workers.dev', changeOrigin: true, rewrite: (p) => p.replace(/^\/api/, '') } } },
});
