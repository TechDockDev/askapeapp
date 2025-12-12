const express = require('express');
const { createSession, getHistory, getSessionMessages } = require('../controllers/chat.controller');
const { authenticate } = require('../middleware/auth.middleware');

const router = express.Router();

router.post('/session', authenticate, createSession);
router.get('/history', authenticate, getHistory);
router.get('/history/:sessionId', authenticate, getSessionMessages);

module.exports = router;
