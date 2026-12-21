// Ruta pública GET /api/health: informa estado del servidor, motor de BD, sincronización con PC, túnel remoto y conteos.
const express = require('express');
const { queryOne, getEngineInfo } = require('../db');
const { isPcSyncOnline } = require('../services/pcSyncBridge');
const { getActiveTunnelInfo } = require('../services/tunnelManager');

const router = express.Router();

router.get('/', async (req, res, next) => {
  try {
    const [prodRow, ordRow, cotRow, usrRow, pcLive] = await Promise.all([
      queryOne('SELECT COUNT(*) AS total FROM consultas'),
      queryOne('SELECT COUNT(*) AS total FROM ordenes'),
      queryOne('SELECT COUNT(*) AS total FROM cotizaciones'),
      queryOne('SELECT COUNT(*) AS total FROM usuarios'),
      isPcSyncOnline(),
    ]);

    const engineInfo = getEngineInfo();
    res.json({
      ok: true,
      app: 'Distrito 3D Móvil API',
      version: '1.0.0',
      timestamp: new Date().toISOString(),
      database: {
        ...engineInfo,
        pcSyncLive: pcLive,
        databaseLabel: pcLive
          ? 'Sincronizado en vivo con Distrito 3D PC'
          : engineInfo.databaseLabel,
      },
      remote: getActiveTunnelInfo(),
      counts: {
        productos: Number(prodRow?.total || 0),
        ordenes: Number(ordRow?.total || 0),
        cotizaciones: Number(cotRow?.total || 0),
        usuarios: Number(usrRow?.total || 0),
      },
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
