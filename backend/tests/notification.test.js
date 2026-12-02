require('dotenv').config();
const { test, describe } = require('node:test');
const assert = require('node:assert/strict');
const {
  buildAlertMessage,
  buildResolvedMessage,
} = require('../src/services/notificationService');

describe('SOS & Resolution SMS Messaging Tests', () => {
  test('buildAlertMessage formats exact active SOS message with timestamp, Google Maps link, and tracking URL', () => {
    const activatedAt = new Date('2026-12-02T03:30:00.000Z');
    const msg = buildAlertMessage({
      activatedAt,
      latitude: 28.6139,
      longitude: 77.2090,
      trackingUrl: 'https://nirbhay-9d5i.onrender.com/track/sec_token_123',
      address: 'Connaught Place, New Delhi',
    });

    assert.ok(msg.startsWith('🚨 EMERGENCY SOS – I NEED HELP!'));
    assert.ok(msg.includes("I have activated an SOS alert through NIRBHAY. I'm in an emergency situation and may need immediate assistance."));
    assert.ok(msg.includes('🕒 Time:'));
    assert.ok(msg.includes('📍 My Current Location:\nhttps://maps.google.com/?q=28.6139,77.209'));
    assert.ok(msg.includes('🛰️ Live Location Tracking:\nhttps://nirbhay-9d5i.onrender.com/track/sec_token_123'));
    assert.ok(msg.includes('Please check my location and contact me as soon as possible. If I cannot respond, please arrange help immediately.'));
  });

  test('buildAlertMessage handles unavailable coordinates and tracking URL without inventing values', () => {
    const msg = buildAlertMessage({
      activatedAt: new Date('2026-12-02T03:30:00.000Z'),
      latitude: null,
      longitude: null,
      trackingUrl: null,
    });

    assert.ok(msg.includes('📍 My Current Location:\nLocation unavailable'));
    assert.ok(msg.includes('🛰️ Live Location Tracking:\nLive tracking unavailable'));
    assert.ok(!msg.includes('maps.google.com'));
  });

  test('buildResolvedMessage formats exact resolved SOS message with last shared coordinates and no tracking URL', () => {
    const resolvedAt = new Date('2026-12-02T04:00:00.000Z');
    const msg = buildResolvedMessage({
      resolvedAt,
      userName: 'Aanya',
      latitude: 12.9716,
      longitude: 77.5946,
    });

    assert.ok(msg.startsWith('✅ SOS ALERT RESOLVED'));
    assert.ok(msg.includes('My emergency alert has been marked as resolved through NIRBHAY. I am safe now, and immediate assistance is no longer required.'));
    assert.ok(msg.includes('🕒 Resolved At:'));
    assert.ok(msg.includes('📍 Last Shared Location:\nhttps://maps.google.com/?q=12.9716,77.5946'));
    assert.ok(msg.includes('Thank you for checking on me and being there when I needed help. ❤️'));
    assert.ok(msg.includes('No further emergency response is required for this alert.'));
    assert.ok(!msg.includes('/track/'));
  });

  test('buildResolvedMessage handles unavailable last shared coordinates gracefully', () => {
    const msg = buildResolvedMessage({
      resolvedAt: new Date('2026-12-02T04:00:00.000Z'),
      userName: 'Aanya',
      latitude: null,
      longitude: null,
    });

    assert.ok(msg.includes('📍 Last Shared Location:\nLocation unavailable'));
  });
});
