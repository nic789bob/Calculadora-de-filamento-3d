// Rutas de órdenes y saldos pendientes (/api/orders): filtros por día/estado, resumen financiero,
// creación de órdenes, abonos con regla automática de 100% Pagado y sincronización en vivo con PC.
const express = require('express');
const { queryAll, queryOne, execute } = require('../db');
const { authRequired } = require('../middleware/auth');
const { AppError } = require('../middleware/errorHandler');
const { callPcRpc } = require('../services/pcSyncBridge');
const { fmtFechaAhora12h, fmtFecha12h, claveOrdenFechaIso, extraerDiaIso } = require('../utils/dates');
const {
  safeJsonParse,
  toNum,
  normalizarNumeroOrden,
  normalizarPagoOrden,
} = require('../utils/pricing');

const router = express.Router();

router.use(authRequired);

function serializeOrder(row) {
  const valorTotal = Number(row.valor_total || 0);
  const costoTotal = Number(row.costo_total || 0);
  const gananciaTotal = Number(row.ganancia_total || 0);
  const costoEnvio = Number(row.costo_envio || 0);
  const pasajesEnvio = Number(row.pasajes_envio || 0);
  const pagoNorm = normalizarPagoOrden(valorTotal, row.monto_abono, row.estado_pago);

  return {
    id: Number(row.id),
    numero_orden: row.numero_orden || `ORD-${String(row.id).padStart(4, '0')}`,
    fecha: row.fecha || '',
    dia_iso: extraerDiaIso(row.fecha || ''),
    cliente: row.cliente || 'Cliente General',
    resumen_items: row.resumen_items || 'Pieza 3D',
    cantidad_total: Number(row.cantidad_total || 1),
    costo_total: costoTotal,
    ganancia_total: gananciaTotal,
    valor_total: valorTotal,
    estado_pago: pagoNorm.estado_pago,
    monto_abono: pagoNorm.monto_abono,
    saldo_pendiente: pagoNorm.saldo_pendiente,
    items: safeJsonParse(row.items_json, []),
    notas: row.notas || '',
    generado_por: row.generado_por || '',
    costo_envio: costoEnvio,
    pasajes_envio: pasajesEnvio,
  };
}

function summarizeOrders(orders) {
  let totalGenerado = 0;
  let saldoEmpresa = 0;
  let gananciaLimpia = 0;
  let cobrado = 0;
  let saldoPendiente = 0;
  let totalUnidades = 0;
  let pagadas = 0;
  let pendientes = 0;

  for (const o of orders) {
    totalGenerado += o.valor_total;
    saldoEmpresa += o.costo_total;
    gananciaLimpia += o.ganancia_total;
    cobrado += o.monto_abono;
    saldoPendiente += o.saldo_pendiente;
    totalUnidades += o.cantidad_total;
    if (o.estado_pago === 'Pagado') {
      pagadas += 1;
    } else {
      pendientes += 1;
    }
  }

  return {
    total_ordenes: orders.length,
    ordenes_pagadas: pagadas,
    ordenes_pendientes: pendientes,
    total_unidades: totalUnidades,
    total_generado: totalGenerado,
    saldo_empresa: saldoEmpresa,
    ganancia_limpia: gananciaLimpia,
    cobrado,
    saldo_pendiente: saldoPendiente,
  };
}

async function calcularSiguienteNumeroOrden() {
  const rows = await queryAll('SELECT id, numero_orden FROM ordenes');
  let maxNum = 0;
  const existentes = new Set();
  for (const r of rows) {
    const numStr = String(r.numero_orden || `ORD-${String(r.id).padStart(4, '0')}`).trim();
    const norm = normalizarNumeroOrden(numStr);
    if (norm) existentes.add(norm);
    const m = numStr.match(/ORD[-_\s]*(\d+)/i);
    if (m) {
      const n = Number(m[1]);
      if (n > maxNum) maxNum = n;
    }
  }
  let sig = maxNum + 1;
  while (existentes.has(`ORD-${sig}`)) {
    sig += 1;
  }
  return `ORD-${String(sig).padStart(4, '0')}`;
}

