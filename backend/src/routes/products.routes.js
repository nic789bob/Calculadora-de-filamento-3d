// Rutas CRUD del catálogo de productos 3D (/api/products): valida referencias únicas, calcula precios
// y sincroniza cada cambio en tiempo real con Distrito 3D PC si está abierto.
const express = require('express');
const { queryAll, queryOne, execute, readSharedConfig } = require('../db');
const { authRequired } = require('../middleware/auth');
const { AppError } = require('../middleware/errorHandler');
const { callPcRpc } = require('../services/pcSyncBridge');
const { fmtFechaAhora12h, fmtFecha12h } = require('../utils/dates');
const {
  calcularPieza,
  safeJsonParse,
  extraerNumRefEstandar,
  formatearReferenciaEstandar,
  normalizarReferencia,
} = require('../utils/pricing');

const router = express.Router();

router.use(authRequired);

function serializeProduct(row) {
  return {
    id: Number(row.id),
    fecha: row.fecha || '',
    referencia: row.referencia || '',
    producto: row.producto || '',
    cliente: row.cliente || 'General',
    gramos: Number(row.gramos || 0),
    tiempo_formateado: row.tiempo_formateado || '0h 0m 0s',
    horas_totales: Number(row.horas_totales || 0),
    adicionales: safeJsonParse(row.adicionales_json, {
      usa_cadena: false,
      usa_bolsa: false,
      lleva_pintura: false,
      lleva_barniz: false,
      costo_otros_materiales: 0,
      detalle: {},
    }),
    costo_material: Number(row.costo_material || 0),
    costo_tiempo: Number(row.costo_tiempo || 0),
    costo_adicionales: Number(row.costo_adicionales || 0),
    costo_produccion_unit: Number(row.costo_produccion_unit || 0),
    margen_pct: Number(row.margen_pct || 0),
    monto_extra: Number(row.monto_extra || 0),
    precio_venta_unit: Number(row.precio_venta_unit || 0),
    ganancia_unit_normal: Number(row.ganancia_unit_normal || 0),
    cantidad_lote: Number(row.cantidad_lote || 1),
    descuento_mayoreo_pct: Number(row.descuento_mayoreo_pct || 0),
    precio_unit_mayoreo: Number(row.precio_unit_mayoreo || row.precio_venta_unit || 0),
    ganancia_unit_mayoreo: Number(row.ganancia_unit_mayoreo || row.ganancia_unit_normal || 0),
    costo_total_lote: Number(row.costo_total_lote || row.costo_produccion_unit || 0),
    ganancia_total_lote: Number(row.ganancia_total_lote || row.ganancia_unit_normal || 0),
    valor_total_exportar: Number(row.valor_total_exportar || row.precio_venta_unit || 0),
    escalas: safeJsonParse(row.escalas_json, []),
    modo_venta: row.modo_venta || 'Unidades',
    piezas: safeJsonParse(row.piezas_json, []),
  };
}

function sortProducts(rows) {
  return [...rows].sort((a, b) => {
    const na = extraerNumRefEstandar(a.referencia);
    const nb = extraerNumRefEstandar(b.referencia);
    const ka = na !== null ? na : 1e9;
    const kb = nb !== null ? nb : 1e9;
    if (ka !== kb) return ka - kb;
    return Number(a.id) - Number(b.id);
  });
}

async function encontrarDuplicadoRef(referencia, excluirId = null) {
  const clave = normalizarReferencia(referencia);
  if (!clave) return null;
  const rows = excluirId
    ? await queryAll('SELECT id, referencia, producto FROM consultas WHERE id != $1', [excluirId])
    : await queryAll('SELECT id, referencia, producto FROM consultas');
  for (const r of rows) {
    if (normalizarReferencia(r.referencia) === clave) {
      return r;
    }
  }
  return null;
}

