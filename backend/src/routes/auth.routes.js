const express = require('express');
const { login, guestLogin } = require('../controllers/auth.controller');

const router = express.Router();

router.post('/login', login);
router.post('/guest', guestLogin);

module.exports = router;
