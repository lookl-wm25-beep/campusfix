import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { PGlite } from '@electric-sql/pglite';
import postgres from 'pg';
import request from 'supertest';
import { OAuth2Client } from 'google-auth-library';
import { createApp } from '../src/app.js';
import { hashPassword } from '../src/security.js';
import { deleteExpiredReports } from '../src/report-retention.js';

let pg,app,student,other,staff,outsider,location,report,testSchema;
const ids={student:randomUUID(),other:randomUUID(),staff:randomUUID(),outsider:randomUUID()};
const image=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
const password='CampusFixTest!42';
test('concurrent school Google logins create one student and preserve profile data',async t=>{
  const previous=process.env.GOOGLE_CLIENT_ID;
  process.env.GOOGLE_CLIENT_ID='google-test.apps.googleusercontent.com';
  t.after(()=>{if(previous===undefined)delete process.env.GOOGLE_CLIENT_ID;else process.env.GOOGLE_CLIENT_ID=previous;});
  const email='new.student@student.tarc.edu.my';
  t.mock.method(OAuth2Client.prototype,'verifyIdToken',async()=>({getPayload:()=>({email,email_verified:true,hd:'student.tarc.edu.my',name:'New Student'})}));
  const googleLogin=()=>request(app).post('/auth/google').send({id_token:'verified-test-token'});
  const results=await Promise.all([googleLogin(),googleLogin()]);
  for(const result of results){assert.equal(result.status,200,JSON.stringify(result.body));assert.equal(result.body.user.role,'student');assert.equal(result.body.user.points,0);assert.ok(result.body.token);}
  assert.equal(results[0].body.user.id,results[1].body.user.id);
  assert.equal((await pg.query('SELECT * FROM users WHERE email=$1',[email])).rows.length,1);
  await pg.query('UPDATE users SET points=20,name=$1 WHERE email=$2',['Edited Name',email]);
  const returning=await googleLogin();
  assert.equal(returning.status,200);
  assert.equal(returning.body.user.points,20);
  assert.equal(returning.body.user.name,'Edited Name');
});
before(async()=>{
  const sql=await readFile(new URL('../sql/001_initial.sql',import.meta.url),'utf8');
  if(process.env.TEST_POSTGRES==='1') {
    pg=new postgres.Client({connectionString:process.env.DATABASE_URL});await pg.connect();
    testSchema=`campusfix_test_${randomUUID().replaceAll('-','')}`;
    await pg.query(`CREATE SCHEMA ${testSchema}`);
    await pg.query(`SET search_path TO ${testSchema}`);
    await pg.query(sql);
  } else {pg=new PGlite();await pg.exec(sql);}
  const db={query:(...args)=>pg.query(...args),connect:async()=>({query:(...args)=>pg.query(...args),release(){}})};
  app=createApp(db);
  const hash=await hashPassword(password);
  for(const [name,id]of Object.entries(ids))await pg.query('INSERT INTO users(id,university_id,email,password_hash,name,role) VALUES($1,$2,$3,$4,$5,$6)',[id,name,`${name}@campus.edu`,hash,name,['staff','outsider'].includes(name)?'staff':'student']);
  location=randomUUID();await pg.query('INSERT INTO locations VALUES($1,$2,$3)',[location,'Block A, Room A101','CAMPUSFIX:A101']);
  await pg.query("INSERT INTO categories(name) VALUES('Electrical')");
  await pg.query("INSERT INTO rewards(merchant,title,cost) VALUES('Canteen','RM5 Voucher',50)");
  async function login(name){const res=await request(app).post('/auth/login').send({email:`${name}@campus.edu`,password,role:['staff','outsider'].includes(name)?'staff':'student'});assert.equal(res.status,200);return res.body.token;}
  student=await login('student');other=await login('other');staff=await login('staff');outsider=await login('outsider');
});
after(async()=>{
  if(testSchema){await pg.query(`DROP SCHEMA ${testSchema} CASCADE`);await pg.end();}
  else if(pg)await pg.close();
});
const auth=token=>({Authorization:`Bearer ${token}`});
function submission(key){return request(app).post('/reports').set(auth(student)).field('title','Broken classroom light').field('description','The classroom light is flickering.').field('category_id','1').field('location_id',location).field('submission_key',key);}
test('authentication rejects wrong role and missing session',async()=>{
  assert.equal((await request(app).get('/reports')).status,401);
  assert.equal((await request(app).post('/auth/login').send({email:'student@campus.edu',password,role:'staff'})).status,401);
});
test('report submission is atomic and idempotent; awards exactly 10 points',async()=>{
  const key=randomUUID();let res=await submission(key).attach('photo',image,'issue.png');assert.equal(res.status,201,JSON.stringify(res.body));report=res.body;
  // Assignment depends on stable UUID ordering, so normalize fixture ownership for later tests.
  await pg.query('UPDATE reports SET assigned_staff_id=$1 WHERE id=$2',[ids.staff,report.id]);
  res=await submission(key);assert.equal(res.status,201);assert.equal(res.body.id,report.id);
  assert.equal((await request(app).get('/me').set(auth(student))).body.points,10);
  assert.equal((await pg.query('SELECT count(*)::int AS count FROM point_transactions')).rows[0].count,1);
});
test('other students and unassigned staff cannot read reports or photos',async()=>{
  const ownPhoto=await request(app).get(`/reports/${report.id}/photos/student`).set(auth(student));
  assert.equal(ownPhoto.status,200);assert.deepEqual(ownPhoto.body,image);
  for(const token of [other,outsider]){assert.equal((await request(app).get(`/reports/${report.id}`).set(auth(token))).status,404);assert.equal((await request(app).get(`/reports/${report.id}/photos/student`).set(auth(token))).status,404);}
  assert.equal((await request(app).get('/reports').set(auth(other))).body.length,0);
  assert.equal((await request(app).get('/rewards').set(auth(staff))).status,403);
});
test('invalid photo rejects the entire report and points award',async()=>{
  const res=await submission(randomUUID()).attach('photo',Buffer.from('not an image'),'bad.png');assert.equal(res.status,400);
  assert.equal((await request(app).get('/me').set(auth(student))).body.points,10);
});
test('repair requires assignment, version and before/after evidence',async()=>{
  let res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(outsider)).field('status','in_progress').field('progress_notes','Inspecting the light').field('version','1');assert.equal(res.status,404);
  res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(staff)).field('status','completed').field('progress_notes','Replaced the light').field('version','1');assert.equal(res.status,400);
  res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(staff)).field('status','in_progress').field('progress_notes','Inspecting the light').field('version','1').attach('before',image,'before.png');assert.equal(res.status,200,JSON.stringify(res.body));assert.equal(res.body.version,2);
  res=await request(app).patch(`/reports/${report.id}`).set(auth(student)).send({title:'Changed title',description:'Changed problem description',version:2});assert.equal(res.status,409);
  res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(staff)).field('status','completed').field('progress_notes','Replaced the light').field('version','1').attach('after',image,'after.png');assert.equal(res.status,409);
  res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(staff)).field('status','completed').field('progress_notes','Replaced the light').field('version','2').attach('after',image,'after.png');assert.equal(res.status,200,JSON.stringify(res.body));assert.ok(res.body.completed_at);
  res=await request(app).patch(`/reports/${report.id}/repair`).set(auth(staff)).field('status','in_progress').field('progress_notes','Reopen repair').field('version','3');assert.equal(res.status,409);
});
test('rewards cannot overspend and retry cannot charge twice',async()=>{
  let res=await request(app).post('/rewards/1/redeem').set(auth(student)).send({request_key:randomUUID()});assert.equal(res.status,409);
  for(let i=0;i<4;i++)assert.equal((await submission(randomUUID())).status,201);
  const key=randomUUID();res=await request(app).post('/rewards/1/redeem').set(auth(student)).send({request_key:key});assert.equal(res.status,201);const code=res.body.code;
  res=await request(app).post('/rewards/1/redeem').set(auth(student)).send({request_key:key});assert.equal(res.body.code,code);
  const rewards=(await request(app).get('/rewards').set(auth(student))).body;assert.equal(rewards.points,0);assert.equal(rewards.vouchers.length,1);
  assert.equal((await request(app).post('/rewards/1/redeem').set(auth(student)).send({request_key:randomUUID()})).status,409);
});
test('QR codes resolve only registered locations; role cannot be changed via profile',async()=>{
  assert.equal((await request(app).get('/locations/resolve?code=CAMPUSFIX%3AA101').set(auth(student))).body.id,location);
  assert.equal((await request(app).get('/locations/resolve?code=FAKE').set(auth(student))).status,404);
  const res=await request(app).patch('/me').set(auth(student)).send({name:'New Name',phone:'123',role:'staff',points:9000});assert.equal(res.status,200);assert.equal(res.body.role,'student');assert.equal(res.body.points,0);
});
test('password change invalidates sessions and rejects old credentials',async()=>{
  const res=await request(app).post('/me/password').set(auth(student)).send({current_password:password,new_password:'NewPassword42!'});assert.equal(res.status,204);
  assert.equal((await request(app).get('/me').set(auth(student))).status,401);
  assert.equal((await request(app).post('/auth/login').send({email:'student@campus.edu',password,role:'student'})).status,401);
});

