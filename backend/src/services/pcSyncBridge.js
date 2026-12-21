const fs = require('fs');
const env = require('../config/env');

/**
 * Puente opcional de sincronización en tiempo real con Distrito 3D PC (Distrito3DSyncServer).
 *
 * - Si el PC servidor está abierto (puerto 8765), envía las escrituras vía /api/rpc y /api/config
 *   para que la ventana de PC y todos los equipos remotos se actualicen al instante (<250ms).
 * - Si el PC servidor está cerrado o no está configurado (ej. modo PostgreSQL),
 *   devuelve { handled: false } y el backend escribe directamente en SQLite/PostgreSQL.
 */
function getPcServerSettings() {
  if (env.dbClient === 'postgres' || env.dbClient === 'postgresql') {
    return null;
  }

  let url = env.pcSyncUrl || '';
  let key = env.pcSyncKey || '';

  if ((!url || !key) && env.pcRedConfigPath && fs.existsSync(env.pcRedConfigPath)) {
    try {
      const red = JSON.parse(fs.readFileSync(env.pcRedConfigPath, 'utf8'));
      const port = Number(red.puerto || 8765);
      if (!url) url = `http://127.0.0.1:${port}`;
      if (!key) key = String(red.clave_red || '').trim();
    } catch {
      return null;
    }
  }

  if (!url) return null;
  return {
    url: url.replace(/\/+$/, ''),
    key,
  };
}

async function callPcRpc(method, args = [], kwargs = {}) {
  const settings = getPcServerSettings();
  if (!settings) return { handled: false };

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 2500);

  try {
    const headers = { 'Content-Type': 'application/json' };
    if (settings.key) headers['X-Distrito3D-Key'] = settings.key;

    const res = await fetch(`${settings.url}/api/rpc`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        method,
        args,
        kwargs,
        client_id: 'distrito3d-movil-api',
      }),
      signal: controller.signal,
    });

    const data = await res.json().catch(() => ({}));
    if (res.ok && data.ok) {
      return { handled: true, result: data.result };
    }
    // Errores de validación de negocio devueltos por el servidor PC (ej. referencia duplicada)
    if (res.status === 422 || res.status === 400 || res.status === 409) {
      const err = new Error(data.error || 'Validación rechazada por Distrito 3D PC.');
      err.statusCode = res.status === 422 ? 409 : res.status;
      throw err;
    }
    return { handled: false };
  } catch (err) {
    if (err && err.statusCode) throw err;
    // Servidor PC apagado / puerto no disponible -> fallback transparente a SQLite directo
    return { handled: false };
  } finally {
    clearTimeout(timer);
  }
}

async function pushConfigToPc(configData) {
  const settings = getPcServerSettings();
  if (!settings) return { handled: false };

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 2500);

  try {
    const headers = { 'Content-Type': 'application/json' };
    if (settings.key) headers['X-Distrito3D-Key'] = settings.key;

    const res = await fetch(`${settings.url}/api/config`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        config: configData,
        client_id: 'distrito3d-movil-api',
      }),
      signal: controller.signal,
    });

    if (res.ok) {
      return { handled: true };
    }
    return { handled: false };
  } catch {
    return { handled: false };
  } finally {
    clearTimeout(timer);
  }
}

async function isPcSyncOnline() {
  const settings = getPcServerSettings();
  if (!settings) return false;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 1200);
  try {
    const headers = {};
    if (settings.key) headers['X-Distrito3D-Key'] = settings.key;
    const res = await fetch(`${settings.url}/api/health`, {
      method: 'GET',
      headers,
      signal: controller.signal,
    });
    return res.ok;
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}

module.exports = {
  callPcRpc,
  pushConfigToPc,
  isPcSyncOnline,
};
