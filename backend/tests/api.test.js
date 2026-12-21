const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

// Usar BD SQLite temporal aislada para no tocar historial_distrito3d.db en pruebas automáticas
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'distrito3d-api-test-'));
const tmpDb = path.join(tmpDir, 'test.db');
const tmpCfg = path.join(tmpDir, 'config.json');

process.env.NODE_ENV = 'test';
process.env.DB_CLIENT = 'sqlite';
process.env.SQLITE_DB_PATH = tmpDb;
process.env.SHARED_CONFIG_PATH = tmpCfg;
process.env.JWT_SECRET = 'test_secret_distrito3d_2026';

const createApp = require('../src/app');
const { initDatabase, closeDatabase } = require('../src/db');
const { ensureSeedData } = require('../src/db/seed');

let server;
let baseUrl;
let token;
let createdProductId;
let createdQuoteId;
let createdOrderId;

async function api(method, endpoint, body = null, authToken = null) {
  const headers = { 'Content-Type': 'application/json' };
  if (authToken) headers.Authorization = `Bearer ${authToken}`;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  return { status: res.status, data };
}

describe('Distrito 3D Móvil — Pruebas integrales de API REST', () => {
  before(async () => {
    await initDatabase();
    await ensureSeedData({ silent: true });
    const app = createApp();
    await new Promise((resolve) => {
      server = app.listen(0, '127.0.0.1', () => {
        const { port } = server.address();
        baseUrl = `http://127.0.0.1:${port}`;
        resolve();
      });
    });
  });

  after(async () => {
    if (server) {
      await new Promise((resolve) => server.close(resolve));
    }
    await closeDatabase();
    fs.rmSync(tmpDir, { recursive: true, force: true });
  });

  it('GET /api/health responde con estado del motor y conteos', async () => {
    const res = await api('GET', '/api/health');
    assert.equal(res.status, 200);
    assert.equal(res.data.ok, true);
    assert.ok(res.data.counts.productos >= 6);
    assert.ok(res.data.counts.usuarios >= 2);
  });

  it('Bloquea rutas privadas sin JWT (401)', async () => {
    const res = await api('GET', '/api/products');
    assert.equal(res.status, 401);
  });

  it('POST /api/auth/register y /api/auth/login validan entradas y devuelven JWT', async () => {
    const bad = await api('POST', '/api/auth/register', {
      nombre: 'A',
      email: 'no-es-correo',
      password: '123',
    });
    assert.equal(bad.status, 400);

    const reg = await api('POST', '/api/auth/register', {
      nombre: 'Laura Gómez',
      email: 'laura@distrito3d.test',
      password: 'Password123*',
    });
    assert.equal(reg.status, 201);
    assert.ok(reg.data.token);

    const loginFail = await api('POST', '/api/auth/login', {
      email: 'laura@distrito3d.test',
      password: 'incorrecta',
    });
    assert.equal(loginFail.status, 401);

    const loginAdmin = await api('POST', '/api/auth/login', {
      email: 'calanicolas608@gmail.com',
      password: '1034777548',
    });
    assert.equal(loginAdmin.status, 200);
    assert.equal(loginAdmin.data.user.rol, 'admin');

    const loginOp = await api('POST', '/api/auth/login', {
      email: 'operador',
      password: '8545',
    });
    assert.equal(loginOp.status, 200);
    assert.equal(loginOp.data.user.rol, 'operador');

    const loginOk = await api('POST', '/api/auth/login', {
      email: 'laura@distrito3d.test',
      password: 'Password123*',
    });
    assert.equal(loginOk.status, 200);
    token = loginOk.data.token;
    assert.equal(loginOk.data.user.email, 'laura@distrito3d.test');
  });

  it('CRUD completo de Productos con cálculo exacto y bloqueo de referencia duplicada', async () => {
    const list = await api('GET', '/api/products', null, token);
    assert.equal(list.status, 200);
    assert.ok(list.data.products.length >= 6);

    const nextRef = await api('GET', '/api/products/next-ref', null, token);
    assert.equal(nextRef.status, 200);
    assert.match(nextRef.data.referencia, /^REF-\d{3}$/);

    const created = await api(
      'POST',
      '/api/products',
      {
        referencia: nextRef.data.referencia,
        producto: 'Soporte Celular Articulado',
        gramos: 20,
        horas: 1,
        minutos: 30,
        segundos: 0,
        usa_bolsa: true,
        margen_pct: 150,
      },
      token
    );
    assert.equal(created.status, 201);
    createdProductId = created.data.product.id;
    // Costo = 20*55 (1100) + 1.5*500 (750) + 300 (bolsa) = 2150; Precio (+150%) = 5375
    assert.equal(Math.round(created.data.product.costo_produccion_unit), 2150);
    assert.equal(Math.round(created.data.product.precio_venta_unit), 5375);

    const dup = await api(
      'POST',
      '/api/products',
      {
        referencia: nextRef.data.referencia,
        producto: 'Duplicado',
        gramos: 10,
      },
      token
    );
    assert.equal(dup.status, 409);

    const updated = await api(
      'PUT',
      `/api/products/${createdProductId}`,
      {
        producto: 'Soporte Celular Pro',
        margen_pct: 200,
      },
      token
    );
    assert.equal(updated.status, 200);
    assert.equal(updated.data.product.producto, 'Soporte Celular Pro');
    assert.equal(Math.round(updated.data.product.precio_venta_unit), 6450);
  });

  it('Cotizaciones multi-referencia con mayoreo global y envío Bogotá', async () => {
    const prod = await api('GET', `/api/products/${createdProductId}`, null, token);
    const p = prod.data.product;

    const createdQuote = await api(
      'POST',
      '/api/quotes',
      {
        cliente: 'Tienda Gamer Bogotá',
        notas: 'Entrega viernes',
        aplicar_mayoreo_global: true,
        pasajes_envio: 2,
        costo_envio: 7100,
        items: [
          {
            product_id: p.id,
            referencia: p.referencia,
            producto: p.producto,
            gramos: p.gramos,
            tiempo_formateado: p.tiempo_formateado,
            horas_totales: p.horas_totales,
            costo_produccion_unit: p.costo_produccion_unit,
            precio_venta_unit: p.precio_venta_unit,
            cantidad_lote: 12,
            modo_venta: 'Mayoreo',
          },
        ],
      },
      token
    );
    assert.equal(createdQuote.status, 201);
    createdQuoteId = createdQuote.data.quote.id;
    assert.equal(createdQuote.data.quote.items[0].descuento_mayoreo_pct, 5);
    assert.equal(createdQuote.data.quote.costo_envio, 7100);
    // Subtotal = 6450 * 0.95 * 12 = 73530; Total = 73530 + 7100 = 80630
    assert.equal(Math.round(createdQuote.data.quote.valor_total), 80630);
    // Saldo empresa = 2150 * 12 + 7100 = 32900; Ganancia limpia = 73530 - 25800 = 47730
    assert.equal(Math.round(createdQuote.data.quote.costo_total + createdQuote.data.quote.ganancia_total), 80630);

    const listQ = await api('GET', '/api/quotes', null, token);
    assert.equal(listQ.status, 200);
    assert.equal(listQ.data.quotes.length, 1);
  });

  it('Órdenes, abonos parciales, regla 100% Pagado y limpieza', async () => {
    const q = (await api('GET', `/api/quotes/${createdQuoteId}`, null, token)).data.quote;
    const ord = await api(
      'POST',
      '/api/orders',
      {
        cliente: q.cliente,
        notas: q.notas,
        items: q.items,
        costo_envio: q.costo_envio,
        pasajes_envio: q.pasajes_envio,
        monto_abono: 30000,
        generado_por: 'Laura Gómez',
      },
      token
    );
    assert.equal(ord.status, 201);
    createdOrderId = ord.data.order.id;
    assert.equal(ord.data.order.estado_pago, 'Abono Parcial');
    assert.equal(Math.round(ord.data.order.saldo_pendiente), 50630);

    const pay = await api(
      'PATCH',
      `/api/orders/${createdOrderId}/payment`,
      { abono_adicional: 50630 },
      token
    );
    assert.equal(pay.status, 200);
    assert.equal(pay.data.order.estado_pago, 'Pagado');
    assert.equal(pay.data.order.saldo_pendiente, 0);

    const delOrd = await api('DELETE', `/api/orders/${createdOrderId}`, null, token);
    assert.equal(delOrd.status, 200);
    const delQuote = await api('DELETE', `/api/quotes/${createdQuoteId}`, null, token);
    assert.equal(delQuote.status, 200);
    const delProd = await api('DELETE', `/api/products/${createdProductId}`, null, token);
    assert.equal(delProd.status, 200);
  });

  it('Cifrado y firma Encrypt-then-MAC de autodescubrimiento remoto en la nube', () => {
    const { encryptPayload, decryptPayload, deriveTopic } = require('../src/services/cloudDiscovery');
    const key = 'clave-prueba-remota-2026';
    const tokenCloud = encryptPayload({ url: 'https://demo-distrito3d.trycloudflare.com', host: 'PC', ts: 12345 }, key);
    assert.ok(tokenCloud.startsWith('D3DM1:'));
    assert.match(deriveTopic(key), /^d3dm_[a-f0-9]{28}$/);

    const decoded = decryptPayload(tokenCloud, key);
    assert.equal(decoded.url, 'https://demo-distrito3d.trycloudflare.com');
    assert.equal(decryptPayload(tokenCloud, 'clave-incorrecta'), null);
  });
});
