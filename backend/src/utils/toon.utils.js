const { TOON } = require('@toon-format/toon');

// Helper to compress chat history using TOON before sending to LLM
const compressChatHistory = (messages) => {
    try {
        // Define the schema for chat messages
        const schema = {
            role: "string",
            content: "string"
        };

        const toon = new TOON(schema);

        // Filter only necessary fields
        const simplifiedMessages = messages.map(msg => ({
            role: msg.role,
            content: msg.content
        }));

        return toon.stringify(simplifiedMessages);
    } catch (error) {
        console.error("TOON compression failed:", error);
        return messages; // Fallback to original if compression fails
    }
};

module.exports = { compressChatHistory };
