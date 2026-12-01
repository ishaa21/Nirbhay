require('dotenv').config();
const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const jwt = require('jsonwebtoken');
const db = require('../src/config/db');
const journeyRoutes = require('../src/routes/journeyRoutes');

const app = express();
app.use(express.json());
app.use('/api/journey', journeyRoutes);

describe('Live Journey Sharing Integration Tests', () => {
  let server;
  let baseUrl;
  let testUserId;
  let testToken;
  let contactId1;
  let contactId2;
  let manualJourneyId;
  let manualTrackingToken;
  let contactJourneyId;

  before(async () => {
    await new Promise((resolve) => {
      server = app.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        baseUrl = `http://127.0.0.1:${addr.port}`;
        resolve();
      });
    });

    const email = `journey_test_${Date.now()}@nirbhay.test`;
    const userRes = await db.query(
      `INSERT INTO users (full_name, email, phone, password_hash)
       VALUES ($1, $2, $3, $4)
       RETURNING id`,
      ['Ananya Sharma', email, `+9199${Math.floor(10000000 + Math.random() * 89999999)}`, 'hashed_pw']
    );
    testUserId = userRes.rows[0].id;
    testToken = jwt.sign({ userId: testUserId }, process.env.JWT_SECRET, { expiresIn: '1h' });

    const c1 = await db.query(
      `INSERT INTO emergency_contacts (user_id, name, phone, auto_alert)
       VALUES ($1, 'Mom', '+919876543210', true) RETURNING id`,
      [testUserId]
    );
    const c2 = await db.query(
      `INSERT INTO emergency_contacts (user_id, name, phone, auto_alert)
       VALUES ($1, 'Sister', '+919876543211', false) RETURNING id`,
      [testUserId]
    );
    contactId1 = c1.rows[0].id;
    contactId2 = c2.rows[0].id;
  });

  after(async () => {
    if (testUserId) {
      await db.query(`DELETE FROM journeys WHERE user_id = $1`, [testUserId]);
      await db.query(`DELETE FROM emergency_contacts WHERE user_id = $1`, [testUserId]);
      await db.query(`DELETE FROM users WHERE id = $1`, [testUserId]);
    }
    if (server) {
      await new Promise((resolve) => server.close(resolve));
    }
  });

  it('starts a manual journey with destination and unguessable token without notifying contacts', async () => {
    const res = await fetch(`${baseUrl}/api/journey`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${testToken}`,
      },
      body: JSON.stringify({
        shareMode: 'manual',
        destination: 'Indiranagar Metro',
        latitude: 12.9716,
        longitude: 77.5946,
      }),
    });

    assert.equal(res.status, 201);
    const body = await res.json();
    assert.equal(body.success, true);
    assert.equal(body.journey.share_mode, 'manual');
    assert.equal(body.journey.destination, 'Indiranagar Metro');
    assert.ok(body.journey.tracking_token.length >= 48);
    assert.equal(body.notifications.status, 'MANUAL_SHARE');

    manualJourneyId = body.journey.id;
    manualTrackingToken = body.journey.tracking_token;
  });

  it('prevents duplicate active journeys with 409 ACTIVE_JOURNEY_EXISTS', async () => {
    const res = await fetch(`${baseUrl}/api/journey`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${testToken}`,
      },
      body: JSON.stringify({ shareMode: 'manual' }),
    });

    assert.equal(res.status, 409);
    const body = await res.json();
    assert.equal(body.code, 'ACTIVE_JOURNEY_EXISTS');
  });

  it('uploads live coordinates and exposes only safe fields on public tracking endpoint', async () => {
    const locRes = await fetch(`${baseUrl}/api/journey/${manualJourneyId}/location`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${testToken}`,
      },
      body: JSON.stringify({
        latitude: 12.9784,
        longitude: 77.6408,
        accuracy: 11.5,
      }),
    });
    assert.equal(locRes.status, 200);

    const trackRes = await fetch(`${baseUrl}/api/journey/track/${manualTrackingToken}`);
    assert.equal(trackRes.status, 200);
    assert.equal(trackRes.headers.get('x-robots-tag'), 'noindex, nofollow');

    const trackData = await trackRes.json();
    assert.equal(trackData.active, true);
    assert.equal(trackData.userName, 'Ananya');
    assert.equal(trackData.destination, 'Indiranagar Metro');
    assert.equal(trackData.latitude, 12.9784);
    assert.equal(trackData.longitude, 77.6408);
    assert.equal(trackData.id, undefined);
    assert.equal(trackData.user_id, undefined);
    assert.equal(trackData.tracking_token, undefined);
  });

  it('revokes public tracking link and stops exposing coordinates', async () => {
    const revokeRes = await fetch(`${baseUrl}/api/journey/${manualJourneyId}/revoke`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${testToken}` },
    });
    assert.equal(revokeRes.status, 200);
    const revokeBody = await revokeRes.json();
    assert.equal(revokeBody.success, true);

    const trackRes = await fetch(`${baseUrl}/api/journey/track/${manualTrackingToken}`);
    assert.equal(trackRes.status, 410);
    const trackData = await trackRes.json();
    assert.equal(trackData.active, false);
    assert.equal(trackData.revoked, true);
    assert.equal(trackData.latitude, undefined);
    assert.equal(trackData.longitude, undefined);
  });

  it('starts a journey shared with selected emergency contacts and ends it cleanly', async () => {
    const startRes = await fetch(`${baseUrl}/api/journey`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${testToken}`,
      },
      body: JSON.stringify({
        shareMode: 'contacts',
        selectedContactIds: [contactId1, contactId2],
        destination: 'Home',
        latitude: 12.9352,
        longitude: 77.6245,
      }),
    });
    assert.equal(startRes.status, 201);
    const startBody = await startRes.json();
    assert.equal(startBody.journey.share_mode, 'contacts');
    assert.equal(startBody.notifications.recipients.length, 2);
    contactJourneyId = startBody.journey.id;
    const contactToken = startBody.journey.tracking_token;

    const endRes = await fetch(`${baseUrl}/api/journey/${contactJourneyId}/end`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${testToken}`,
      },
      body: JSON.stringify({ reason: 'COMPLETED' }),
    });
    assert.equal(endRes.status, 200);
    const endBody = await endRes.json();
    assert.equal(endBody.success, true);
    assert.equal(endBody.journey.status, 'COMPLETED');
    assert.ok(endBody.notifications);
    assert.equal(endBody.notifications.recipients.length, 2);

    const trackAfterEnd = await fetch(`${baseUrl}/api/journey/track/${contactToken}`);
    assert.equal(trackAfterEnd.status, 200);
    const afterData = await trackAfterEnd.json();
    assert.equal(afterData.active, false);
    assert.equal(afterData.status, 'COMPLETED');
    assert.equal(afterData.latitude, null);
    assert.equal(afterData.longitude, null);
  });
});
