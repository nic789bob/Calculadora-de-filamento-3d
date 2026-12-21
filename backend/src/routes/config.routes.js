// Rutas de costos base compartidos (/api/config): leer, actualizar con validación y restaurar valores de fábrica.
const express = require('express');
const { readSharedConfig, writeSharedConfig } = require('../db');
const { authRequired } = require('../middleware/auth');
const { AppError } = require('../middleware/errorHandler');
const { DEFAULT_CONFIG } = require('../utils/pricing');

const router = express.Router();

router.use(authRequired);

/**
 * GET /api/config
 * Obtiene costos base (PLA, luz, insumos, pasaje Bogotá), escalas de mayoreo y responsables.
 */
router.get('/', async (req, res, next) => {
  try {
    const config = await readSharedConfig();
    res.json({ ok: true, config });
  } catch (err) {
    next(err);
  }
});

/**
 * PUT /api/config
 * Actualiza los costos base compartidos, escalas y lista de responsables con validación.
 */
router.put('/', async (req, res, next) => {
  try {
    const body = req.body || {};
    const current = await readSharedConfig();

    const cb = { ...current.costos_base, ...(body.costos_base || {}) };
    const camposNumericos = [
      'costo_por_gramo_pla',
      'costo_por_hora_luz',
      'costo_cadena',
      'costo_bolsa',
      'costo_pintura',
      'costo_barniz',
      'costo_pasaje_bogota',
    ];

    for (const key of camposNumericos) {
      const val = Number(cb[key]);
      if (!Number.isFinite(val) || val < 0) {
        throw new AppError(`El valor de '${key}' debe ser un número mayor o igual a 0.`, 400);
      }
      cb[key] = val;
    }

    let escalas = current.escalas_mayoreo;
    if (Array.isArray(body.escalas_mayoreo)) {
      if (body.escalas_mayoreo.length === 0) {
        throw new AppError('Debe existir al menos una escala de mayoreo.', 400);
      }
      escalas = body.escalas_mayoreo.map((e, idx) => {
        const cantidad = Math.round(Number(e.cantidad));
        const descuento_pct = Number(e.descuento_pct);
        if (!Number.isFinite(cantidad) || cantidad < 1) {
          throw new AppError(`La cantidad de la escala #${idx + 1} debe ser mayor o igual a 1.`, 400);
        }
        if (!Number.isFinite(descuento_pct) || descuento_pct < 0 || descuento_pct > 95) {
          throw new AppError(`El descuento de la escala #${idx + 1} debe estar entre 0% y 95%.`, 400);
        }
        return { cantidad, descuento_pct };
      });
      escalas.sort((a, b) => a.cantidad - b.cantidad);
    }

    let generadores = current.generadores_orden;
    if (Array.isArray(body.generadores_orden)) {
      const limpios = body.generadores_orden.map((g) => String(g).trim()).filter(Boolean);
      if (limpios.length > 0) {
        generadores = [...new Set(limpios)];
      }
    }

    const updated = await writeSharedConfig({
      costos_base: cb,
      escalas_mayoreo: escalas,
      generadores_orden: generadores,
    });

    res.json({
      ok: true,
      message: 'Costos base actualizados correctamente.',
      config: updated,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * POST /api/config/reset
 * Restaura los valores oficiales por defecto de Distrito 3D.
 */
router.post('/reset', async (req, res, next) => {
  try {
    const restored = await writeSharedConfig(structuredClone(DEFAULT_CONFIG));
    res.json({
      ok: true,
      message: 'Costos base restaurados a los valores originales.',
      config: restored,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
