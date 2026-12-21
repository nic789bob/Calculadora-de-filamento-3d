// Script de datos iniciales (seed): crea los usuarios de prueba con contraseñas cifradas en bcrypt
// y carga productos de ejemplo únicamente si la base de datos está vacía.
const bcrypt = require('bcryptjs');
const { initDatabase, queryOne, execute, readSharedConfig, writeSharedConfig, closeDatabase, getEngineInfo } = require('./index');
const { calcularPieza, DEFAULT_CONFIG } = require('../utils/pricing');
const { fmtFechaAhora12h } = require('../utils/dates');

// Usuarios iniciales por defecto
const DEMO_USERS = [
  {
    nombre: 'Nicolas Cala',
    email: process.env.SEED_ADMIN_EMAIL || 'calanicolas608@gmail.com',
    password: process.env.SEED_ADMIN_PASSWORD || '1034777548',
    rol: 'admin',
  },
  {
    nombre: 'Operador Distrito 3D',
    email: process.env.SEED_OPERATOR_USER || 'operador',
    password: process.env.SEED_OPERATOR_PASSWORD || '8545',
    rol: 'operador',
  },
];

// Datos iniciales de ejemplo que se cargan únicamente si el catálogo está vacío
const SAMPLE_PRODUCTS = [
  { referencia: 'REF-001', producto: 'Llavero Yamaha 3D', gramos: 1.97, horas: 0, minutos: 14, segundos: 48, usa_cadena: true, margen_pct: 400 },
  { referencia: 'REF-002', producto: 'Llavero Casco Deportivo', gramos: 4.79, horas: 0, minutos: 40, segundos: 0, usa_cadena: true, margen_pct: 300 },
  { referencia: 'REF-003', producto: 'Pokebola Coleccionable', gramos: 30.0, horas: 1, minutos: 25, segundos: 0, usa_bolsa: true, margen_pct: 320 },
  { referencia: 'REF-004', producto: 'Astronauta Decorativo', gramos: 37.0, horas: 2, minutos: 35, segundos: 0, margen_pct: 300 },
  { referencia: 'REF-005', producto: 'Clicker Mecánico 4 Espacios', gramos: 20.45, horas: 1, minutos: 3, segundos: 0, costo_otros_materiales: 2600, margen_pct: 290 },
  { referencia: 'REF-006', producto: 'Lagartija Articulada', gramos: 41.28, horas: 2, minutos: 34, segundos: 0, lleva_pintura: true, margen_pct: 125 },
];

