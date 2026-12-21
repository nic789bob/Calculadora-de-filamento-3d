// Carga las variables de entorno (.env) sin exponer secretos en el código fuente.
// Resuelve automáticamente si usa SQLite compartido con PC, SQLite local de respaldo o PostgreSQL.
const path = require('path');
const fs = require('fs');
const dotenv = require('dotenv');

if (process.env.NODE_ENV !== 'test') {
  dotenv.config({ path: path.resolve(__dirname, '../../.env') });
}

const BACKEND_ROOT = path.resolve(__dirname, '../..');
const DEFAULT_LOCAL_RELATIVE = './data/distrito3d_movil.db';

function resolveOptionalPath(rawPath) {
  if (!rawPath || !String(rawPath).trim()) return null;
  const trimmed = String(rawPath).trim();
  const abs = path.isAbsolute(trimmed) ? trimmed : path.resolve(BACKEND_ROOT, trimmed);
  return fs.existsSync(abs) ? abs : null;
}

function resolveDbPath() {
  const configured = (process.env.SQLITE_DB_PATH || DEFAULT_LOCAL_RELATIVE).trim();
  const absolute = path.isAbsolute(configured)
    ? configured
    : path.resolve(BACKEND_ROOT, configured);

  if (fs.existsSync(absolute)) {
    const isSharedPcDb = path.basename(absolute).toLowerCase() === 'historial_distrito3d.db';
    return { path: absolute, isSharedPcDb };
  }

  // Si se configuró una ruta personalizada explícita (ej. pruebas o ruta propia), respetarla
  if (configured !== DEFAULT_LOCAL_RELATIVE && !configured.toLowerCase().includes('calculadora filamento')) {
    const parentDir = path.dirname(absolute);
    if (!fs.existsSync(parentDir)) {
      fs.mkdirSync(parentDir, { recursive: true });
    }
    return { path: absolute, isSharedPcDb: false };
  }

  // Base de datos SQLite local independiente dentro de backend/data/
  const fallbackDir = path.join(BACKEND_ROOT, 'data');
  if (!fs.existsSync(fallbackDir)) {
    fs.mkdirSync(fallbackDir, { recursive: true });
  }
  return {
    path: path.join(fallbackDir, 'distrito3d_movil.db'),
    isSharedPcDb: false,
  };
}

const sqliteInfo = resolveDbPath();

const env = {
  port: Number(process.env.PORT || 3000),
  host: process.env.HOST || '0.0.0.0',
  nodeEnv: process.env.NODE_ENV || 'development',
  jwtSecret: process.env.JWT_SECRET || 'dev_distrito3d_cambiar_en_env_local',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  corsOrigin: process.env.CORS_ORIGIN || '*',
  dbClient: (process.env.DB_CLIENT || 'sqlite').toLowerCase(),
  sqlitePath: sqliteInfo.path,
  isSharedPcDb: sqliteInfo.isSharedPcDb,
  sharedConfigPath: resolveOptionalPath(process.env.SHARED_CONFIG_PATH || ''),
  pcRedConfigPath: resolveOptionalPath(process.env.PC_RED_CONFIG_PATH || ''),
  pcSyncUrl: (process.env.PC_SYNC_URL || '').trim(),
  pcSyncKey: (process.env.PC_SYNC_KEY || '').trim(),
  remoteTunnelEnabled: String(process.env.REMOTE_TUNNEL_ENABLED || 'false').toLowerCase() === 'true',
  cloudflaredPath: (process.env.CLOUDFLARED_PATH || '').trim(),
  cloudflareTunnelToken: (process.env.CLOUDFLARE_TUNNEL_TOKEN || '').trim(),
  cloudflarePublicUrl: (process.env.CLOUDFLARE_PUBLIC_URL || '').trim(),
  remoteDiscoveryKey: (process.env.REMOTE_DISCOVERY_KEY || '').trim(),
  autoMigrate: String(process.env.AUTO_MIGRATE || 'true').toLowerCase() !== 'false',
  pg: {
    connectionString: process.env.DATABASE_URL || undefined,
    host: process.env.PGHOST || 'localhost',
    port: Number(process.env.PGPORT || 5432),
    user: process.env.PGUSER || 'distrito3d_user',
    password: process.env.PGPASSWORD || '',
    database: process.env.PGDATABASE || 'distrito3d_movil',
    ssl: String(process.env.PGSSL || 'false').toLowerCase() === 'true',
  },
};

module.exports = env;
