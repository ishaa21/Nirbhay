const express = require('express');
const router = express.Router();
const authenticate = require('../middleware/authMiddleware');
const {
    createTimer,
    getActiveTimer,
    checkInTimer,
    cancelTimer,
    extendTimer,
    updateTimerLocation,
} = require('../controllers/timerController');

router.use(authenticate);

router.post('/', createTimer);

router.get('/active', getActiveTimer);

router.post('/:id/checkin', checkInTimer);

router.post('/:id/cancel', cancelTimer);

router.post('/:id/extend', extendTimer);

router.post('/:id/location', updateTimerLocation);

module.exports = router;