async function calcularSiguienteReferencia() {
  const rows = await queryAll('SELECT referencia FROM consultas');
  let maxNum = 0;
  const existentes = new Set();
  for (const r of rows) {
    const ref = String(r.referencia || '').trim();
    const norm = normalizarReferencia(ref);
    if (norm) existentes.add(norm);
    const m = ref.match(/REF[-_\s]*(\d+)/i);
    if (m) {
      const n = Number(m[1]);
      if (n > maxNum) maxNum = n;
    }
  }
  let siguiente = maxNum + 1;
  while (existentes.has(`REF-${siguiente}`)) {
    siguiente += 1;
  }
  return `REF-${String(siguiente).padStart(3, '0')}`;
}

/**
 * GET /api/products/next-ref
 * Calcula el siguiente código REF-XXX disponible en el catálogo compartido.
 */
router.get('/next-ref', async (req, res, next) => {
  try {
    const referencia = await calcularSiguienteReferencia();
    res.json({ ok: true, referencia });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/products?q=texto
 * Lista todos los productos del catálogo (compartidos con la BD de PC).
 */
router.get('/', async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim().toLowerCase();
    const rows = await queryAll('SELECT * FROM consultas');
    let productos = sortProducts(rows).map(serializeProduct);

    if (q) {
      productos = productos.filter(
        (p) =>
          p.referencia.toLowerCase().includes(q) ||
          p.producto.toLowerCase().includes(q) ||
          p.cliente.toLowerCase().includes(q)
      );
    }

    res.json({
      ok: true,
      total: productos.length,
      products: productos,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/products/:id
 */
router.get('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de producto inválido.', 400);
    }
    const row = await queryOne('SELECT * FROM consultas WHERE id = $1', [id]);
    if (!row) {
      throw new AppError('Producto no encontrado en el catálogo.', 404);
    }
    res.json({ ok: true, product: serializeProduct(row) });
  } catch (err) {
    next(err);
  }
});

/**
 * POST /api/products
 * Crea un nuevo producto en la tabla compartida consultas recalculando costos y escalas.
 */
router.post('/', async (req, res, next) => {
  try {
    const body = req.body || {};
    const producto = String(body.producto || '').trim();
    if (producto.length < 2) {
      throw new AppError('El nombre del producto debe tener al menos 2 caracteres.', 400);
    }

    let refCod = formatearReferenciaEstandar(body.referencia || '');
    if (!refCod) {
      refCod = await calcularSiguienteReferencia();
    }
    if (refCod.toUpperCase() === 'SIN-REF') {
      throw new AppError('Debes ingresar un código de referencia válido (ej: REF-019).', 400);
    }

    const dup = await encontrarDuplicadoRef(refCod);
    if (dup) {
      throw new AppError(
        `El código de referencia '${refCod}' ya existe en el producto #${dup.id} (${dup.producto}).`,
        409
      );
    }

    if (Number(body.gramos) < 0 || Number(body.margen_pct) < 0 || Number(body.monto_extra || 0) < 0) {
      throw new AppError('Los gramos, margen y valor extra deben ser mayores o iguales a 0.', 400);
    }

    const config = await readSharedConfig();
    const calc = calcularPieza(body, config);
    const cliente = String(body.cliente || 'General').trim() || 'General';
    const fecha = body.fecha ? fmtFecha12h(body.fecha) : fmtFechaAhora12h();
    const piezas = Array.isArray(body.piezas) ? body.piezas : [];

    const itemCot = {
      fecha,
      referencia: refCod,
      producto,
      cliente,
      ...calc,
      piezas,
    };

    const datosPc = {
      fecha,
      referencia: refCod,
      producto,
      cliente,
      gramos: calc.gramos,
      tiempo_formateado: calc.tiempo_formateado,
      horas_totales: calc.horas_totales,
      adicionales: calc.adicionales,
      costo_material: calc.costo_material,
      costo_tiempo: calc.costo_tiempo,
      costo_adicionales: calc.costo_adicionales,
      costo_produccion_unit: calc.costo_produccion_unit,
      margen_pct: calc.margen_pct,
      monto_extra: calc.monto_extra,
      precio_venta_unit: calc.precio_venta_unit,
      ganancia_unit_normal: calc.ganancia_unit_normal,
      cantidad_lote: calc.cantidad_lote,
      descuento_mayoreo_pct: calc.descuento_mayoreo_pct,
      precio_unit_mayoreo: calc.precio_unit_mayoreo,
      ganancia_unit_mayoreo: calc.ganancia_unit_mayoreo,
      costo_total_lote: calc.costo_total_lote,
      ganancia_total_lote: calc.ganancia_total_lote,
      valor_total_exportar: calc.valor_total_exportar,
      escalas: calc.escalas,
      items_cotizacion: [itemCot],
      modo_venta: calc.modo_venta,
      estado_pago: 'Pendiente',
      monto_abono: 0,
      saldo_pendiente: calc.valor_total_exportar,
      piezas,
    };

    let inserted = null;
    const pcRpc = await callPcRpc('guardar_consulta', [datosPc]);
    if (pcRpc.handled && pcRpc.result) {
      inserted = await queryOne('SELECT * FROM consultas WHERE id = $1', [Number(pcRpc.result)]);
    }

    if (!inserted) {
      inserted = await queryOne(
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
          refCod,
          producto,
          cliente,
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
          calc.cantidad_lote,
          calc.descuento_mayoreo_pct,
          calc.precio_unit_mayoreo,
          calc.ganancia_unit_mayoreo,
          calc.costo_total_lote,
          calc.ganancia_total_lote,
          calc.valor_total_exportar,
          JSON.stringify(calc.escalas),
          JSON.stringify([itemCot]),
          calc.modo_venta,
          'Pendiente',
          0,
          calc.valor_total_exportar,
          JSON.stringify(piezas),
        ]
      );
    }

    res.status(201).json({
      ok: true,
      message: `Producto ${refCod} guardado en el catálogo.`,
      product: serializeProduct(inserted),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * PUT /api/products/:id
 * Actualiza un producto existente en el catálogo.
 */
router.put('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de producto inválido.', 400);
    }

    const existing = await queryOne('SELECT * FROM consultas WHERE id = $1', [id]);
    if (!existing) {
      throw new AppError('Producto no encontrado en el catálogo.', 404);
    }

    const body = req.body || {};
    const producto = String(body.producto ?? existing.producto).trim();
    if (producto.length < 2) {
      throw new AppError('El nombre del producto debe tener al menos 2 caracteres.', 400);
    }

    const refCod = formatearReferenciaEstandar(body.referencia ?? existing.referencia);
    if (!refCod || refCod.toUpperCase() === 'SIN-REF') {
      throw new AppError('Debes ingresar un código de referencia válido.', 400);
    }

    const dup = await encontrarDuplicadoRef(refCod, id);
    if (dup) {
      throw new AppError(
        `El código de referencia '${refCod}' ya pertenece al producto #${dup.id} (${dup.producto}).`,
        409
      );
    }

    const config = await readSharedConfig();
    const calc = calcularPieza(
      {
        gramos: body.gramos ?? existing.gramos,
        horas: body.horas,
        minutos: body.minutos,
        segundos: body.segundos,
        horas_totales: body.horas === undefined ? (body.horas_totales ?? existing.horas_totales) : undefined,
        adicionales: body.adicionales ?? safeJsonParse(existing.adicionales_json, {}),
        margen_pct: body.margen_pct ?? existing.margen_pct,
        monto_extra: body.monto_extra ?? existing.monto_extra,
        modo_venta: body.modo_venta ?? existing.modo_venta,
        cantidad_lote: body.cantidad_lote ?? existing.cantidad_lote,
        descuento_mayoreo_pct: body.descuento_mayoreo_pct,
      },
      config
    );

    const cliente = String(body.cliente ?? existing.cliente ?? 'General').trim() || 'General';
    const fecha = body.fecha ? fmtFecha12h(body.fecha) : existing.fecha || fmtFechaAhora12h();
    const piezas = Array.isArray(body.piezas) ? body.piezas : safeJsonParse(existing.piezas_json, []);

    const itemCot = {
      fecha,
      referencia: refCod,
      producto,
      cliente,
      ...calc,
      piezas,
    };

    const datosPcUpd = {
      fecha,
      referencia: refCod,
      producto,
      cliente,
      gramos: calc.gramos,
      tiempo_formateado: calc.tiempo_formateado,
      horas_totales: calc.horas_totales,
      adicionales: calc.adicionales,
      costo_material: calc.costo_material,
      costo_tiempo: calc.costo_tiempo,
      costo_adicionales: calc.costo_adicionales,
      costo_produccion_unit: calc.costo_produccion_unit,
      margen_pct: calc.margen_pct,
      monto_extra: calc.monto_extra,
      precio_venta_unit: calc.precio_venta_unit,
      ganancia_unit_normal: calc.ganancia_unit_normal,
      cantidad_lote: calc.cantidad_lote,
      descuento_mayoreo_pct: calc.descuento_mayoreo_pct,
      precio_unit_mayoreo: calc.precio_unit_mayoreo,
      ganancia_unit_mayoreo: calc.ganancia_unit_mayoreo,
      costo_total_lote: calc.costo_total_lote,
      ganancia_total_lote: calc.ganancia_total_lote,
      valor_total_exportar: calc.valor_total_exportar,
      escalas: calc.escalas,
      items_cotizacion: [itemCot],
      modo_venta: calc.modo_venta,
      estado_pago: existing.estado_pago || 'Pendiente',
      monto_abono: Number(existing.monto_abono || 0),
      saldo_pendiente: calc.valor_total_exportar,
      piezas,
    };

    let updated = null;
    const pcRpcUpd = await callPcRpc('actualizar_consulta', [id, datosPcUpd]);
    if (pcRpcUpd.handled) {
      updated = await queryOne('SELECT * FROM consultas WHERE id = $1', [id]);
    }

    if (!updated) {
      updated = await queryOne(
        `UPDATE consultas SET
          fecha = $1,
          referencia = $2,
          producto = $3,
          cliente = $4,
          gramos = $5,
          tiempo_formateado = $6,
          horas_totales = $7,
          adicionales_json = $8,
          costo_material = $9,
          costo_tiempo = $10,
          costo_adicionales = $11,
          costo_produccion_unit = $12,
          margen_pct = $13,
          monto_extra = $14,
          precio_venta_unit = $15,
          ganancia_unit_normal = $16,
          cantidad_lote = $17,
          descuento_mayoreo_pct = $18,
          precio_unit_mayoreo = $19,
          ganancia_unit_mayoreo = $20,
          costo_total_lote = $21,
          ganancia_total_lote = $22,
          valor_total_exportar = $23,
          escalas_json = $24,
          items_cotizacion_json = $25,
          modo_venta = $26,
          saldo_pendiente = $27,
          piezas_json = $28
         WHERE id = $29
         RETURNING *`,
        [
          fecha,
          refCod,
          producto,
          cliente,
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
          calc.cantidad_lote,
          calc.descuento_mayoreo_pct,
          calc.precio_unit_mayoreo,
          calc.ganancia_unit_mayoreo,
          calc.costo_total_lote,
          calc.ganancia_total_lote,
          calc.valor_total_exportar,
          JSON.stringify(calc.escalas),
          JSON.stringify([itemCot]),
          calc.modo_venta,
          calc.valor_total_exportar,
          JSON.stringify(piezas),
          id,
        ]
      );
    }

    res.json({
      ok: true,
      message: `Producto ${refCod} actualizado correctamente.`,
      product: serializeProduct(updated),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * DELETE /api/products/:id
 */
router.delete('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de producto inválido.', 400);
    }
    const existing = await queryOne('SELECT id, referencia, producto FROM consultas WHERE id = $1', [id]);
    if (!existing) {
      throw new AppError('Producto no encontrado.', 404);
    }
    const pcRpcDel = await callPcRpc('eliminar_consulta', [id], { reordenar: true });
    if (!pcRpcDel.handled) {
      await execute('DELETE FROM consultas WHERE id = $1', [id]);
    }
    res.json({
      ok: true,
      message: `Producto ${existing.referencia} eliminado del catálogo.`,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
