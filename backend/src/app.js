const express = require('express');
const cors = require('cors');
const { createServer } = require('http');
const { Server } = require('socket.io');
const dotenv = require('dotenv');

dotenv.config();

const app = express();
const httpServer = createServer(app);
const io = new Server(httpServer, {
    cors: {
        origin: "*",
        methods: ["GET", "POST"]
    }
});

// In-memory storage for chat sessions
const chatSessions = new Map();

// Middleware
app.use(cors());
app.use(express.json());

// Global Response Handler
app.use((req, res, next) => {
    res.success = (data = {}, message = "SUCCESS") => {
        res.status(200).json({
            status: "SUCCESS",
            developer_message: message,
            user_message: message,
            status_code: 200,
            data: data
        });
    };

    res.error = (code, message, developerMessage = message) => {
        res.status(code).json({
            status: "FAILURE",
            developer_message: developerMessage,
            user_message: message,
            status_code: code,
            data: {}
        });
    };
    next();
});

// Routes
app.get('/', (req, res) => {
    res.success({ message: "Ask-Ape Backend is running!" });
});

// Create a new chat session
app.post('/chat/session', (req, res) => {
    const sessionId = `session_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
    const session = {
        id: sessionId,
        title: req.body.title || "New Chat",
        messages: [],
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString()
    };
    chatSessions.set(sessionId, session);
    res.success(session, "Chat session created");
});

// Get all chat sessions (history)
app.get('/chat/history', (req, res) => {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;

    const allSessions = Array.from(chatSessions.values())
        .sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt));

    const start = (page - 1) * limit;
    const paginatedSessions = allSessions.slice(start, start + limit);

    res.success({
        sessions: paginatedSessions.map(s => ({
            id: s.id,
            title: s.title,
            lastMessage: s.messages[s.messages.length - 1] || null,
            createdAt: s.createdAt,
            updatedAt: s.updatedAt
        })),
        pagination: {
            page,
            limit,
            total: allSessions.length,
            totalPages: Math.ceil(allSessions.length / limit)
        }
    }, "Chat history fetched");
});

// Get messages for a session
app.get('/chat/history/:sessionId', (req, res) => {
    const { sessionId } = req.params;
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 20;

    const session = chatSessions.get(sessionId);
    if (!session) {
        return res.error(404, "Session not found");
    }

    const messages = [...session.messages].reverse();
    const start = (page - 1) * limit;
    const paginatedMessages = messages.slice(start, start + limit).reverse();

    res.success({
        session: { id: session.id, title: session.title },
        messages: paginatedMessages,
        pagination: {
            page,
            limit,
            total: session.messages.length,
            totalPages: Math.ceil(session.messages.length / limit)
        }
    }, "Messages fetched");
});

// Socket.io Setup
require('./sockets/chat.socket')(io, chatSessions);

module.exports = { app, httpServer, io, chatSessions };
