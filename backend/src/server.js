// Load environment variables FIRST before any other imports
require('dotenv').config();

const { httpServer } = require('./app');

const PORT = process.env.PORT || 3000;

httpServer.listen(PORT, () => {
    console.log(`Server is running on port ${PORT}`);
});
