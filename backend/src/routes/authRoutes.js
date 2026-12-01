const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { createRateLimiter } = require('../middleware/rateLimiter');

const authRateLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  maxRequests: 20,
  message: 'Too many authentication attempts. Please wait a few minutes and try again.',
});

// Registration Route
router.post('/register', authRateLimiter, authController.register);

// Login Route
router.post('/login', authRateLimiter, authController.login);

module.exports = router;
