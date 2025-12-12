const { queryHuggingFaceStream, mockQuery } = require('../services/huggingface.service');

module.exports = (io, chatSessions) => {
    io.on('connection', (socket) => {
        console.log('User connected:', socket.id);

        socket.on('joinSession', (sessionId) => {
            socket.join(sessionId);
            console.log(`Socket ${socket.id} joined session ${sessionId}`);

            // Send existing messages if any
            const session = chatSessions.get(sessionId);
            if (session) {
                socket.emit('sessionHistory', session.messages);
            }
        });

        socket.on('sendMessage', async (data) => {
            const { sessionId, message, models } = data;

            if (!sessionId || !message || !models || !models.length) {
                return socket.emit('error', { message: "Invalid payload: sessionId, message, and models are required" });
            }

            let session = chatSessions.get(sessionId);

            // Auto-create session if it doesn't exist
            if (!session) {
                session = {
                    id: sessionId,
                    title: message.substring(0, 50) + (message.length > 50 ? '...' : ''),
                    messages: [],
                    createdAt: new Date().toISOString(),
                    updatedAt: new Date().toISOString()
                };
                chatSessions.set(sessionId, session);
            }

            // 1. Save User Message
            const userMsg = {
                id: `msg_${Date.now()}_user`,
                role: 'USER',
                content: message,
                createdAt: new Date().toISOString()
            };
            session.messages.push(userMsg);
            session.updatedAt = new Date().toISOString();

            // Emit confirmation
            socket.emit('messageSaved', userMsg);

            // 2. Query each model in parallel with streaming
            const modelPromises = models.map(async (modelId) => {
                const msgId = `msg_${Date.now()}_${modelId}`;
                let fullContent = '';

                try {
                    // Stream responses chunk by chunk
                    for await (const chunk of queryHuggingFaceStream(modelId, message)) {
                        fullContent += chunk;

                        // Emit each chunk to client
                        io.to(sessionId).emit('messageChunk', {
                            id: msgId,
                            modelId: modelId,
                            chunk: chunk,
                            fullContent: fullContent,
                        });
                    }

                    // Save final AI response
                    const aiMsg = {
                        id: msgId,
                        role: 'AI',
                        content: fullContent,
                        modelId: modelId,
                        createdAt: new Date().toISOString()
                    };

                    session.messages.push(aiMsg);
                    session.updatedAt = new Date().toISOString();

                    // Emit final complete message
                    io.to(sessionId).emit('messageResponse', aiMsg);

                } catch (err) {
                    console.error(`Error with model ${modelId}:`, err.message);
                    socket.emit('modelError', { modelId, error: err.message });
                }
            });

            // Wait for all models to complete
            Promise.all(modelPromises).then(() => {
                io.to(sessionId).emit('allResponsesComplete', { sessionId });
            });
        });

        socket.on('disconnect', () => {
            console.log('User disconnected:', socket.id);
        });
    });
};
