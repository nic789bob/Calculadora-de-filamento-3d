// Capa unificada de acceso a datos compatible con SQLite compartido (Distrito 3D PC) y PostgreSQL (pg).
// Traduce parámetros ($1, $2...) de forma transparente y sincroniza los costos base con config_distrito3d.json.
const fs = require('fs');
const path = require('path');
const env = require('../config/env');
const { DEFAULT_CONFIG } = require('../utils/pricing');
const { pushConfigToPc } = require('../services/pcSyncBridge');

let sqliteDb = null;
let pgPool = null;
let initialized = false;

/**
 * Convierte consultas parametrizadas estilo PostgreSQL ($1, $2, ...)
 * al formato posicional (?) de SQLite soportando incluso parámetros repetidos.
 */
function adaptSqlForSqlite(sql, params = []) {
  const expandedParams = [];
  const adaptedSql = sql.replace(/\$(\d+)/g, (_, indexStr) => {
    const idx = Number(indexStr) - 1;
    expandedParams.push(params[idx]);
    return '?';
  });
  return { sql: adaptedSql, params: expandedParams };
}

function initSqlite() {
  let DatabaseSync;
  try {
    ({ DatabaseSync } = require('node:sqlite'));
  } catch (err) {
    throw new Error(
      'El modo SQLite integrado requiere Node.js >= 22.5 (node:sqlite). ' +
        'Actualice Node.js o configure DB_CLIENT=postgres en su archivo .env.'
    );
  }

  sqliteDb = new DatabaseSync(env.sqlitePath);
  sqliteDb.exec('PRAGMA journal_mode = WAL;');
  sqliteDb.exec('PRAGMA busy_timeout = 8000;');
  sqliteDb.exec('PRAGMA synchronous = NORMAL;');
  sqliteDb.exec('PRAGMA foreign_keys = ON;');
}

function initPostgres() {
  const { Pool } = require('pg');
  const poolConfig = env.pg.connectionString
    ? {
        connectionString: env.pg.connectionString,
        ssl: env.pg.ssl ? { rejectUnauthorized: false } : false,
      }
    : {
        host: env.pg.host,
        port: env.pg.port,
        user: env.pg.user,
        password: env.pg.password,
        database: env.pg.database,
        ssl: env.pg.ssl ? { rejectUnauthorized: false } : false,
      };

  pgPool = new Pool(poolConfig);
}

async function initDatabase() {
  if (initialized) return;

  if (env.dbClient === 'postgres' || env.dbClient === 'postgresql') {
    initPostgres();
  } else {
    initSqlite();
  }

  initialized = true;

  if (env.autoMigrate) {
    await runMigrations();
  }
}

async function runMigrations() {
  const sqlDir = path.resolve(__dirname, '../../sql');
  if (env.dbClient === 'postgres' || env.dbClient === 'postgresql') {
    const schema = fs.readFileSync(path.join(sqlDir, 'schema_postgres.sql'), 'utf8');
    await pgPool.query(schema);
  } else {
    const schema = fs.readFileSync(path.join(sqlDir, 'schema_sqlite.sql'), 'utf8');
    sqliteDb.exec(schema);
  }
}

/**
 * Ejecuta una consulta y devuelve todas las filas como objetos planos.
 */
async function queryAll(sql, params = []) {
  if (!initialized) await initDatabase();

  if (pgPool) {
    const res = await pgPool.query(sql, params);
    return res.rows;
  }

  const adapted = adaptSqlForSqlite(sql, params);
  const rows = sqliteDb.prepare(adapted.sql).all(...adapted.params);
  return rows.map((r) => ({ ...r }));
}

/**
 * Fuerza la sincronización del WAL de SQLite al archivo principal .db
 * para que la aplicación de PC vea los cambios inmediatamente al leer el archivo.
 */
function checkpointSqlite() {
  if (!sqliteDb) return;
  try {
    sqliteDb.exec('PRAGMA wal_checkpoint(PASSIVE);');
  } catch {
    // Si otro proceso mantiene un lector activo, SQLite sincronizará en el siguiente checkpoint
  }
}

/**
 * Ejecuta una consulta y devuelve la primera fila o null.
 */
async function queryOne(sql, params = []) {
  if (!initialized) await initDatabase();

  if (pgPool) {
    const res = await pgPool.query(sql, params);
    return res.rows[0] || null;
  }

  const adapted = adaptSqlForSqlite(sql, params);
  const row = sqliteDb.prepare(adapted.sql).get(...adapted.params);
  if (/^\s*(INSERT|UPDATE|DELETE)\b/i.test(adapted.sql)) {
    checkpointSqlite();
  }
  return row ? { ...row } : null;
}

/**
 * Ejecuta una sentencia de escritura (INSERT/UPDATE/DELETE) sin requerir filas de retorno.
 */
