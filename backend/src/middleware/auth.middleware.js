const { verifyToken } = require('../utils/jwt.utils');

const authenticate = (req, res, next) => {
    const authHeader = req.headers.authorization;

    if (!authHeader || !authHeader.startsWith('Bearer ')) {
        return res.error(401, "Unauthorized: No token provided");
    }

    const token = authHeader.split(' ')[1];
    const decoded = verifyToken(token);

    if (!decoded) {
        return res.error(401, "Unauthorized: Invalid token");
    }

    req.user = decoded;
    next();
};

module.exports = { authenticate };
