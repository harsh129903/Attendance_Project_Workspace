const { Pool } = require('pg');
require('dotenv').config();

// ==========================================
// --- DATABASE CONFIGURATION & POOL SETUP ---
// ==========================================
const pool = new Pool({
  user: process.env.DB_USER,
  host: process.env.DB_HOST,
  database: process.env.DB_DATABASE,
  password: process.env.DB_PASSWORD,
  port: process.env.DB_PORT,
  
  // CRITICAL FIX: Stops the server from hanging if DB is offline.
  // It will throw an error after 5 seconds instead of waiting forever.
  connectionTimeoutMillis: 5000, 
  idleTimeoutMillis: 30000,
});

// ==========================================
// --- AUTOMATIC STARTUP TEST ---
// Checks if the database is actually reachable when the server starts.
// ==========================================
console.log("-----------------------------------------");
console.log("⏳ [DB STATUS] Checking database connection...");

pool.connect((err, client, release) => {
  if (err) {
    console.error('\n🚨 [DB ERROR] FATAL: Could not connect to PostgreSQL!');
    console.error('Error Details:', err.message);
    console.error('Action Required: Check your .env file credentials and ensure PostgreSQL is running in pgAdmin.\n');
    console.log("-----------------------------------------");
  } else {
    console.log('\n✅ [DB SUCCESS] Successfully connected to the PostgreSQL Database!');
    console.log("-----------------------------------------");
    release(); // Release the connection back to the pool
  }
});

// Catch errors on idle clients to prevent the Node.js server from crashing
pool.on('error', (err, client) => {
  console.error('🚨 [DB ERROR] Unexpected error on idle client:', err.message);
});

module.exports = pool;