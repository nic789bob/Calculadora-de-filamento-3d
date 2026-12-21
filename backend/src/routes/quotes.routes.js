// Rutas de cotizaciones multi-referencia (/api/quotes): cálculo verificado en servidor, guardado e historial.
const express = require('express');
const { queryAll, queryOne, execute, readSharedConfig } = require('../db');
const { authRequired } = require('../middleware/auth');
const { AppError } = require('../middleware/errorHandler');
const { fmtFechaAhora12h } = require('../utils/dates');
const {
  calcularPieza,
  obtenerDescuentoParaCantidad,
  safeJsonParse,
  toNum,
} = require('../utils/pricing');

const router = express.Router();

router.use(authRequired);

function serializeQuote(row) {
  return {
    id: Number(row.id),
    codigo: row.codigo || '',
    fecha: row.fecha || '',
    cliente: row.cliente || 'Cliente General',
    notas: row.notas || '',
    aplicar_mayoreo_global: Boolean(row.aplicar_mayoreo_global),
    cantidad_total: Number(row.cantidad_total || 0),
    subtotal_productos: Number(row.subtotal_productos || 0),
    costo_envio: Number(row.costo_envio || 0),
    pasajes_envio: Number(row.pasajes_envio || 0),
    costo_total: Number(row.costo_total || 0),
    ganancia_total: Number(row.ganancia_total || 0),
    valor_total: Number(row.valor_total || 0),
    items: safeJsonParse(row.items_json, []),
    creado_por: row.creado_por || '',
    usuario_id: row.usuario_id ? Number(row.usuario_id) : null,
  };
}

async function calcularSiguienteCodigoCotizacion() {
  const rows = await queryAll('SELECT codigo FROM cotizaciones');
  let maxNum = 0;
  for (const r of rows) {
    const m = String(r.codigo || '').match(/COT[-_\s]*(\d+)/i);
    if (m) {
      const n = Number(m[1]);
      if (n > maxNum) maxNum = n;
    }
  }
  return `COT-${String(maxNum + 1).padStart(4, '0')}`;
}

/**
 * Normaliza y recalcula una lista de ítems de cotización con reglas de Distrito 3D.
 */
function recalcularItemsCotizacion(rawItems, config, aplicarMayoreoGlobal = false) {
  if (!Array.isArray(rawItems) || rawItems.length === 0) {
    throw new AppError('Agrega al menos un producto a la cotización.', 400);
  }

  const escalasCfg = config.escalas_mayoreo || [];
  const cantidadGlobal = rawItems.reduce((acc, it) => acc + Math.max(1, Math.round(toNum(it.cantidad_lote, 1))), 0);
  const descGlobal = aplicarMayoreoGlobal ? obtenerDescuentoParaCantidad(cantidadGlobal, escalasCfg) : 0;

  return rawItems.map((it) => {
    const cantidad = Math.max(1, Math.round(toNum(it.cantidad_lote, 1)));
    const modoVenta = aplicarMayoreoGlobal
      ? 'Mayoreo'
      : it.modo_venta === 'Mayoreo'
      ? 'Mayoreo'
      : it.modo_venta === 'Personalizado'
      ? 'Personalizado'
      : 'Unidades';

    const costoUnit = Math.max(0, toNum(it.costo_produccion_unit, 0));
    const precioDetal = Math.max(0, toNum(it.precio_venta_unit, 0));

    let descPct = 0;
    if (aplicarMayoreoGlobal) {
      descPct = descGlobal;
    } else if (modoVenta === 'Mayoreo') {
      descPct =
        it.descuento_mayoreo_pct !== undefined && it.descuento_mayoreo_pct !== null
          ? Math.max(0, Math.min(95, toNum(it.descuento_mayoreo_pct, 0)))
          : obtenerDescuentoParaCantidad(cantidad, escalasCfg);
    } else if (modoVenta === 'Personalizado') {
      descPct = Math.max(0, Math.min(95, toNum(it.descuento_mayoreo_pct, 0)));
    }

    const ahorroUnit = precioDetal * (descPct / 100);
    const precioFinalUnit = precioDetal - ahorroUnit;
    const ganUnitFinal = precioFinalUnit - costoUnit;
    const costoTotalLote = costoUnit * cantidad;
    const valorTotal = precioFinalUnit * cantidad;
    const ganTotalLote = valorTotal - costoTotalLote;

    return {
      product_id: it.product_id || it.id || null,
      referencia: String(it.referencia || '').trim(),
      producto: String(it.producto || 'Pieza 3D').trim() || 'Pieza 3D',
      gramos: Math.max(0, toNum(it.gramos, 0)),
      tiempo_formateado: String(it.tiempo_formateado || '0h 0m 0s'),
      horas_totales: Math.max(0, toNum(it.horas_totales, 0)),
      modo_venta: modoVenta,
      costo_produccion_unit: costoUnit,
      precio_venta_unit: precioDetal,
      ganancia_unit_normal: precioDetal - costoUnit,
      cantidad_lote: cantidad,
      descuento_mayoreo_pct: descPct,
      ahorro_unit_mayoreo: ahorroUnit,
      precio_unit_mayoreo: precioFinalUnit,
      ganancia_unit_mayoreo: ganUnitFinal,
      costo_total_lote: costoTotalLote,
      ganancia_total_lote: ganTotalLote,
      valor_total_exportar: valorTotal,
      piezas: Array.isArray(it.piezas) ? it.piezas : [],
      escalas: Array.isArray(it.escalas) ? it.escalas : [],
    };
  });
}

