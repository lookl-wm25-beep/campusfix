import { randomUUID } from 'node:crypto';
import { pool, transaction } from './db.js';
import { hashPassword } from './security.js';
const password=process.env.SEED_PASSWORD;
if(!password || password.length<8) throw new Error('Set SEED_PASSWORD to at least 8 characters before seeding.');
try {
  const hash=await hashPassword(password);
  await transaction(pool,async c=>{
    for(const u of [
      ['ST20250123','tarumt@student.edu.my','Nur Aina Hassan','student','+60 12-345 6789',''],
      ['MS002','daniel@tarc.edu.my','Daniel Tan','staff','+60 12-665 1902','Plumbing & General Maintenance']
    ]) await c.query('INSERT INTO users(id,university_id,email,name,role,phone,department,password_hash) VALUES($1,$2,$3,$4,$5,$6,$7,$8) ON CONFLICT(email) DO NOTHING',[randomUUID(),...u,hash]);
    for(const name of ['Air Conditioner','Plumbing','Electrical','Furniture','Other']) await c.query('INSERT INTO categories(name) VALUES($1) ON CONFLICT DO NOTHING',[name]);
    for(const [name,code] of [['Block A, Room A101','CAMPUSFIX:A101'],['Block B, Toilet','CAMPUSFIX:B-TOILET'],['Block C, Room C202','CAMPUSFIX:C202'],['Block B, Room B204','CAMPUSFIX:B204']]) await c.query('INSERT INTO locations(id,name,qr_code) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[randomUUID(),name,code]);
    for(const merchant of ['YumYum Canteen','Redbrick']) for(const [value,cost] of [[5,50],[10,100]]) await c.query('INSERT INTO rewards(merchant,title,cost) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[merchant,`RM${value} Discount Voucher`,cost]);
  });
  console.log('Demo accounts, locations, categories and rewards ready. Existing passwords unchanged.');
} finally { await pool.end(); }
