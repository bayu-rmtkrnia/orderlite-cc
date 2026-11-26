require('dotenv').config();

const db = require('./db');
const { createApp } = require('./app');

const PORT = Number(process.env.PORT || 80);

createApp(db).listen(PORT, () => {
  console.log(`OrderLite API listening on port ${PORT}`);
});
