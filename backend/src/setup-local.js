import pg from 'pg';
import { randomBytes } from 'node:crypto';
import { access, writeFile } from 'node:fs/promises';
const envFile=new URL('../.env',import.meta.url);
let exists=false;
try{await access(envFile);exists=true;}catch{}
if(exists)throw new Error('An .env file already exists. Setup will not overwrite it.');
const client=new pg.Client({database:'postgres',connectionTimeoutMillis:5000});
try {
  await client.connect();
  const database=(await client.query("SELECT 1 FROM pg_database WHERE datname='campusfix'")).rows.length;
  const role=(await client.query("SELECT 1 FROM pg_roles WHERE rolname='campusfix_app'")).rows.length;
  if(database||role)throw new Error('Database campusfix or role campusfix_app already exists. Configure .env manually with the existing connection; no existing objects were changed.');
  const password=randomBytes(24).toString('hex');
  // Names are fixed and password contains only hex digits, never user-supplied SQL.
  await client.query(`CREATE ROLE campusfix_app LOGIN PASSWORD '${password}' NOSUPERUSER NOCREATEDB NOCREATEROLE`);
  await client.query('CREATE DATABASE campusfix OWNER campusfix_app');
  const url=new URL('postgresql://localhost/campusfix');
  url.hostname=process.env.PGHOST||'localhost';url.port=process.env.PGPORT||'5432';url.username='campusfix_app';url.password=password;
  const contents=`PORT=3000\nHOST=0.0.0.0\nDATABASE_URL=${url}\nCORS_ORIGINS=http://localhost:5173,http://127.0.0.1:5173,http://localhost:8080,http://127.0.0.1:8080\nGOOGLE_CLIENT_ID=\nSEED_PASSWORD=${randomBytes(12).toString('base64url')}\n`;
  await writeFile(envFile,contents,{flag:'wx',mode:0o600});
  console.log('Created isolated campusfix database and application role. Credentials saved only in backend/.env.');
} catch(error){
  console.error(`Setup failed: ${error.code || error.message}. Existing databases were not modified. If creation partially succeeded, configure its connection manually rather than rerunning setup.`);
  process.exitCode=1;
} finally {await client.end();}
