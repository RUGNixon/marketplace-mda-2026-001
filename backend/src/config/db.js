const path = require('path');
const dotenv = require('dotenv');
const { Pool } = require('pg');

// Load backend/.env first, then fallback to root .env.local for shared Supabase settings
dotenv.config({ path: path.resolve(__dirname, '../../.env') });
dotenv.config({ path: path.resolve(__dirname, '../../../.env.local') });

if (!process.env.DATABASE_URL) {
  console.warn(
    'Warning: DATABASE_URL is not set. Add your Supabase Postgres connection string to backend/.env'
  );
}

const isLocalDb =
  process.env.DATABASE_URL &&
  (process.env.DATABASE_URL.includes('localhost') ||
    process.env.DATABASE_URL.includes('127.0.0.1'));

const rejectUnauthorized =
  String(process.env.DB_SSL_REJECT_UNAUTHORIZED || 'true').toLowerCase() !== 'false';
const caCert = process.env.DATABASE_CA_CERT
  ? process.env.DATABASE_CA_CERT.replace(/\\n/g, '\n')
  : undefined;

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: isLocalDb
    ? false
    : {
        rejectUnauthorized,
        ...(caCert ? { ca: caCert } : {}),
      },
});

module.exports = {
  pool,
  query: (text, params) => pool.query(text, params),
};

