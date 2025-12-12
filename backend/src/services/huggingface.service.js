// Load environment variables FIRST before any other imports
require('dotenv').config();

const HF_ACCESS_TOKEN = process.env.HF_ACCESS_TOKEN;

const MODELS = {
    'llama-3.1-70b': 'meta-llama/Llama-3.1-70B-Instruct',
    'deepseek-v3': 'deepseek-ai/DeepSeek-V3',
};

// Streaming query using chat completions endpoint
const queryHuggingFaceStream = async function* (modelId, prompt) {
    const modelEndpoint = MODELS[modelId];
    if (!modelEndpoint) {
        throw new Error(`Model ${modelId} not supported`);
    }

    if (!HF_ACCESS_TOKEN) {
        throw new Error('HF_ACCESS_TOKEN not configured');
    }

    // Use the chat completions endpoint format
    const response = await fetch(`https://router.huggingface.co/v1/chat/completions`, {
        headers: {
            Authorization: `Bearer ${HF_ACCESS_TOKEN}`,
            "Content-Type": "application/json",
        },
        method: "POST",
        body: JSON.stringify({
            model: modelEndpoint,
            messages: [{ role: "user", content: prompt }],
            max_tokens: 512,
            stream: true,
        }),
    });

    if (!response.ok) {
        const errorText = await response.text();
        throw new Error(`HF API Error (${response.status}): ${errorText}`);
    }

    // Handle SSE streaming
    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';

    while (true) {
        const { done, value } = await reader.read();
        if (done) break;

        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split('\n');
        buffer = lines.pop() || '';

        for (const line of lines) {
            if (line.startsWith('data: ')) {
                const data = line.slice(6).trim();
                if (data === '[DONE]') return;

                try {
                    const parsed = JSON.parse(data);
                    const content = parsed.choices?.[0]?.delta?.content;
                    if (content) {
                        yield content;
                    }
                } catch (e) {
                    // Skip invalid JSON lines
                }
            }
        }
    }
};

// Non-streaming fallback
const queryHuggingFace = async (modelId, prompt) => {
    const modelEndpoint = MODELS[modelId];
    if (!modelEndpoint) {
        throw new Error(`Model ${modelId} not supported`);
    }

    if (!HF_ACCESS_TOKEN) {
        throw new Error('HF_ACCESS_TOKEN not configured');
    }

    const response = await fetch(`https://router.huggingface.co/v1/chat/completions`, {
        headers: {
            Authorization: `Bearer ${HF_ACCESS_TOKEN}`,
            "Content-Type": "application/json",
        },
        method: "POST",
        body: JSON.stringify({
            model: modelEndpoint,
            messages: [{ role: "user", content: prompt }],
            max_tokens: 512,
            stream: false,
        }),
    });

    if (!response.ok) {
        const errorText = await response.text();
        throw new Error(`HF API Error (${response.status}): ${errorText}`);
    }

    const result = await response.json();
    return result.choices?.[0]?.message?.content || JSON.stringify(result);
};

// Mock function for testing
const mockQuery = async (modelId, prompt) => {
    return new Promise((resolve) => {
        setTimeout(() => {
            resolve(`[${modelId}] Response to: "${prompt.substring(0, 50)}..."\n\nThis is a simulated response.`);
        }, Math.random() * 1000 + 500);
    });
};

module.exports = { queryHuggingFace, queryHuggingFaceStream, mockQuery, MODELS };
