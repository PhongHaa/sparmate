import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// Build ra ../admin: Rust API phục vụ thư mục này tại /admin (Docker dev mount sẵn).
// `npm run dev`: http://localhost:5173/admin/, gọi API qua proxy tới :8080.
export default defineConfig({
  base: '/admin/',
  plugins: [react()],
  build: {
    outDir: '../admin',
    emptyOutDir: true,
    chunkSizeWarningLimit: 1600,
  },
  server: {
    port: 5173,
    proxy: {
      '/api': 'http://localhost:8080',
      '/uploads': 'http://localhost:8080',
    },
  },
});
