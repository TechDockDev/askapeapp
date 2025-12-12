const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

// Create a new chat session
const createSession = async (req, res) => {
    try {
        const { title } = req.body;
        const session = await prisma.chatSession.create({
            data: {
                userId: req.user.userId,
                title: title || "New Chat"
            }
        });
        res.success(session, "Chat session created");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

// Get all chat sessions for the user (Paginated)
const getHistory = async (req, res) => {
    try {
        const page = parseInt(req.query.page) || 1;
        const limit = parseInt(req.query.limit) || 10;
        const skip = (page - 1) * limit;

        const sessions = await prisma.chatSession.findMany({
            where: { userId: req.user.userId },
            orderBy: { updatedAt: 'desc' },
            skip: skip,
            take: limit,
            include: {
                messages: {
                    take: 1,
                    orderBy: { createdAt: 'desc' }
                }
            }
        });

        const total = await prisma.chatSession.count({
            where: { userId: req.user.userId }
        });

        res.success({
            sessions,
            pagination: {
                page,
                limit,
                total,
                totalPages: Math.ceil(total / limit)
            }
        }, "Chat history fetched");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

// Get messages for a specific session (Paginated)
const getSessionMessages = async (req, res) => {
    try {
        const { sessionId } = req.params;
        const page = parseInt(req.query.page) || 1;
        const limit = parseInt(req.query.limit) || 20;
        const skip = (page - 1) * limit;

        // Verify ownership
        const session = await prisma.chatSession.findUnique({
            where: { id: sessionId }
        });

        if (!session || session.userId !== req.user.userId) {
            return res.error(404, "Session not found or unauthorized");
        }

        const messages = await prisma.chatMessage.findMany({
            where: { sessionId },
            orderBy: { createdAt: 'desc' }, // Fetch newest first
            skip: skip,
            take: limit
        });

        // Reverse to show oldest first in UI if needed, or keep as is for infinite scroll
        res.success(messages.reverse(), "Messages fetched");
    } catch (error) {
        res.error(500, "Internal Server Error", error.message);
    }
};

module.exports = { createSession, getHistory, getSessionMessages };
