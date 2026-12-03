import { openDb } from './db.js';
import { buildApp } from './app.js';
const secret = process.env.JWT_SECRET;
if (!secret || secret.length < 32) throw new Error('JWT_SECRET (>=32 chars) is required');
const app = await buildApp(await openDb(process.env.DATA_DIR, process.env.DATABASE_URL), { jwtSecret: secret, rateLimit: true });
await app.listen({ port: Number(process.env.PORT ?? 3000), host: '0.0.0.0' });
