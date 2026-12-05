import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import multer from 'multer';
import { randomUUID } from 'node:crypto';
import { resolve } from 'node:path';
import { OAuth2Client } from 'google-auth-library';
import { transaction } from './db.js';
import { hashPassword, verifyPassword, tokenHash, newToken, fail, field, uuid, positiveId, photo } from './security.js';

const safeUser = u => ({ id:u.id, university_id:u.university_id, email:u.email, name:u.name, role:u.role, phone:u.phone, department:u.department, points:u.points });
const asyncRoute = fn => (req,res,next) => Promise.resolve(fn(req,res,next)).catch(next);
const upload = multer({ storage:multer.memoryStorage(), limits:{fileSize:5*1024*1024, files:2, fields:12} });
const reportSelect = `SELECT r.*, c.name AS category, l.name AS location, s.name AS student_name,
  staff.name AS staff_name, ARRAY(SELECT kind FROM report_photos p WHERE p.report_id=r.id) AS photos
  FROM reports r JOIN categories c ON c.id=r.category_id JOIN locations l ON l.id=r.location_id
  JOIN users s ON s.id=r.student_id LEFT JOIN users staff ON staff.id=r.assigned_staff_id`;
export async function sessionUser(db, token) {
  if (!token || token.length > 200) return null;
  return (await db.query(`SELECT u.* FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token_hash=$1 AND s.expires_at>now()`,[tokenHash(token)])).rows[0];
}
export function createApp(db, publish = () => {}, revoke = () => {}) {
  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  if (process.env.LOCAL_WEB_PREVIEW === '1') {
    // Serve the compiled phone preview separately from Chrome's debug runtime.
    // GIS needs to retain window.opener to return credentials from its popup.
    app.use('/mobile', helmet.crossOriginOpenerPolicy({ policy: 'same-origin-allow-popups' }));
    app.use('/mobile', helmet.contentSecurityPolicy({ directives: {
      defaultSrc: ["'self'"],
      // mobile_scanner loads its Safari fallback decoder and WASM from jsDelivr.
      scriptSrc: ["'self'", "'wasm-unsafe-eval'", 'https://accounts.google.com', 'https://www.gstatic.com', 'https://cdn.jsdelivr.net/npm/zxing-wasm@3.1.6/'],
      styleSrc: ["'self'", "'unsafe-inline'", 'https://fonts.googleapis.com', 'https://accounts.google.com'],
      fontSrc: ["'self'", 'data:', 'https://fonts.gstatic.com'],
      imgSrc: ["'self'", 'data:', 'blob:', 'https:'],
      connectSrc: ["'self'", 'blob:', 'wss:', 'https://accounts.google.com', 'https://www.gstatic.com', 'https://cdn.jsdelivr.net/npm/zxing-wasm@3.1.6/', 'https://fastly.jsdelivr.net/npm/zxing-wasm@3.1.6/'],
      mediaSrc: ["'self'", 'blob:'],
      frameSrc: ['https://accounts.google.com'],
      workerSrc: ["'self'", 'blob:'],
    } }), express.static(resolve('../build/mobile-web'), { etag: false, maxAge: 0, setHeaders: res => res.set('Cache-Control','no-store') }));
  }
  if (process.env.LOCAL_CA_CERT_PATH) {
    app.get('/local-dev/campusfix-ca.cer', (_req,res) => {
      res.type('application/x-x509-ca-cert').sendFile(resolve(process.env.LOCAL_CA_CERT_PATH));
    });
  }
  const origins=(process.env.CORS_ORIGINS || 'http://localhost:5173,http://localhost:8080').split(',');
  app.use(cors({origin:origins}));
  app.use(express.json({limit:'32kb'}));
  app.use((_req,res,next)=>{res.set('Cache-Control','no-store');next();});
  app.get('/health',asyncRoute(async (_req,res)=>{await db.query('SELECT 1');res.json({status:'ok'});}));
  app.use('/auth',rateLimit({windowMs:15*60*1000,limit:60,standardHeaders:'draft-7',legacyHeaders:false}));
  const issueSession = async (user,res) => {
    const token=newToken();
    await db.query('INSERT INTO sessions(token_hash,user_id) VALUES($1,$2)',[tokenHash(token),user.id]);
    res.json({token,user:safeUser(user)});
  };
  app.post('/auth/login',asyncRoute(async(req,res)=>{
    const email=field(req.body.email,'Email').toLowerCase();
    const password=field(req.body.password,'Password',1,200);
    const user=(await db.query('SELECT * FROM users WHERE email=$1',[email])).rows[0];
    // Always perform a password derivation to reduce account enumeration through timing.
    const valid=await verifyPassword(password,user?.password_hash || `${'0'.repeat(32)}:${'0'.repeat(128)}`);
    if (!user || !valid || user.role!==req.body.role) fail(401,'Incorrect email, password or account type.');
    await issueSession(user,res);
  }));
  app.post('/auth/google',asyncRoute(async(req,res)=>{
    if (!process.env.GOOGLE_CLIENT_ID) fail(503,'Google sign-in has not been configured. Use your campus account password.');
    const ticket=await new OAuth2Client().verifyIdToken({idToken:field(req.body.id_token,'Google token',1,10000),audience:process.env.GOOGLE_CLIENT_ID}).catch(()=>fail(401,'Google sign-in could not be verified.'));
    const payload=ticket.getPayload();
    if (payload?.email_verified !== true || typeof payload.email !== 'string') fail(401,'A verified university email is required.');
    if (req.body.role && req.body.role !== 'student') fail(403,'Google sign-in is only available for students.');
    if (!/^[^@\s]+@student\.tarc\.edu\.my$/i.test(payload.email) || payload.hd?.toLowerCase() !== 'student.tarc.edu.my') {
      fail(403,'Google sign-in is only available for @student.tarc.edu.my student accounts.');
    }
    const email=payload.email.toLowerCase();
    let user=(await db.query('SELECT * FROM users WHERE email=$1',[email])).rows[0];
    if (!user) {
      const id=randomUUID();
      // Google-only accounts get an unknown random password, never the school password.
      const passwordHash=await hashPassword(newToken());
      const name=typeof payload.name==='string' && payload.name.trim() ? payload.name.trim().slice(0,120) : email.split('@')[0];
      await db.query('INSERT INTO users(id,university_id,email,password_hash,name,role) VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT(email) DO NOTHING',[id,`GOOGLE:${id}`,email,passwordHash,name,'student']);
      // A concurrent first login may have created the same account already.
      user=(await db.query('SELECT * FROM users WHERE email=$1',[email])).rows[0];
    }
    if (!user || user.role!=='student') fail(403,'Google sign-in is only available for student accounts.');
    await issueSession(user,res);
  }));
  app.use(asyncRoute(async(req,_res,next)=>{
    req.token=req.headers.authorization?.replace(/^Bearer /,'');
    req.user=await sessionUser(db,req.token);
    if (!req.user) fail(401,'Your session has expired. Please sign in again.');
    next();
  }));
  const role = expected => (req,_res,next) => { if(req.user.role!==expected) return next(Object.assign(new Error('Access denied.'),{status:403}));next(); };
  app.post('/auth/logout',asyncRoute(async(req,res)=>{await db.query('DELETE FROM sessions WHERE token_hash=$1',[tokenHash(req.token)]);revoke(req.user.id);res.sendStatus(204);}));
  app.get('/me',(req,res)=>res.json(safeUser(req.user)));
  app.patch('/me',asyncRoute(async(req,res)=>{
    const name=field(req.body.name,'Full name',2,100), phone=field(req.body.phone || '', 'Phone',0,30);
    const result=await db.query('UPDATE users SET name=$1,phone=$2 WHERE id=$3 RETURNING *',[name,phone,req.user.id]);
    res.json(safeUser(result.rows[0]));
  }));
  app.post('/me/password',asyncRoute(async(req,res)=>{
    const current=field(req.body.current_password,'Current password',1,200);
    const next=field(req.body.new_password,'New password',8,200);
    if (!await verifyPassword(current,req.user.password_hash)) fail(400,'Current password is incorrect.');
    const hashed=await hashPassword(next);
    await transaction(db,async c=>{
      await c.query('UPDATE users SET password_hash=$1 WHERE id=$2',[hashed,req.user.id]);
      await c.query('DELETE FROM sessions WHERE user_id=$1',[req.user.id]);
    });
    revoke(req.user.id);
    res.sendStatus(204);
  }));
  app.get('/catalog',asyncRoute(async(_req,res)=>{
    const categories=await db.query('SELECT * FROM categories ORDER BY name');
    const locations=await db.query('SELECT * FROM locations ORDER BY name');
    res.json({categories:categories.rows,locations:locations.rows});
  }));
  app.get('/locations/resolve',asyncRoute(async(req,res)=>{
    const code=field(req.query.code,'QR code',1,200);
    const location=(await db.query('SELECT * FROM locations WHERE qr_code=$1',[code])).rows[0];
    if (!location) fail(404,'This is not a registered campus location QR code.');
    res.json(location);
  }));
  const visible = (user,report) => user.role==='student' ? report.student_id===user.id : report.assigned_staff_id===user.id;
  async function getReport(user,id,client=db) {
    const report=(await client.query(`${reportSelect} WHERE r.id=$1`,[positiveId(id)])).rows[0];
    if (!report || !visible(user,report)) fail(404,'Report not found.');
    return report;
  }
  app.get('/reports',asyncRoute(async(req,res)=>{
    const col=req.user.role==='student'?'student_id':'assigned_staff_id';
    res.json((await db.query(`${reportSelect} WHERE r.${col}=$1 ORDER BY r.created_at DESC`,[req.user.id])).rows);
  }));
  app.get('/reports/:id',asyncRoute(async(req,res)=>{
    const report=await getReport(req.user,req.params.id);
    report.history=(await db.query('SELECT h.status,h.notes,h.created_at,u.name AS actor FROM report_history h JOIN users u ON u.id=h.actor_id WHERE report_id=$1 ORDER BY h.id',[report.id])).rows;
    res.json(report);
  }));
  async function savePhoto(c,id,kind,file) {
    const p=photo(file); if(!p) return;
    await c.query(`INSERT INTO report_photos(report_id,kind,mime_type,data) VALUES($1,$2,$3,$4)
      ON CONFLICT(report_id,kind) DO UPDATE SET mime_type=EXCLUDED.mime_type,data=EXCLUDED.data`,[id,kind,p.mime,p.data]);
  }
  app.post('/reports',role('student'),upload.single('photo'),asyncRoute(async(req,res)=>{
    const title=field(req.body.title,'Title',3,120), description=field(req.body.description,'Description',10,4000);
    const category=positiveId(req.body.category_id), location=uuid(req.body.location_id), key=uuid(req.body.submission_key,'submission key');
    photo(req.file);
    const id=await transaction(db,async c=>{
      await c.query('SELECT id FROM users WHERE id=$1 FOR UPDATE',[req.user.id]);
      const prior=(await c.query('SELECT id,student_id FROM reports WHERE submission_key=$1',[key])).rows[0];
      if(prior){if(prior.student_id!==req.user.id) fail(409,'Submission key already used.');return prior.id;}
      // Assign to the staff member with the fewest open jobs; serialize allocation.
      await c.query("SELECT id FROM users WHERE role='staff' ORDER BY id FOR UPDATE");
      const staff=(await c.query(`SELECT u.id FROM users u LEFT JOIN reports r ON r.assigned_staff_id=u.id AND r.status<>'completed'
        WHERE u.role='staff' GROUP BY u.id ORDER BY count(r.id),u.id LIMIT 1`)).rows[0];
      if(!staff) fail(503,'No maintenance team is configured. Please contact the campus office.');
      const r=(await c.query(`INSERT INTO reports(student_id,assigned_staff_id,title,category_id,location_id,description,submission_key)
        VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING id`,[req.user.id,staff.id,title,category,location,description,key])).rows[0];
      await savePhoto(c,r.id,'student',req.file);
      await c.query("INSERT INTO report_history(report_id,actor_id,status) VALUES($1,$2,'pending')",[r.id,req.user.id]);
      await c.query('UPDATE users SET points=points+10 WHERE id=$1',[req.user.id]);
      await c.query('INSERT INTO point_transactions(user_id,delta,report_id) VALUES($1,10,$2)',[req.user.id,r.id]);
      return r.id;
    });
    const report=await getReport(req.user,id);publish([report.student_id,report.assigned_staff_id]);res.status(201).json(report);
  }));
  app.patch('/reports/:id',role('student'),asyncRoute(async(req,res)=>{
    const title=field(req.body.title,'Title',3,120), description=field(req.body.description,'Description',10,4000);
    const report=await transaction(db,async c=>{
      const r=(await c.query('SELECT * FROM reports WHERE id=$1 FOR UPDATE',[positiveId(req.params.id)])).rows[0];
      if(!r || !visible(req.user,r)) fail(404,'Report not found.');
      if(r.status!=='pending') fail(409,'Only pending reports can be edited.');
      if(r.version!==Number(req.body.version)) fail(409,'This report changed. Reopen it and try again.');
      await c.query('UPDATE reports SET title=$1,description=$2,version=version+1,updated_at=now() WHERE id=$3',[title,description,r.id]);
      return r;
    });
    publish([report.student_id,report.assigned_staff_id]);res.json(await getReport(req.user,report.id));
  }));
  app.patch('/reports/:id/repair',role('staff'),upload.fields([{name:'before',maxCount:1},{name:'after',maxCount:1}]),asyncRoute(async(req,res)=>{
    const status=req.body.status, notes=field(req.body.progress_notes,'Progress notes',3,4000);
    if(!['in_progress','completed'].includes(status)) fail(400,'Invalid repair status.');
    const report=await transaction(db,async c=>{
      const r=(await c.query('SELECT * FROM reports WHERE id=$1 FOR UPDATE',[positiveId(req.params.id)])).rows[0];
      if(!r || !visible(req.user,r)) fail(404,'Report not found.');
      if(r.status==='completed') fail(409,'Completed repairs are read-only.');
      if(r.version!==Number(req.body.version)) fail(409,'This report changed. Reopen it and try again.');
      await savePhoto(c,r.id,'before',req.files?.before?.[0]);
      await savePhoto(c,r.id,'after',req.files?.after?.[0]);
      if(status==='completed') {
        const photos=(await c.query("SELECT kind FROM report_photos WHERE report_id=$1 AND kind IN ('before','after')",[r.id])).rows;
        if(photos.length!==2) fail(400,'Add both before and after photos to complete this repair.');
      }
      await c.query(`UPDATE reports SET status=$1,progress_notes=$2,updated_at=now(),version=version+1,
        completed_at=CASE WHEN $1='completed' THEN now() ELSE NULL END WHERE id=$3`,[status,notes,r.id]);
      await c.query('INSERT INTO report_history(report_id,actor_id,status,notes) VALUES($1,$2,$3,$4)',[r.id,req.user.id,status,notes]);
      return r;
    });
    publish([report.student_id,report.assigned_staff_id]);res.json(await getReport(req.user,report.id));
  }));
  app.get('/reports/:id/photos/:kind',asyncRoute(async(req,res)=>{
    const report=await getReport(req.user,req.params.id);
    const p=(await db.query('SELECT mime_type,data FROM report_photos WHERE report_id=$1 AND kind=$2',[report.id,req.params.kind])).rows[0];
    if(!p) fail(404,'Photo not found.');
    res.type(p.mime_type).send(Buffer.from(p.data));
  }));
  app.get('/rewards',role('student'),asyncRoute(async(req,res)=>{
    const rewards=(await db.query('SELECT * FROM rewards WHERE active ORDER BY id')).rows;
    const vouchers=(await db.query('SELECT d.id,d.code,d.redeemed_at,r.title,r.merchant FROM redemptions d JOIN rewards r ON r.id=d.reward_id WHERE user_id=$1 ORDER BY redeemed_at DESC',[req.user.id])).rows;
    res.json({points:req.user.points,rewards,vouchers});
  }));
  app.post('/rewards/:id/redeem',role('student'),asyncRoute(async(req,res)=>{
    const key=uuid(req.body.request_key,'request key'), rewardId=positiveId(req.params.id);
    const voucher=await transaction(db,async c=>{
      const user=(await c.query('SELECT points FROM users WHERE id=$1 FOR UPDATE',[req.user.id])).rows[0];
      const previous=(await c.query('SELECT * FROM redemptions WHERE request_key=$1',[key])).rows[0];
      if(previous){if(previous.user_id!==req.user.id || previous.reward_id!==rewardId) fail(409,'Request key already used.');return previous;}
      const reward=(await c.query('SELECT * FROM rewards WHERE id=$1 AND active',[rewardId])).rows[0];
      if(!reward) fail(404,'Reward not found.');
      if(user.points<reward.cost) fail(409,'You do not have enough points.');
      const id=randomUUID(),code=`CF-${newToken().slice(0,12).toUpperCase()}`;
      const result=(await c.query('INSERT INTO redemptions(id,user_id,reward_id,code,points_spent,request_key) VALUES($1,$2,$3,$4,$5,$6) RETURNING *',[id,req.user.id,reward.id,code,reward.cost,key])).rows[0];
      await c.query('UPDATE users SET points=points-$1 WHERE id=$2',[reward.cost,req.user.id]);
      await c.query('INSERT INTO point_transactions(user_id,delta,redemption_id) VALUES($1,$2,$3)',[req.user.id,-reward.cost,id]);
      return result;
    });
    publish([req.user.id]);res.status(201).json(voucher);
  }));
  app.use((_req,res)=>res.status(404).json({error:'Endpoint not found.'}));
  app.use((err,_req,res,_next)=>{
    let status=err.status || 500, message=err.message;
    if(err instanceof multer.MulterError){status=400;message=err.code==='LIMIT_FILE_SIZE'?'Photos must be 5 MB or smaller.':'Invalid photo upload.';}
    if(err.code==='23503'){status=400;message='Invalid category or location.';}
    if(err.code==='23505'){status=409;message='This record already exists.';}
    if(status>=500){console.error(err);message='The server could not complete this request. Please try again.';}
    res.status(status).json({error:message});
  });
  return app;
}

