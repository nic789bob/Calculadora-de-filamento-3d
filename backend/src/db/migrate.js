// Script de migración: crea o verifica las tablas e índices necesarios sin borrar datos existentes.
const { initDatabase, runMigrations, closeDatabase, getEngineInfo } = require('./index');

async function main() {
  await initDatabase();
  await runMigrations();
  const info = getEngineInfo();
  console.log(`[MIGRATE] Esquema verificado correctamente en: ${info.databaseLabel}`);
  await closeDatabase();
}

main().catch((err) => {
  console.error('[MIGRATE] Error:', err);
  process.exit(1);
});
