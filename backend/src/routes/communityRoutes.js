const express = require('express');
const router = express.Router();
const communityController = require('../controllers/communityController');
const authenticateToken = require('../middleware/authMiddleware');
const optionalAuth = require('../middleware/optionalAuthMiddleware');

router.get('/posts', optionalAuth, communityController.getPosts);

router.get('/my-posts', authenticateToken, communityController.getMyPosts);

router.get('/posts/:id', optionalAuth, communityController.getPostById);

router.get('/posts/:id/comments', optionalAuth, communityController.getComments);

router.get('/safety-hotspots', optionalAuth, communityController.getSafetyHotspots);

router.get('/safety-hotspots/nearby', optionalAuth, communityController.getNearbyHotspots);

router.post('/safety-hotspots/route-check', optionalAuth, communityController.checkRouteHotspots);

router.get('/safety-hotspots/:id', optionalAuth, communityController.getHotspotById);

router.post('/safety-hotspots/:id/feedback', authenticateToken, communityController.submitHotspotFeedback);

router.post('/posts', authenticateToken, communityController.createPost);

router.patch('/posts/:id', authenticateToken, communityController.updatePost);

router.delete('/posts/:id', authenticateToken, communityController.deletePost);

router.post('/posts/:id/upvote', authenticateToken, communityController.upvotePost);

router.delete('/posts/:id/upvote', authenticateToken, communityController.removeUpvote);

router.post('/posts/:id/confirm', authenticateToken, communityController.upvotePost);

router.delete('/posts/:id/confirm', authenticateToken, communityController.removeUpvote);

router.post('/posts/:id/comments', authenticateToken, communityController.addComment);

router.delete('/posts/:id/comments/:commentId', authenticateToken, communityController.deleteComment);

router.post('/posts/:id/report', authenticateToken, communityController.reportPost);

module.exports = router;