async function ensureSeedData({ silent = false } = {}) {
  await initDatabase();

  // Limpiar usuarios demo anteriores si existieran
  await execute('DELETE FROM usuarios WHERE LOWER(email) IN ($1, $2)', [
    'admin@distrito3d.local',
    'operador@distrito3d.local',
  ]);

  // 1. Usuarios de prueba (crear o actualizar hash/rol de forma idempotente)
  for (const u of DEMO_USERS) {
    const emailNorm = u.email.trim().toLowerCase();
    const exists = await queryOne('SELECT id, password_hash FROM usuarios WHERE LOWER(email) = $1', [emailNorm]);
    if (!exists) {
      const hash = await bcrypt.hash(u.password, 10);
      await queryOne(
        `INSERT INTO usuarios (nombre, email, password_hash, rol)
         VALUES ($1, $2, $3, $4)
         RETURNING id`,
        [u.nombre, emailNorm, hash, u.rol]
      );
      if (!silent) console.log(`[SEED] Usuario de prueba creado: ${emailNorm} (${u.rol})`);
    } else {
      const samePass = await bcrypt.compare(u.password, exists.password_hash);
      if (!samePass) {
        const hash = await bcrypt.hash(u.password, 10);
        await execute(
          'UPDATE usuarios SET nombre = $1, password_hash = $2, rol = $3 WHERE id = $4',
          [u.nombre, hash, u.rol, exists.id]
        );
        if (!silent) console.log(`[SEED] Usuario de prueba actualizado: ${emailNorm} (${u.rol})`);
      }
    }
  }

  // 2. Configuración base por defecto (si no existe)
  const cfgRow = await queryOne('SELECT clave FROM configuracion WHERE clave = $1', ['distrito3d_config']);
  if (!cfgRow) {
    const current = await readSharedConfig();
    await writeSharedConfig(current || DEFAULT_CONFIG);
  }

  // 3. Productos y orden demo SOLO si la BD está vacía (nunca sobrescribe los productos reales de PC)
  const prodCount = await queryOne('SELECT COUNT(*) AS total FROM consultas');
  if (Number(prodCount?.total || 0) === 0) {
    const config = await readSharedConfig();
    const fecha = fmtFechaAhora12h();
    const createdProducts = [];

    for (const p of SAMPLE_PRODUCTS) {
      const calc = calcularPieza(p, config);
      const itemCot = { fecha, referencia: p.referencia, producto: p.producto, cliente: 'General', ...calc, piezas: [] };
      const row = await queryOne(
        `INSERT INTO consultas (
          fecha, referencia, producto, cliente, gramos, tiempo_formateado, horas_totales,
          adicionales_json, costo_material, costo_tiempo, costo_adicionales,
          costo_produccion_unit, margen_pct, monto_extra, precio_venta_unit,
          ganancia_unit_normal, cantidad_lote, descuento_mayoreo_pct,
          precio_unit_mayoreo, ganancia_unit_mayoreo, costo_total_lote,
          ganancia_total_lote, valor_total_exportar, escalas_json,
          items_cotizacion_json, modo_venta, estado_pago, monto_abono, saldo_pendiente,
          piezas_json
        ) VALUES (
          $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$30
        ) RETURNING *`,
        [
          fecha,
          p.referencia,
          p.producto,
          'General',
          calc.gramos,
          calc.tiempo_formateado,
          calc.horas_totales,
          JSON.stringify(calc.adicionales),
          calc.costo_material,
          calc.costo_tiempo,
          calc.costo_adicionales,
          calc.costo_produccion_unit,
          calc.margen_pct,
          calc.monto_extra,
          calc.precio_venta_unit,
          calc.ganancia_unit_normal,
          1,
          0,
          calc.precio_venta_unit,
          calc.ganancia_unit_normal,
          calc.costo_produccion_unit,
          calc.ganancia_unit_normal,
          calc.precio_venta_unit,
          JSON.stringify(calc.escalas),
          JSON.stringify([itemCot]),
          'Unidades',
          'Pendiente',
          0,
          calc.precio_venta_unit,
          '[]',
        ]
      );
      createdProducts.push({ ...row, calc });
    }

    const ordCount = await queryOne('SELECT COUNT(*) AS total FROM ordenes');
    if (Number(ordCount?.total || 0) === 0 && createdProducts.length >= 2) {
      const p1 = createdProducts[0];
      const cant1 = 12;
      const pUnit1 = p1.calc.precio_venta_unit * 0.95;
      const sub1 = pUnit1 * cant1;
      const cost1 = p1.calc.costo_produccion_unit * cant1;
      const envio1 = 7100;

      await queryOne(
        `INSERT INTO ordenes (
          numero_orden, fecha, cliente, resumen_items, cantidad_total,
          costo_total, ganancia_total, valor_total, estado_pago,
          monto_abono, saldo_pendiente, items_json, notas, generado_por,
          costo_envio, pasajes_envio
        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
        RETURNING id`,
        [
          'ORD-0001',
          fecha,
          'MotoSafe Bogotá',
          `[${p1.referencia}] ${p1.producto} (x${cant1})`,
          cant1,
          cost1 + envio1,
          sub1 - cost1,
          sub1 + envio1,
          'Abono Parcial',
          15000,
          Math.max(0, sub1 + envio1 - 15000),
          JSON.stringify([
            {
              referencia: p1.referencia,
              producto: p1.producto,
              modo_venta: 'Mayoreo',
              cantidad_lote: cant1,
              descuento_mayoreo_pct: 5,
              costo_produccion_unit: p1.calc.costo_produccion_unit,
              precio_venta_unit: p1.calc.precio_venta_unit,
              precio_unit_mayoreo: pUnit1,
              costo_total_lote: cost1,
              ganancia_total_lote: sub1 - cost1,
              valor_total_exportar: sub1,
            },
          ]),
          'Pedido de prueba con 2 pasajes de envío en Bogotá',
          'Nicolas Cala',
          envio1,
          2,
        ]
      );
    }

    if (!silent) {
      console.log(`[SEED] Catálogo demo inicializado (${createdProducts.length} productos) en ${getEngineInfo().databaseLabel}`);
    }
  }
}

if (require.main === module) {
  ensureSeedData({ silent: false })
    .then(async () => {
      console.log('[SEED] Proceso finalizado con éxito.');
      await closeDatabase();
    })
    .catch((err) => {
      console.error('[SEED] Error:', err);
      process.exit(1);
    });
}

module.exports = { ensureSeedData };
