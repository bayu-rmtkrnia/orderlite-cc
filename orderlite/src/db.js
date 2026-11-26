const mysql = require('mysql2/promise');

// Connection pool to RDS MySQL. All values come from .env (never commit real credentials).
const pool = mysql.createPool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME || 'orderlite',
  waitForConnections: true,
  connectionLimit: 5,
  connectTimeout: 5000,
  decimalNumbers: true,
});

module.exports = pool;
