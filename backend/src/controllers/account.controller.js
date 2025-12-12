const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const getProfile = async (req, res) => {
    try {
        const user = await prisma.user.findUnique({
            where: { id: req.user.userId },
            include: {
                usages: {
                    take: 10,
                    orderBy: { date: 'desc' }
                }
            }
        });

        if (!user) {
            return res.error(404, "User not found");
        }

        // Convert BigInt to String for JSON serialization
        const userResponse = {
            ...user,
            totalTokens: user.totalTokens.toString()
        };

        res.success(userResponse, "Profile fetched successfully");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

module.exports = { getProfile };