test('retention deletes only expired completed reports and preserves balances and vouchers',async()=>{
  const db={connect:async()=>({query:(...args)=>pg.query(...args),release(){}})};
  const balance=(await pg.query('SELECT points FROM users WHERE id=$1',[ids.student])).rows[0].points;
  const vouchers=(await pg.query('SELECT count(*)::int AS n FROM redemptions')).rows[0].n;
  assert.equal((await deleteExpiredReports(db)).length,0);
  await pg.query("UPDATE reports SET completed_at=now()-interval '23 hours 59 minutes' WHERE id=$1",[report.id]);
  assert.equal((await deleteExpiredReports(db)).length,0);
  await pg.query("UPDATE reports SET created_at=now()-interval '3 days' WHERE status='pending'");
  await pg.query("UPDATE reports SET completed_at=now()-interval '24 hours' WHERE id=$1",[report.id]);
  const deleted=await deleteExpiredReports(db);
  assert.deepEqual(deleted.map(r=>r.id),[report.id]);
  for(const table of ['reports','report_history','report_photos','point_transactions']) {
    const column=table==='reports'?'id':'report_id';
    assert.equal((await pg.query(`SELECT count(*)::int AS n FROM ${table} WHERE ${column}=$1`,[report.id])).rows[0].n,0);
  }
  assert.equal((await pg.query("SELECT count(*)::int AS n FROM reports WHERE status='pending'")).rows[0].n,4);
  assert.equal((await pg.query('SELECT points FROM users WHERE id=$1',[ids.student])).rows[0].points,balance);
  assert.equal((await pg.query('SELECT count(*)::int AS n FROM redemptions')).rows[0].n,vouchers);
  assert.equal((await deleteExpiredReports(db)).length,0);
});
