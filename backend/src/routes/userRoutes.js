const express = require('express');
const router = express.Router();
const userController = require('../controllers/userController');
const authenticateToken = require('../middleware/authMiddleware');

router.use(authenticateToken);

router.get('/me', userController.getProfile);

router.put('/me', userController.updateProfile);

router.delete('/me', userController.deleteAccount);

module.exports = router;
