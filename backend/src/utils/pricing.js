/**
 * Motor de cálculos financieros y reglas de negocio de Distrito 3D.
 * Replica con exactitud al peso (COP) las fórmulas de la aplicación de PC.
 */

const DEFAULT_CONFIG = {
  costos_base: {
    costo_por_gramo_pla: 55.0,
    costo_por_hora_luz: 500.0,
    costo_cadena: 200.0,
    costo_bolsa: 300.0,
    costo_pintura: 2087.0,
    costo_barniz: 3750.0,
    costo_pasaje_bogota: 3550.0,
  },
  escalas_mayoreo: [
    { cantidad: 12, descuento_pct: 5.0 },
    { cantidad: 24, descuento_pct: 9.0 },
    { cantidad: 45, descuento_pct: 12.0 },
    { cantidad: 90, descuento_pct: 15.0 },
  ],
  generadores_orden: ['Sebastian Ballesteros', 'Nicolas Cala'],
};

function toNum(val, fallback = 0) {
  if (val === null || val === undefined || val === '') return fallback;
  const n = Number(val);
  return Number.isFinite(n) ? n : fallback;
}

function safeJsonParse(raw, fallback) {
  if (raw === null || raw === undefined) return fallback;
  if (typeof raw === 'object') return raw;
  try {
    return JSON.parse(raw);
  } catch {
    return fallback;
  }
}

function extraerNumRefEstandar(referencia) {
  const limpio = String(referencia || '').trim().toUpperCase();
  if (!limpio) return null;
  const m = limpio.match(/^REF[-_\s]*0*(\d+)$/);
  return m ? Number(m[1]) : null;
}

function formatearReferenciaEstandar(referencia) {
  const limpio = String(referencia || '').trim();
  if (!limpio) return '';
  const m = limpio.match(/^REF[-_\s]*0*(\d+)$/i);
  if (m) return `REF-${String(Number(m[1])).padStart(3, '0')}`;
  return limpio;
}

function normalizarReferencia(referencia) {
  const limpio = String(referencia || '').trim().toUpperCase();
  if (!limpio) return '';
  const m = limpio.match(/^REF[-_\s]*0*(\d+)$/);
  return m ? `REF-${Number(m[1])}` : limpio;
}

function extraerNumOrdenEstandar(numeroOrden) {
  const limpio = String(numeroOrden || '').trim().toUpperCase();
  if (!limpio) return null;
  const m = limpio.match(/^ORD[-_\s]*0*(\d+)$/);
  return m ? Number(m[1]) : null;
}

function normalizarNumeroOrden(numeroOrden) {
  const limpio = String(numeroOrden || '').trim().toUpperCase();
  if (!limpio) return '';
  const m = limpio.match(/^ORD[-_\s]*0*(\d+)$/);
  return m ? `ORD-${Number(m[1])}` : limpio;
}

function obtenerDescuentoParaCantidad(cantidad, escalas) {
  const ordenadas = [...(escalas || DEFAULT_CONFIG.escalas_mayoreo)]
    .map((e) => ({
      cantidad: Math.max(1, Math.round(toNum(e.cantidad ?? e.cantidad_min, 1))),
      descuento_pct: Math.max(0, Math.min(95, toNum(e.descuento_pct, 0))),
    }))
    .sort((a, b) => a.cantidad - b.cantidad);

  let desc = 0;
  for (const esc of ordenadas) {
    if (cantidad >= esc.cantidad) {
      desc = esc.descuento_pct;
    }
  }
  return desc;
}

function formatearTiempo(horasTotales) {
  const segTotales = Math.max(0, Math.round(toNum(horasTotales, 0) * 3600));
  const h = Math.floor(segTotales / 3600);
  const m = Math.floor((segTotales % 3600) / 60);
  const s = segTotales % 60;
  return `${h}h ${m}m ${s}s`;
}

/**
 * Calcula los costos, precio unitario, escalas de mayoreo y totales de una pieza 3D.
 */
