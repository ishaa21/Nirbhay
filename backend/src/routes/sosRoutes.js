const express = require('express');
const router = express.Router();
const authenticateToken = require('../middleware/authMiddleware');
const { createRateLimiter } = require('../middleware/rateLimiter');

const publicSosTrackLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  maxRequests: 60,
  message: 'Too many tracking requests. Please slow down and try again shortly.',
});
const {
  createSos,
  getActiveSos,
  getSosHistory,
  resolveSos,
  cancelSos,
  testSms,
  getGatewayStatus,
  getMessageDetails,
  handleGatewayWebhook,
  reportDeviceSmsResults,
} = require('../controllers/sosController');
const { uploadLocation, getTrackingData } = require('../controllers/trackingController');

router.post('/webhook/sms-gateway', handleGatewayWebhook);

router.get(['/track/:token', '/track/:token/'], publicSosTrackLimiter, getTrackingData);

router.use(authenticateToken);

router.post('/', createSos);

router.post('/test-sms', testSms);

router.get('/gateway-status', getGatewayStatus);

router.get('/messages/:id', getMessageDetails);

router.get('/active', getActiveSos);

router.get('/history', getSosHistory);

router.patch('/:id/resolve', resolveSos);

router.patch('/:id/cancel', cancelSos);

router.post('/:id/location', uploadLocation);

router.post('/:id/device-sms/results', reportDeviceSmsResults);

module.exports = router;
