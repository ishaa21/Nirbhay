require('dotenv').config();
const { test, describe } = require('node:test');
const assert = require('node:assert/strict');
const {
  buildAlertMessage,
  buildResolvedMessage,
} = require('../src/services/notificationService');

describe('SOS & Resolution SMS Messaging Tests', () => {
  test('buildAlertMessage formats natural, human SOS message with exact location and live tracking', () => {
    const msg = buildAlertMessage({
      activatedAt: new Date(),
      latitude: 28.6139,
      longitude: 77.2090,
      trackingUrl: 'https://nirbhay.app/track/sec_token_123',
      address: 'Connaught Place, New Delhi',
    });

    assert.ok(msg.includes("Hey, I need your help. I've triggered an SOS alert through NIRBHAY."));
    assert.ok(msg.includes("📍 My current location: Connaught Place, New Delhi"));
    assert.ok(msg.includes("🗺️ Track my live location: https://nirbhay.app/track/sec_token_123"));
    assert.ok(msg.includes("Please don't ignore this message. I may need you. ❤️"));
  });

  test('buildAlertMessage falls back to Google Maps link when address retrieval fails', () => {
    const msg = buildAlertMessage({
      activatedAt: new Date(),
      latitude: 12.9716,
      longitude: 77.5946,
      trackingUrl: 'https://nirbhay.app/track/token_blr',
      address: null,
    });

    assert.ok(msg.includes("Hey, I need your help."));
    assert.ok(msg.includes("📍 My current location: https://maps.google.com/?q=12.9716,77.5946"));
    assert.ok(msg.includes("🗺️ Track my live location: https://nirbhay.app/track/token_blr"));
    assert.ok(msg.includes("Please don't ignore this message. I may need you. ❤️"));
  });

  test('buildAlertMessage uses last known coordinates if live tracking is unavailable', () => {
    const msg = buildAlertMessage({
      activatedAt: new Date(),
      latitude: 19.0760,
      longitude: 72.8777,
      trackingUrl: null,
      address: null,
    });

    assert.ok(msg.includes("Hey, I need your help."));
    assert.ok(msg.includes("📍 My current location: https://maps.google.com/?q=19.076,72.8777"));
    assert.ok(msg.includes("🗺️ Track my live location: https://maps.google.com/?q=19.076,72.8777"));
    assert.ok(msg.includes("Please don't ignore this message. I may need you. ❤️"));
  });

  test('buildAlertMessage handles completely unavailable coordinates gracefully', () => {
    const msg = buildAlertMessage({
      activatedAt: new Date(),
      latitude: null,
      longitude: null,
      trackingUrl: null,
      address: null,
    });

    assert.ok(msg.includes("Hey, I need your help."));
    assert.ok(msg.includes("📍 My current location: Location unavailable"));
    assert.ok(msg.includes("🗺️ Track my live location: Location unavailable"));
    assert.ok(msg.includes("Please don't ignore this message. I may need you. ❤️"));
  });

  test('buildResolvedMessage formats warm, reassuring resolution message', () => {
    const msg = buildResolvedMessage({
      resolvedAt: new Date(),
      userName: 'Aanya',
    });

    assert.strictEqual(
      msg,
      `Hey! Just letting you know that I'm safe now. The SOS alert I sent earlier has been resolved.

Thank you for being there for me. I really appreciate you checking in. ❤️

Take care!`
    );
  });
});