async function execute(sql, params = []) {
  if (!initialized) await initDatabase();

  if (pgPool) {
    const res = await pgPool.query(sql, params);
    return { changes: res.rowCount || 0 };
  }

  const adapted = adaptSqlForSqlite(sql, params);
  const info = sqliteDb.prepare(adapted.sql).run(...adapted.params);
  checkpointSqlite();
  return { changes: Number(info.changes || 0), lastInsertRowid: Number(info.lastInsertRowid || 0) };
}

/**
 * Lee la configuración compartida de costos base y escalas de mayoreo.
 * Prioriza config_distrito3d.json si existe (compartido en vivo con la app de PC).
 */
async function readSharedConfig() {
  if (!initialized) await initDatabase();

  if (env.sharedConfigPath && fs.existsSync(env.sharedConfigPath)) {
    try {
      const raw = JSON.parse(fs.readFileSync(env.sharedConfigPath, 'utf8'));
      return mergeWithDefaultConfig(raw);
    } catch {
      // Fallback a la base de datos
    }
  }

  const row = await queryOne('SELECT valor_json FROM configuracion WHERE clave = $1', ['distrito3d_config']);
  if (row && row.valor_json) {
    try {
      return mergeWithDefaultConfig(JSON.parse(row.valor_json));
    } catch {
      return structuredClone(DEFAULT_CONFIG);
    }
  }

  return structuredClone(DEFAULT_CONFIG);
}

/**
 * Guarda la configuración compartida en la BD y, si está presente, también
 * en config_distrito3d.json (escritura atómica) para sincronizar con el PC.
 */
async function writeSharedConfig(newConfig) {
  if (!initialized) await initDatabase();
  const merged = mergeWithDefaultConfig(newConfig);
  const serialized = JSON.stringify(merged, null, 2);

  // Si Distrito 3D PC está abierto en 8765, empujarle la configuración en vivo
  const pushed = await pushConfigToPc(merged);

  if (!pushed.handled && env.sharedConfigPath && fs.existsSync(path.dirname(env.sharedConfigPath))) {
    const tmp = `${env.sharedConfigPath}.tmp`;
    fs.writeFileSync(tmp, serialized, 'utf8');
    fs.renameSync(tmp, env.sharedConfigPath);
  }

  if (pgPool) {
    await pgPool.query(
      `INSERT INTO configuracion (clave, valor_json, actualizado_en)
       VALUES ($1, $2, NOW())
       ON CONFLICT (clave) DO UPDATE
       SET valor_json = EXCLUDED.valor_json, actualizado_en = NOW()`,
      ['distrito3d_config', serialized]
    );
  } else {
    sqliteDb
      .prepare(
        `INSERT INTO configuracion (clave, valor_json, actualizado_en)
         VALUES (?, ?, datetime('now'))
         ON CONFLICT(clave) DO UPDATE
         SET valor_json = excluded.valor_json, actualizado_en = datetime('now')`
      )
      .run('distrito3d_config', serialized);
  }

  return merged;
}

function mergeWithDefaultConfig(raw = {}) {
  const costos = {
    ...DEFAULT_CONFIG.costos_base,
    ...(raw.costos_base || {}),
  };
  const escalas =
    Array.isArray(raw.escalas_mayoreo) && raw.escalas_mayoreo.length > 0
      ? raw.escalas_mayoreo.map((e) => ({
          cantidad: Math.max(1, Math.round(Number(e.cantidad || 1))),
          descuento_pct: Math.max(0, Math.min(95, Number(e.descuento_pct || 0))),
        }))
      : structuredClone(DEFAULT_CONFIG.escalas_mayoreo);
  const generadores =
    Array.isArray(raw.generadores_orden) && raw.generadores_orden.length > 0
      ? raw.generadores_orden.map((g) => String(g).trim()).filter(Boolean)
      : [...DEFAULT_CONFIG.generadores_orden];

  return {
    costos_base: costos,
    escalas_mayoreo: escalas,
    generadores_orden: generadores,
  };
}

function getEngineInfo() {
  const isPg = env.dbClient === 'postgres' || env.dbClient === 'postgresql';
  return {
    engine: isPg ? 'postgresql' : 'sqlite',
    sharedWithDesktop: !isPg && env.isSharedPcDb,
    databaseLabel: isPg
      ? `PostgreSQL (${env.pg.database})`
      : env.isSharedPcDb
      ? 'SQLite compartido con Distrito 3D PC'
      : 'SQLite local independiente',
  };
}

async function closeDatabase() {
  if (pgPool) {
    await pgPool.end();
    pgPool = null;
  }
  if (sqliteDb) {
    sqliteDb.close();
    sqliteDb = null;
  }
  initialized = false;
}

module.exports = {
  initDatabase,
  runMigrations,
  queryAll,
  queryOne,
  execute,
  readSharedConfig,
  writeSharedConfig,
  getEngineInfo,
  closeDatabase,
};
