const express = require('express');
const router = express.Router();
const authenticateToken = require('../middleware/authMiddleware');
const {
  startJourney,
  uploadJourneyLocation,
  getActiveJourney,
  endJourney,
  revokeJourney,
  getJourneyBreadcrumbs,
  getJourneyHistory,
  updateDeviationAlarm,
  getJourneyTrackingData,
} = require('../controllers/journeyController');

// Simple sliding-window rate limiter for public tracking endpoint (60 req/min per IP)
const trackRateWindow = new Map();
function publicTrackRateLimiter(req, res, next) {
  const ip = req.ip || req.socket?.remoteAddress || 'unknown';
  const now = Date.now();
  const windowMs = 60 * 1000;
  const maxRequests = 60;
  const entry = trackRateWindow.get(ip);
  if (!entry || now - entry.windowStart > windowMs) {
    trackRateWindow.set(ip, { windowStart: now, count: 1 });
    return next();
  }
  entry.count += 1;
  if (entry.count > maxRequests) {
    res.setHeader('Retry-After', '60');
    return res.status(429).json({
      message: 'Too many tracking requests. Please slow down and try again shortly.',
    });
  }
  return next();
}

// ── Public Endpoint (no JWT required) ────────────────────────────────────────
// Guardian-facing live tracking data for the sharing link
router.get(['/track/:token', '/track/:token/'], publicTrackRateLimiter, getJourneyTrackingData);

// ── Authenticated Endpoints ───────────────────────────────────────────────────
router.use(authenticateToken);

// Start a new journey session
router.post(['', '/'], startJourney);

// Get currently active journey
router.get(['/active', '/active/'], getActiveJourney);

// Get journey history
router.get(['/history', '/history/'], getJourneyHistory);

// Upload a GPS breadcrumb for an active journey
router.post(['/:id/location', '/:id/location/'], uploadJourneyLocation);

// End (complete or cancel) a journey - supports both PATCH and POST
router.patch(['/:id/end', '/:id/end/'], endJourney);
router.post(['/:id/end', '/:id/end/'], endJourney);

// Revoke public sharing link for a journey
router.post(['/:id/revoke', '/:id/revoke/'], revokeJourney);

// Fetch location history / breadcrumbs for a journey
router.get(['/:id/breadcrumbs', '/:id/breadcrumbs/'], getJourneyBreadcrumbs);

// Toggle route deviation alarm
router.patch(['/:id/deviation-alarm', '/:id/deviation-alarm/'], updateDeviationAlarm);

module.exports = router;
