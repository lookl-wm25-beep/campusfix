import { readFile } from 'node:fs/promises';
import { pool } from './db.js';
try {
  await pool.query(await readFile(new URL('../sql/001_initial.sql', import.meta.url), 'utf8'));
  console.log('CampusFix schema ready.');
} finally { await pool.end(); }
