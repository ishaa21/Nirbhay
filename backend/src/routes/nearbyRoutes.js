/**
 * nearbyRoutes.js
 * ─────────────────────────────────────────────────────────────────────────────
 * Routes for Nearby Safety Services and Reverse Geocoding
 * Publicly accessible so emergency lookup and home-page locality work immediately.
 * ─────────────────────────────────────────────────────────────────────────────
 */

const express = require('express');
const router = express.Router();
const nearbyController = require('../controllers/nearbyController');

router.get('/reverse', nearbyController.reverseGeocode);

router.get('/', nearbyController.getNearbyPlaces);

module.exports = router;
