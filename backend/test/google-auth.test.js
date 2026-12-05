import { test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { OAuth2Client } from 'google-auth-library';
import { createApp } from '../src/app.js';

test('Google login verifies the school identity and automatically creates students', async t => {
  const previous = process.env.GOOGLE_CLIENT_ID;
  process.env.GOOGLE_CLIENT_ID = 'test-client.apps.googleusercontent.com';
  t.after(() => { if (previous === undefined) delete process.env.GOOGLE_CLIENT_ID; else process.env.GOOGLE_CLIENT_ID = previous; });
  let payload;
  let invalidSignature = false;
  let account = { id: 'student-id', email: 'alice@student.tarc.edu.my', role: 'student' };
  let sessions = 0;
  let created = 0;
  t.mock.method(OAuth2Client.prototype, 'verifyIdToken', async options => {
    assert.equal(options.audience, process.env.GOOGLE_CLIENT_ID);
    assert.equal(options.idToken, 'test-google-token');
    if (invalidSignature) throw new Error('Invalid signature');
    return { getPayload: () => payload };
  });
  const db = { query: async (sql, params) => {
    if (sql.startsWith('SELECT * FROM users')) {
      assert.equal(params[0], 'alice@student.tarc.edu.my');
      return { rows: account ? [account] : [] };
    }
    if (sql.startsWith('INSERT INTO sessions')) { sessions++; return { rows: [] }; }
    if (sql.startsWith('INSERT INTO users')) {
      created++;
      assert.equal(params[2], 'alice@student.tarc.edu.my');
      assert.equal(params[5], 'student');
      assert.match(params[3], /^[a-f0-9]+:[a-f0-9]+$/);
      account = { id: params[0], email: params[2], role: params[5], name: params[4], points: 0 };
      return { rows: [] };
    }
    throw new Error('Unexpected query');
  } };
  const app = createApp(db);
  const login = () => request(app).post('/auth/google').send({ id_token: 'test-google-token' });
  const valid = { email: 'alice@student.tarc.edu.my', email_verified: true, hd: 'student.tarc.edu.my' };
  for (const email of ['alice@gmail.com', 'alice@tarc.edu.my', 'alice@student.tarc.edu.my.evil.com', 'alice@evilstudent.tarc.edu.my', 'a@b@student.tarc.edu.my']) {
    payload = { ...valid, email };
    assert.equal((await login()).status, 403);
  }
  payload = { ...valid, email_verified: false };
  assert.equal((await login()).status, 401);
  payload = { ...valid, hd: undefined };
  assert.equal((await login()).status, 403);
  payload = { ...valid, hd: 'other.edu.my' };
  assert.equal((await login()).status, 403);
  payload = valid;
  invalidSignature = true;
  assert.equal((await login()).status, 401);
  invalidSignature = false;
  account = { ...account, role: 'staff' };
  assert.equal((await login()).status, 403);
  account = null;
  assert.equal(sessions, 0);
  assert.equal(created, 0);
  const first = await login();
  assert.equal(first.status, 200);
  assert.equal(first.body.user.role, 'student');
  assert.equal(first.body.user.points, 0);
  assert.equal(created, 1);
  payload = { ...valid, email: 'ALICE@STUDENT.TARC.EDU.MY' };
  const response = await login();
  assert.equal(response.status, 200);
  assert.ok(response.body.token);
  assert.equal(response.body.user.id, first.body.user.id);
  assert.equal(created, 1);
  assert.equal(sessions, 2);
});