function calcularPieza(payload, configData = DEFAULT_CONFIG) {
  const cb = { ...DEFAULT_CONFIG.costos_base, ...(configData?.costos_base || {}) };
  const escalasCfg =
    Array.isArray(configData?.escalas_mayoreo) && configData.escalas_mayoreo.length > 0
      ? configData.escalas_mayoreo
      : DEFAULT_CONFIG.escalas_mayoreo;

  const gramos = Math.max(0, toNum(payload.gramos, 0));
  let horasTotales;
  if (payload.horas_totales !== undefined && payload.horas_totales !== null && payload.horas === undefined) {
    horasTotales = Math.max(0, toNum(payload.horas_totales, 0));
  } else {
    const h = Math.max(0, toNum(payload.horas, 0));
    const m = Math.max(0, toNum(payload.minutos, 0));
    const s = Math.max(0, toNum(payload.segundos, 0));
    horasTotales = h + m / 60 + s / 3600;
  }

  const adInput = payload.adicionales || {};
  const usaCadena = Boolean(adInput.usa_cadena ?? payload.usa_cadena);
  const usaBolsa = Boolean(adInput.usa_bolsa ?? payload.usa_bolsa);
  const llevaPintura = Boolean(adInput.lleva_pintura ?? payload.lleva_pintura);
  const llevaBarniz = Boolean(adInput.lleva_barniz ?? payload.lleva_barniz);
  const costoOtros = Math.max(0, toNum(adInput.costo_otros_materiales ?? payload.costo_otros_materiales, 0));

  const detalleAdicionales = {};
  let costoAdicionales = costoOtros;
  if (usaCadena) {
    costoAdicionales += cb.costo_cadena;
    detalleAdicionales['Cadena de llavero'] = cb.costo_cadena;
  }
  if (usaBolsa) {
    costoAdicionales += cb.costo_bolsa;
    detalleAdicionales['Bolsa de empaque'] = cb.costo_bolsa;
  }
  if (llevaPintura) {
    costoAdicionales += cb.costo_pintura;
    detalleAdicionales['Material de pintura'] = cb.costo_pintura;
  }
  if (llevaBarniz) {
    costoAdicionales += cb.costo_barniz;
    detalleAdicionales['Material de barniz'] = cb.costo_barniz;
  }
  if (costoOtros > 0) {
    detalleAdicionales['Otros (Switches/imanes)'] = costoOtros;
  }

  const costoMaterial = gramos * cb.costo_por_gramo_pla;
  const costoTiempo = horasTotales * cb.costo_por_hora_luz;
  const costoProduccionUnit = costoMaterial + costoTiempo + costoAdicionales;

  const margenPct = Math.max(0, toNum(payload.margen_pct, 100));
  const montoExtra = Math.max(0, toNum(payload.monto_extra, 0));

  const precioVentaUnit = costoProduccionUnit * (1 + margenPct / 100) + montoExtra;
  const gananciaUnitNormal = precioVentaUnit - costoProduccionUnit;

  const modoVenta = payload.modo_venta === 'Mayoreo' ? 'Mayoreo' : 'Unidades';
  const cantidadLote = Math.max(1, Math.round(toNum(payload.cantidad_lote, 1)));

  let descuentoMayoreoPct = 0;
  if (modoVenta === 'Mayoreo') {
    descuentoMayoreoPct =
      payload.descuento_mayoreo_pct !== undefined && payload.descuento_mayoreo_pct !== null
        ? Math.max(0, Math.min(95, toNum(payload.descuento_mayoreo_pct, 0)))
        : obtenerDescuentoParaCantidad(cantidadLote, escalasCfg);
  }

  const ahorroUnitMayoreo = precioVentaUnit * (descuentoMayoreoPct / 100);
  const precioUnitMayoreo = precioVentaUnit - ahorroUnitMayoreo;
  const gananciaUnitMayoreo = precioUnitMayoreo - costoProduccionUnit;

  const costoTotalLote = costoProduccionUnit * cantidadLote;
  const valorTotalExportar = precioUnitMayoreo * cantidadLote;
  const gananciaTotalLote = valorTotalExportar - costoTotalLote;

  const escalasCalculadas = [...escalasCfg]
    .map((e) => ({
      cantidad: Math.max(1, Math.round(toNum(e.cantidad ?? e.cantidad_min, 1))),
      descuento_pct: Math.max(0, Math.min(95, toNum(e.descuento_pct, 0))),
    }))
    .sort((a, b) => a.cantidad - b.cantidad)
    .map((esc) => {
      const ahorroU = precioVentaUnit * (esc.descuento_pct / 100);
      const precioDesc = precioVentaUnit - ahorroU;
      const ganDesc = precioDesc - costoProduccionUnit;
      return {
        cantidad_min: esc.cantidad,
        descuento_pct: esc.descuento_pct,
        precio_unit_desc: precioDesc,
        ahorro_unit: ahorroU,
        ganancia_unit: ganDesc,
        total_lote_min: precioDesc * esc.cantidad,
        ganancia_lote_min: ganDesc * esc.cantidad,
      };
    });

  return {
    gramos,
    horas_totales: horasTotales,
    tiempo_formateado: payload.tiempo_formateado || formatearTiempo(horasTotales),
    adicionales: {
      usa_cadena: usaCadena,
      usa_bolsa: usaBolsa,
      lleva_pintura: llevaPintura,
      lleva_barniz: llevaBarniz,
      costo_otros_materiales: costoOtros,
      detalle: detalleAdicionales,
    },
    costo_material: costoMaterial,
    costo_tiempo: costoTiempo,
    costo_adicionales: costoAdicionales,
    costo_produccion_unit: costoProduccionUnit,
    margen_pct: margenPct,
    monto_extra: montoExtra,
    precio_venta_unit: precioVentaUnit,
    ganancia_unit_normal: gananciaUnitNormal,
    modo_venta: modoVenta,
    cantidad_lote: cantidadLote,
    descuento_mayoreo_pct: descuentoMayoreoPct,
    ahorro_unit_mayoreo: ahorroUnitMayoreo,
    precio_unit_mayoreo: precioUnitMayoreo,
    ganancia_unit_mayoreo: gananciaUnitMayoreo,
    costo_total_lote: costoTotalLote,
    ganancia_total_lote: gananciaTotalLote,
    valor_total_exportar: valorTotalExportar,
    escalas: escalasCalculadas,
  };
}

