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

router.get(['/track/:token', '/track/:token/'], publicTrackRateLimiter, getJourneyTrackingData);

router.use(authenticateToken);

router.post(['', '/'], startJourney);

router.get(['/active', '/active/'], getActiveJourney);

router.get(['/history', '/history/'], getJourneyHistory);

router.post(['/:id/location', '/:id/location/'], uploadJourneyLocation);

router.patch(['/:id/end', '/:id/end/'], endJourney);
router.post(['/:id/end', '/:id/end/'], endJourney);

router.post(['/:id/revoke', '/:id/revoke/'], revokeJourney);

router.get(['/:id/breadcrumbs', '/:id/breadcrumbs/'], getJourneyBreadcrumbs);

router.patch(['/:id/deviation-alarm', '/:id/deviation-alarm/'], updateDeviationAlarm);

module.exports = router;
