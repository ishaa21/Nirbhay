require('dotenv').config();
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const jwt = require('jsonwebtoken');
const db = require('../src/config/db');
const authRoutes = require('../src/routes/authRoutes');
const userRoutes = require('../src/routes/userRoutes');
const contactRoutes = require('../src/routes/contactRoutes');
const journeyRoutes = require('../src/routes/journeyRoutes');
const sosRoutes = require('../src/routes/sosRoutes');

const app = express();
app.use(express.json());
app.use('/api/auth', authRoutes);
app.use('/api/users', userRoutes);
app.use('/api/contacts', contactRoutes);
app.use('/api/journey', journeyRoutes);
app.use('/api/sos', sosRoutes);

describe('Security & Privacy Audit Tests', () => {
  let server;
  let baseUrl;
  let userAId;
  let userBId;
  let tokenA;
  let tokenB;
  let contactAId;
  let journeyAId;

  before(async () => {
    await new Promise((resolve) => {
      server = app.listen(0, '127.0.0.1', () => {
        baseUrl = `http://127.0.0.1:${server.address().port}`;
        resolve();
      });
    });

    const uA = await db.query(
      `INSERT INTO users (full_name, email, phone, password_hash)
       VALUES ('User Alpha', $1, '+919800000001', 'hashA') RETURNING id`,
      [`sec_a_${Date.now()}@nirbhay.test`]
    );
    const uB = await db.query(
      `INSERT INTO users (full_name, email, phone, password_hash)
       VALUES ('User Beta', $1, '+919800000002', 'hashB') RETURNING id`,
      [`sec_b_${Date.now()}@nirbhay.test`]
    );
    userAId = uA.rows[0].id;
    userBId = uB.rows[0].id;
    tokenA = jwt.sign({ userId: userAId }, process.env.JWT_SECRET, { expiresIn: '1h' });
    tokenB = jwt.sign({ userId: userBId }, process.env.JWT_SECRET, { expiresIn: '1h' });

    const cA = await db.query(
      `INSERT INTO emergency_contacts (user_id, name, phone, auto_alert)
       VALUES ($1, 'Alpha Contact', '+919800000099', true) RETURNING id`,
      [userAId]
    );
    contactAId = cA.rows[0].id;

    const jRes = await fetch(`${baseUrl}/api/journey`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${tokenA}`,
      },
      body: JSON.stringify({ shareMode: 'manual', latitude: 12.97, longitude: 77.59 }),
    });
    const jBody = await jRes.json();
    journeyAId = jBody.journey.id;
  });

  after(async () => {
    if (userAId) await db.query(`DELETE FROM users WHERE id = $1`, [userAId]);
    if (userBId) await db.query(`DELETE FROM users WHERE id = $1`, [userBId]);
    if (server) await new Promise((resolve) => server.close(resolve));
  });

  it('rejects unauthorized requests without JWT or with invalid/expired JWT', async () => {
    const noAuth = await fetch(`${baseUrl}/api/contacts`);
    assert.equal(noAuth.status, 401);

    const badJwt = await fetch(`${baseUrl}/api/journey/active`, {
      headers: { Authorization: 'Bearer invalid.jwt.token' },
    });
    assert.equal(badJwt.status, 401);

    const expiredJwt = jwt.sign({ userId: userAId }, process.env.JWT_SECRET, { expiresIn: '-10s' });
    const expRes = await fetch(`${baseUrl}/api/users/me`, {
      headers: { Authorization: `Bearer ${expiredJwt}` },
    });
    assert.equal(expRes.status, 401);
  });

  it('prevents IDOR access to another user journey (location upload, revoke)', async () => {
    const locAttempt = await fetch(`${baseUrl}/api/journey/${journeyAId}/location`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${tokenB}`,
      },
      body: JSON.stringify({ latitude: 12.98, longitude: 77.6 }),
    });
    assert.equal(locAttempt.status, 404);

    const revokeAttempt = await fetch(`${baseUrl}/api/journey/${journeyAId}/revoke`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${tokenB}` },
    });
    assert.equal(revokeAttempt.status, 404);
  });

  it('prevents IDOR access to another user emergency contacts', async () => {
    const listB = await fetch(`${baseUrl}/api/contacts`, {
      headers: { Authorization: `Bearer ${tokenB}` },
    });
    assert.equal(listB.status, 200);
    const bodyB = await listB.json();
    assert.equal(bodyB.contacts.some((c) => c.id === contactAId), false);

    const delAttempt = await fetch(`${baseUrl}/api/contacts/${contactAId}`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${tokenB}` },
    });
    assert.equal(delAttempt.status, 404);
  });

  it('rejects invalid and SQL-injection-like tracking tokens safely', async () => {
    const shortRes = await fetch(`${baseUrl}/api/journey/track/abc`);
    assert.equal(shortRes.status, 400);

    const sqliRes = await fetch(
      `${baseUrl}/api/journey/track/${encodeURIComponent("' OR '1'='1' -- paddingtoken")}`
    );
    assert.equal(sqliRes.status, 404);
  });

  it('rejects unauthenticated SMS gateway webhook calls when secret is unset or invalid', async () => {
    const prevSecret = process.env.SMS_GATEWAY_WEBHOOK_SECRET;
    delete process.env.SMS_GATEWAY_WEBHOOK_SECRET;
    try {
      const noSecretRes = await fetch(`${baseUrl}/api/sos/webhook/sms-gateway`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ event: 'sms:sent' }),
      });
      assert.equal(noSecretRes.status, 503);

      process.env.SMS_GATEWAY_WEBHOOK_SECRET = 'test_webhook_secret';
      const badSigRes = await fetch(`${baseUrl}/api/sos/webhook/sms-gateway`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-signature': 'deadbeef',
          'x-timestamp': String(Date.now()),
        },
        body: JSON.stringify({ event: 'sms:sent' }),
      });
      assert.equal(badSigRes.status, 401);
    } finally {
      if (prevSecret !== undefined) process.env.SMS_GATEWAY_WEBHOOK_SECRET = prevSecret;
      else delete process.env.SMS_GATEWAY_WEBHOOK_SECRET;
    }
  });

  it('enforces rate limiting on auth login endpoint', async () => {
    let got429 = false;
    for (let i = 0; i < 25; i++) {
      const res = await fetch(`${baseUrl}/api/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: 'nonexistent@nirbhay.test', password: 'wrongpassword' }),
      });
      if (res.status === 429) {
        got429 = true;
        break;
      }
    }
    assert.equal(got429, true);
  });

  it('allows user to delete account and cascades personal data removal', async () => {
    const delRes = await fetch(`${baseUrl}/api/users/me`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${tokenB}` },
    });
    assert.equal(delRes.status, 200);
    const delBody = await delRes.json();
    assert.equal(delBody.success, true);

    const profileAfter = await fetch(`${baseUrl}/api/users/me`, {
      headers: { Authorization: `Bearer ${tokenB}` },
    });
    assert.equal(profileAfter.status, 404);
  });
});
