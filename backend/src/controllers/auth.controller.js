const { PrismaClient } = require('@prisma/client');
const { generateToken } = require('../utils/jwt.utils');

const prisma = new PrismaClient();

const login = async (req, res) => {
    const { email } = req.body;

    if (!email) {
        return res.error(400, "Email is required");
    }

    try {
        let user = await prisma.user.findUnique({ where: { email } });

        if (!user) {
            // Auto-signup for now if user doesn't exist (or handle separately)
            user = await prisma.user.create({
                data: { email, subscription: 'FREE' }
            });
        }

        const token = generateToken(user.id);
        res.success({ token, user }, "Login successful");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

const guestLogin = async (req, res) => {
    try {
        const user = await prisma.user.create({
            data: {
                email: `guest_${Date.now()}@askape.com`, // Temp guest email
                name: "Guest User",
                subscription: 'FREE'
            }
        });

        const token = generateToken(user.id);
        res.success({ token, user }, "Guest login successful");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

module.exports = { login, guestLogin };