/**
 * Normaliza el estado de pago aplicando la regla del 100% de Distrito 3D.
 */
function normalizarPagoOrden(valorTotal, montoAbono, estadoSolicitado) {
  const total = Math.max(0, toNum(valorTotal, 0));
  let abono = Math.max(0, toNum(montoAbono, 0));
  let estado = estadoSolicitado || 'Pendiente';

  if (estado === 'Pagado') {
    return {
      estado_pago: 'Pagado',
      monto_abono: Math.max(abono, total),
      saldo_pendiente: 0,
    };
  }

  let saldo = Math.max(0, total - abono);
  if (total > 0 && (Math.round(saldo) <= 0 || Math.round(abono) >= Math.round(total) || total - abono < 1.0)) {
    return {
      estado_pago: 'Pagado',
      monto_abono: Math.max(abono, total),
      saldo_pendiente: 0,
    };
  }

  if (abono > 0 && Math.round(saldo) > 0) {
    return {
      estado_pago: 'Abono Parcial',
      monto_abono: abono,
      saldo_pendiente: saldo,
    };
  }

  return {
    estado_pago: 'Pendiente',
    monto_abono: 0,
    saldo_pendiente: total,
  };
}

module.exports = {
  DEFAULT_CONFIG,
  toNum,
  safeJsonParse,
  extraerNumRefEstandar,
  formatearReferenciaEstandar,
  normalizarReferencia,
  extraerNumOrdenEstandar,
  normalizarNumeroOrden,
  obtenerDescuentoParaCantidad,
  formatearTiempo,
  calcularPieza,
  normalizarPagoOrden,
};