async function encontrarDuplicadoOrden(numeroOrden, excluirId = null) {
  const clave = normalizarNumeroOrden(numeroOrden);
  if (!clave) return null;
  const rows = excluirId
    ? await queryAll('SELECT id, numero_orden, cliente FROM ordenes WHERE id != $1', [excluirId])
    : await queryAll('SELECT id, numero_orden, cliente FROM ordenes');
  for (const r of rows) {
    if (normalizarNumeroOrden(r.numero_orden) === clave) {
      return r;
    }
  }
  return null;
}

/**
 * GET /api/orders/next-number
 */
router.get('/next-number', async (req, res, next) => {
  try {
    const numero_orden = await calcularSiguienteNumeroOrden();
    res.json({ ok: true, numero_orden });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/orders/days
 * Devuelve los días (YYYY-MM-DD) que tienen órdenes y su conteo, ordenados descendentemente.
 */
router.get('/days', async (req, res, next) => {
  try {
    const rows = await queryAll('SELECT fecha FROM ordenes');
    const conteo = new Map();
    for (const r of rows) {
      const dia = extraerDiaIso(r.fecha);
      if (dia) {
        conteo.set(dia, (conteo.get(dia) || 0) + 1);
      }
    }
    const days = [...conteo.entries()]
      .sort((a, b) => b[0].localeCompare(a[0]))
      .map(([dia, count]) => ({ dia, count }));
    res.json({ ok: true, days });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/orders/summary?day=YYYY-MM-DD
 * Resumen financiero (Saldo Empresa, Ganancia Limpia, Total, Cobrado, Pendiente).
 */
router.get('/summary', async (req, res, next) => {
  try {
    const day = String(req.query.day || '').trim();
    const rows = await queryAll('SELECT * FROM ordenes');
    let orders = rows.map(serializeOrder);
    if (day) {
      orders = orders.filter((o) => o.dia_iso === day);
    }
    res.json({
      ok: true,
      day: day || 'all',
      summary: summarizeOrders(orders),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/orders?q=...&status=Todos|Pendientes|Pagados&day=YYYY-MM-DD
 */
router.get('/', async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim().toLowerCase();
    const status = String(req.query.status || 'Todos').trim();
    const day = String(req.query.day || '').trim();

    const rows = await queryAll('SELECT * FROM ordenes');
    let orders = rows.map(serializeOrder);

    if (day) {
      orders = orders.filter((o) => o.dia_iso === day);
    }

    if (status === 'Pendientes') {
      orders = orders.filter((o) => o.estado_pago !== 'Pagado' && Math.round(o.saldo_pendiente) > 0);
    } else if (status === 'Pagados') {
      orders = orders.filter((o) => o.estado_pago === 'Pagado');
    }

    if (q) {
      orders = orders.filter(
        (o) =>
          o.numero_orden.toLowerCase().includes(q) ||
          o.cliente.toLowerCase().includes(q) ||
          o.resumen_items.toLowerCase().includes(q) ||
          o.generado_por.toLowerCase().includes(q) ||
          o.fecha.toLowerCase().includes(q)
      );
    }

    orders.sort((a, b) => {
      const ka = claveOrdenFechaIso(a.fecha);
      const kb = claveOrdenFechaIso(b.fecha);
      if (ka !== kb) return kb.localeCompare(ka);
      return b.id - a.id;
    });

    res.json({
      ok: true,
      total: orders.length,
      summary: summarizeOrders(orders),
      orders,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/orders/:id
 */
router.get('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de orden inválido.', 400);
    }
    const row = await queryOne('SELECT * FROM ordenes WHERE id = $1', [id]);
    if (!row) {
      throw new AppError('Orden no encontrada.', 404);
    }
    res.json({ ok: true, order: serializeOrder(row) });
  } catch (err) {
    next(err);
  }
});

/**
 * POST /api/orders
 * Crea una orden de pedido (desde cotización multi-referencia o como orden personalizada).
 */
router.post('/', async (req, res, next) => {
  try {
    const body = req.body || {};
    const cliente = String(body.cliente || '').trim();
    if (cliente.length < 2) {
      throw new AppError('Ingresa el nombre del cliente (mínimo 2 caracteres).', 400);
    }

    let numeroOrden = String(body.numero_orden || '').trim();
    if (numeroOrden) {
      const dup = await encontrarDuplicadoOrden(numeroOrden);
      if (dup) {
        throw new AppError(`El número de orden '${numeroOrden}' ya pertenece a otra orden.`, 409);
      }
    } else {
      numeroOrden = await calcularSiguienteNumeroOrden();
    }

    const items = Array.isArray(body.items) ? body.items : [];
    const costoEnvio = Math.max(0, toNum(body.costo_envio, 0));
    const pasajesEnvio = Math.max(0, Math.round(toNum(body.pasajes_envio, 0)));

    let cantidadTotal = Math.max(1, Math.round(toNum(body.cantidad_total, 1)));
    let subtotalProductos = Math.max(0, toNum(body.subtotal_productos, 0));
    let costoProduccion = Math.max(0, toNum(body.costo_produccion, 0));
    let resumenItems = String(body.resumen_items || '').trim();

    if (items.length > 0) {
      cantidadTotal = items.reduce((acc, it) => acc + Math.max(1, Math.round(toNum(it.cantidad_lote, 1))), 0);
      subtotalProductos = items.reduce((acc, it) => acc + Math.max(0, toNum(it.valor_total_exportar, 0)), 0);
      costoProduccion = items.reduce((acc, it) => acc + Math.max(0, toNum(it.costo_total_lote, 0)), 0);
      if (!resumenItems) {
        resumenItems = items
          .map((it) => {
            const ref = String(it.referencia || '').trim();
            const prod = String(it.producto || 'Pieza 3D').trim();
            const cant = Math.max(1, Math.round(toNum(it.cantidad_lote, 1)));
            return ref && ref.toUpperCase() !== 'SIN-REF'
              ? `[${ref}] ${prod} (x${cant})`
              : `${prod} (x${cant})`;
          })
          .join(' | ');
      }
    } else {
      // Orden personalizada directa
      const valorInput = Math.max(0, toNum(body.valor_total, 0));
      subtotalProductos = Math.max(0, valorInput - costoEnvio);
      costoProduccion = Math.max(0, toNum(body.costo_total, 0) - costoEnvio);
      if (!resumenItems) {
        throw new AppError('Describe el producto o agrega artículos a la orden.', 400);
      }
    }

    const valorTotal = subtotalProductos + costoEnvio;
    if (valorTotal <= 0) {
      throw new AppError('El valor total de la orden debe ser mayor a $0 COP.', 400);
    }

    // Invariante contable Distrito 3D:
    // Saldo Empresa = Costo Producción + Envío; Ganancia Limpia = Subtotal Productos - Costo Producción
    const costoTotal = costoProduccion + costoEnvio;
    const gananciaTotal = subtotalProductos - costoProduccion;

    const pago = normalizarPagoOrden(valorTotal, body.monto_abono, body.estado_pago);
    const fecha = body.fecha ? fmtFecha12h(body.fecha) : fmtFechaAhora12h();
    const notas = String(body.notas || '').trim();
    const generadoPor = String(body.generado_por || req.user?.nombre || '').trim();

    const datosOrdenPc = {
      numero_orden: numeroOrden,
      fecha,
      cliente,
      resumen_items: resumenItems,
      cantidad_total: cantidadTotal,
      costo_total: costoTotal,
      ganancia_total: gananciaTotal,
      valor_total: valorTotal,
      estado_pago: pago.estado_pago,
      monto_abono: pago.monto_abono,
      saldo_pendiente: pago.saldo_pendiente,
      items,
      notas,
      generado_por: generadoPor,
      costo_envio: costoEnvio,
      pasajes_envio: pasajesEnvio,
    };

    let inserted = null;
    const pcRpc = await callPcRpc('guardar_orden', [datosOrdenPc], { reordenar_por_fecha: true });
    if (pcRpc.handled && pcRpc.result) {
      inserted = await queryOne('SELECT * FROM ordenes WHERE id = $1', [Number(pcRpc.result)]);
    }

    if (!inserted) {
      inserted = await queryOne(
        `INSERT INTO ordenes (
          numero_orden, fecha, cliente, resumen_items, cantidad_total,
          costo_total, ganancia_total, valor_total, estado_pago,
          monto_abono, saldo_pendiente, items_json, notas, generado_por,
          costo_envio, pasajes_envio
        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
        RETURNING *`,
        [
          numeroOrden,
          fecha,
          cliente,
          resumenItems,
          cantidadTotal,
          costoTotal,
          gananciaTotal,
          valorTotal,
          pago.estado_pago,
          pago.monto_abono,
          pago.saldo_pendiente,
          JSON.stringify(items),
          notas,
          generadoPor,
          costoEnvio,
          pasajesEnvio,
        ]
      );
    }

    res.status(201).json({
      ok: true,
      message: `Orden ${numeroOrden} registrada correctamente.`,
      order: serializeOrder(inserted),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * PUT /api/orders/:id
 * Actualiza cliente, fecha, notas, responsable y envío (recalculando saldo y estado de pago).
 */
router.put('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de orden inválido.', 400);
    }
    const prev = await queryOne('SELECT * FROM ordenes WHERE id = $1', [id]);
    if (!prev) {
      throw new AppError('Orden no encontrada.', 404);
    }

    const body = req.body || {};
    const numeroOrden = String(body.numero_orden ?? prev.numero_orden).trim();
    const fecha = body.fecha ? fmtFecha12h(body.fecha) : prev.fecha;
    const cliente = String(body.cliente ?? prev.cliente).trim();
    const notas = String(body.notas ?? prev.notas ?? '').trim();
    const generadoPor = String(body.generado_por ?? prev.generado_por ?? '').trim();

    if (!numeroOrden) throw new AppError('El número de orden es obligatorio.', 400);
    if (cliente.length < 2) throw new AppError('El nombre del cliente debe tener al menos 2 caracteres.', 400);

    const dup = await encontrarDuplicadoOrden(numeroOrden, id);
    if (dup) {
      throw new AppError(`El número de orden '${numeroOrden}' ya pertenece a otra orden.`, 409);
    }

    const envioPrev = toNum(prev.costo_envio, 0);
    const nuevoEnvio = body.costo_envio !== undefined ? Math.max(0, toNum(body.costo_envio, 0)) : envioPrev;
    const nuevosPasajes =
      body.pasajes_envio !== undefined ? Math.max(0, Math.round(toNum(body.pasajes_envio, 0))) : Number(prev.pasajes_envio || 0);

    const deltaEnvio = nuevoEnvio - envioPrev;
    const valorNuevo = Math.max(0, toNum(prev.valor_total, 0) + deltaEnvio);
    const costoNuevo = Math.max(0, toNum(prev.costo_total, 0) + deltaEnvio);

    const pago = normalizarPagoOrden(valorNuevo, prev.monto_abono, prev.estado_pago === 'Pagado' && deltaEnvio <= 0 ? 'Pagado' : undefined);

    let updated = null;
    const pcRpcUpd = await callPcRpc('actualizar_orden_datos', [id, numeroOrden, fecha], {
      cliente,
      notas,
      generado_por: generadoPor,
      costo_envio: nuevoEnvio,
      pasajes_envio: nuevosPasajes,
    });
    if (pcRpcUpd.handled) {
      updated = await queryOne('SELECT * FROM ordenes WHERE id = $1', [id]);
    }

    if (!updated) {
      updated = await queryOne(
        `UPDATE ordenes SET
          numero_orden = $1,
          fecha = $2,
          cliente = $3,
          notas = $4,
          generado_por = $5,
          costo_envio = $6,
          pasajes_envio = $7,
          valor_total = $8,
          costo_total = $9,
          monto_abono = $10,
          saldo_pendiente = $11,
          estado_pago = $12
         WHERE id = $13
         RETURNING *`,
        [
          numeroOrden,
          fecha,
          cliente,
          notas,
          generadoPor,
          nuevoEnvio,
          nuevosPasajes,
          valorNuevo,
          costoNuevo,
          pago.monto_abono,
          pago.saldo_pendiente,
          pago.estado_pago,
          id,
        ]
      );
    }

    res.json({
      ok: true,
      message: `Orden ${numeroOrden} actualizada.`,
      order: serializeOrder(updated),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * PATCH /api/orders/:id/payment
 * Registra un abono adicional, fija un nuevo monto abonado o marca la orden como Pagada al 100%.
 */
router.patch('/:id/payment', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de orden inválido.', 400);
    }
    const prev = await queryOne('SELECT * FROM ordenes WHERE id = $1', [id]);
    if (!prev) {
      throw new AppError('Orden no encontrada.', 404);
    }

    const body = req.body || {};
    const valorTotal = toNum(prev.valor_total, 0);
    const abonoActual = toNum(prev.monto_abono, 0);

    let nuevoAbono = abonoActual;
    let estadoSolicitado = body.estado_pago;

    if (body.marcar_pagado === true || estadoSolicitado === 'Pagado') {
      nuevoAbono = valorTotal;
      estadoSolicitado = 'Pagado';
    } else if (body.abono_adicional !== undefined) {
      const suma = toNum(body.abono_adicional, -1);
      if (suma <= 0) {
        throw new AppError('El monto del abono adicional debe ser mayor a $0 COP.', 400);
      }
      nuevoAbono = abonoActual + suma;
    } else if (body.monto_abono !== undefined) {
      const fijo = toNum(body.monto_abono, -1);
      if (fijo < 0) {
        throw new AppError('El monto abonado no puede ser negativo.', 400);
      }
      nuevoAbono = fijo;
    } else {
      throw new AppError('Envía abono_adicional, monto_abono o marcar_pagado: true.', 400);
    }

    const pago = normalizarPagoOrden(valorTotal, nuevoAbono, estadoSolicitado);

    let updated = null;
    const pcRpcPay = await callPcRpc('actualizar_orden_pago', [
      id,
      pago.estado_pago,
      pago.monto_abono,
      pago.saldo_pendiente,
    ]);
    if (pcRpcPay.handled) {
      updated = await queryOne('SELECT * FROM ordenes WHERE id = $1', [id]);
    }

    if (!updated) {
      updated = await queryOne(
        `UPDATE ordenes SET
          estado_pago = $1,
          monto_abono = $2,
          saldo_pendiente = $3
         WHERE id = $4
         RETURNING *`,
        [pago.estado_pago, pago.monto_abono, pago.saldo_pendiente, id]
      );
    }

    res.json({
      ok: true,
      message:
        pago.estado_pago === 'Pagado'
          ? 'Pago completado al 100%.'
          : 'Abono registrado correctamente.',
      order: serializeOrder(updated),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * DELETE /api/orders/:id
 */
router.delete('/:id', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      throw new AppError('ID de orden inválido.', 400);
    }
    const existing = await queryOne('SELECT id, numero_orden FROM ordenes WHERE id = $1', [id]);
    if (!existing) {
      throw new AppError('Orden no encontrada.', 404);
    }
    const pcRpcDel = await callPcRpc('eliminar_orden', [id]);
    if (!pcRpcDel.handled) {
      await execute('DELETE FROM ordenes WHERE id = $1', [id]);
    }
    res.json({
      ok: true,
      message: `Orden ${existing.numero_orden} eliminada.`,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