/**
 * POST /api/quotes/calculate
 * Calcula en servidor una pieza individual con los costos base vigentes.
 */
router.post('/calculate', async (req, res, next) => {
  try {
    const config = await readSharedConfig();
    const resultado = calcularPieza(req.body || {}, config);
    res.json({ ok: true, calculation: resultado, costos_base: config.costos_base });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/quotes
 * Lista el historial de cotizaciones guardadas en la base de datos.
 */
router.get('/', async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim().toLowerCase();
    const rows = await queryAll('SELECT * FROM cotizaciones ORDER BY id DESC');
    let quotes = rows.map(serializeQuote);

    if (q) {
      quotes = quotes.filter(
        (c) =>
          c.codigo.toLowerCase().includes(q) ||
          c.cliente.toLowerCase().includes(q) ||
          c.notas.toLowerCase().includes(q) ||
          c.items.some(
            (it) =>
              String(it.producto || '').toLowerCase().includes(q) ||
              String(it.referencia || '').toLowerCase().includes(q)
          )
      );
    }

    res.json({ ok: true, total: quotes.length, quotes });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/quotes/:id
 */
router.get('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de cotización inválido.', 400);
    }
    const row = await queryOne('SELECT * FROM cotizaciones WHERE id = $1', [id]);
    if (!row) {
      throw new AppError('Cotización no encontrada.', 404);
    }
    res.json({ ok: true, quote: serializeQuote(row) });
  } catch (err) {
    next(err);
  }
});

/**
 * POST /api/quotes
 * Guarda una cotización multi-referencia en la base de datos con cálculos verificados.
 */
router.post('/', async (req, res, next) => {
  try {
    const body = req.body || {};
    const config = await readSharedConfig();
    const aplicarGlobal = Boolean(body.aplicar_mayoreo_global);
    const items = recalcularItemsCotizacion(body.items, config, aplicarGlobal);

    const cliente = String(body.cliente || 'Cliente General').trim() || 'Cliente General';
    const notas = String(body.notas || '').trim();
    const pasajesEnvio = Math.max(0, Math.round(toNum(body.pasajes_envio, 0)));
    const costoEnvio = Math.max(0, toNum(body.costo_envio, 0));

    const cantidadTotal = items.reduce((acc, it) => acc + it.cantidad_lote, 0);
    const subtotalProductos = items.reduce((acc, it) => acc + it.valor_total_exportar, 0);
    const costoProduccion = items.reduce((acc, it) => acc + it.costo_total_lote, 0);
    const gananciaTotal = subtotalProductos - costoProduccion;
    const costoTotal = costoProduccion + costoEnvio;
    const valorTotal = subtotalProductos + costoEnvio;

    const codigo = await calcularSiguienteCodigoCotizacion();
    const fecha = fmtFechaAhora12h();

    const inserted = await queryOne(
      `INSERT INTO cotizaciones (
        codigo, fecha, cliente, notas, aplicar_mayoreo_global,
        cantidad_total, subtotal_productos, costo_envio, pasajes_envio,
        costo_total, ganancia_total, valor_total, items_json, creado_por, usuario_id
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
      RETURNING *`,
      [
        codigo,
        fecha,
        cliente,
        notas,
        aplicarGlobal ? 1 : 0,
        cantidadTotal,
        subtotalProductos,
        costoEnvio,
        pasajesEnvio,
        costoTotal,
        gananciaTotal,
        valorTotal,
        JSON.stringify(items),
        req.user?.nombre || 'Operador',
        req.user?.id || null,
      ]
    );

    res.status(201).json({
      ok: true,
      message: `Cotización ${codigo} guardada correctamente.`,
      quote: serializeQuote(inserted),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * DELETE /api/quotes/:id
 */
router.delete('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de cotización inválido.', 400);
    }
    const existing = await queryOne('SELECT id, codigo FROM cotizaciones WHERE id = $1', [id]);
    if (!existing) {
      throw new AppError('Cotización no encontrada.', 404);
    }
    await execute('DELETE FROM cotizaciones WHERE id = $1', [id]);
    res.json({
      ok: true,
      message: `Cotización ${existing.codigo} eliminada.`,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
