/**
 * Unit tests for DEVICE-mode SOS SMS preparation (no real SMS, no DB).
 */
const smsGateway = require('./src/services/smsGatewayService');
const { buildAlertMessage } = require('./src/services/notificationService');
const { getSmsDispatchMode } = require('./src/services/smsDispatchMode');

console.log('=== Nirbhay Device SMS Unit Tests ===\n');

let passed = 0;
let failed = 0;

function assert(condition, label) {
  if (condition) {
    console.log(`✅ PASS: ${label}`);
    passed++;
  } else {
    console.log(`❌ FAIL: ${label}`);
    failed++;
  }
}

assert(getSmsDispatchMode() === 'DEVICE' || process.env.SMS_DISPATCH_MODE === 'GATEWAY', 'Default dispatch mode is DEVICE unless env overrides');

assert(smsGateway.normalizePhoneNumber('9876543210') === '+919876543210', 'Indian 10-digit normalization');
assert(smsGateway.normalizePhoneNumber('09876543210') === '+919876543210', 'Indian leading-zero normalization');
assert(smsGateway.normalizePhoneNumber('+14155552671') === '+14155552671', 'International passthrough');

const body = buildAlertMessage({
  activatedAt: new Date('2026-01-01T12:00:00Z'),
  latitude: 23.0225,
  longitude: 72.5714,
  trackingUrl: 'https://example.com/track/abc',
});
assert(body.includes("Hey, I need your help. I've triggered an SOS alert through NIRBHAY."), 'Personal, natural SOS emergency greeting');
assert(body.includes('📍 My current location: https://maps.google.com/?q=23.0225,72.5714'), 'Google Maps link in current location');
assert(body.includes('🗺️ Track my live location: https://example.com/track/abc'), 'Live tracking URL in SOS body');
assert(body.includes("Please don't ignore this message. I may need you. ❤️"), 'Reassuring closing with heart emoji');

const bodyWithAddress = buildAlertMessage({
  activatedAt: new Date('2026-01-01T12:00:00Z'),
  latitude: 23.0225,
  longitude: 72.5714,
  address: 'Sayajigunj, Vadodara, Gujarat',
  trackingUrl: 'https://example.com/track/abc',
});
assert(bodyWithAddress.includes('📍 My current location: Sayajigunj, Vadodara, Gujarat'), 'Readable address used when available');

const bodyNoGps = buildAlertMessage({
  activatedAt: new Date('2026-01-01T12:00:00Z'),
  latitude: null,
  longitude: null,
  trackingUrl: null,
});
assert(bodyNoGps.includes('📍 My current location: Location unavailable'), 'Unavailable location handled cleanly when GPS missing');
assert(bodyNoGps.includes('🗺️ Track my live location: Location unavailable'), 'Live tracking unavailable when no link or GPS');

const { buildResolvedMessage } = require('./src/services/notificationService');
const resolvedBody = buildResolvedMessage({ resolvedAt: new Date() });
assert(resolvedBody.includes("Hey! Just letting you know that I'm safe now. The SOS alert I sent earlier has been resolved."), 'Warm, reassuring SOS resolution message');
assert(resolvedBody.includes("Thank you for being there for me. I really appreciate you checking in. ❤️"), 'Appreciation in resolution message');
assert(resolvedBody.includes("Take care!"), 'Warm closing in resolution message');

console.log(`\nResults: ${passed} passed, ${failed} failed`);
process.exit(failed > 0 ? 1 : 0);
