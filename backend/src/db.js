require('dotenv').config();

const authMode = (process.env.DB_AUTH || 'windows').toLowerCase();
const sql = authMode === 'windows' ? require('mssql/msnodesqlv8') : require('mssql');

let poolPromise = null;

function buildConfig() {
  const server = process.env.DB_SERVER || '.\\SQLEXPRESS';
  const database = process.env.DB_DATABASE || 'BarangKuDB';

  if (authMode === 'windows') {
    const driver = process.env.DB_ODBC_DRIVER || 'ODBC Driver 17 for SQL Server';
    return {
      connectionString: `Driver={${driver}};Server=${server};Database=${database};Trusted_Connection=yes;TrustServerCertificate=yes;`,
      driver: 'msnodesqlv8',
      connectionTimeout: 15000,
      requestTimeout: 30000,
      pool: {
        max: 20,
        min: 1,
        idleTimeoutMillis: 30000,
      },
    };
  }

  return {
    server,
    port: Number(process.env.DB_PORT || 1433),
    database,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    connectionTimeout: 15000,
    requestTimeout: 30000,
    options: {
      encrypt: false,
      trustServerCertificate: true,
    },
    pool: {
      max: 20,
      min: 1,
      idleTimeoutMillis: 30000,
    },
  };
}

async function getPool() {
  if (!poolPromise) {
    const config = buildConfig();
    const pool = new sql.ConnectionPool(config);
    pool.on('error', (err) => {
      console.error('[DB Pool Error]', err);
      poolPromise = null;
    });
    poolPromise = pool.connect().catch((err) => {
      poolPromise = null;
      throw err;
    });
  }
  return poolPromise;
}

module.exports = { sql, getPool };
