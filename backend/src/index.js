// Punto de arranque del servidor HTTP REST en Node.js.
// Inicializa la base de datos, asegura los usuarios de prueba y publica las IPs locales para conectar celulares.
const os = require('os');
const env = require('./config/env');
const createApp = require('./app');
const { initDatabase, getEngineInfo, closeDatabase } = require('./db');
const { ensureSeedData } = require('./db/seed');
const { CloudflareTunnelService, setActiveTunnel } = require('./services/tunnelManager');

function getLanIps() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal) {
        ips.push(net.address);
      }
    }
  }
  return ips;
}

async function start() {
  await initDatabase();
  await ensureSeedData({ silent: false });

  const app = createApp();
  let tunnelRef = null;
  const server = app.listen(env.port, env.host, () => {
    const info = getEngineInfo();
    const ips = getLanIps();
    console.log('====================================================');
    console.log('  DISTRITO 3D MÓVIL — API REST ACTIVA');
    console.log('====================================================');
    console.log(`  Motor BD:      ${info.databaseLabel}`);
    console.log(`  URL Local:     http://localhost:${env.port}`);
    console.log(`  Emulador AVD:  http://10.0.2.2:${env.port}`);
    for (const ip of ips) {
      console.log(`  Red Wi-Fi LAN: http://${ip}:${env.port}`);
    }
    console.log(`  Health check:  http://localhost:${env.port}/api/health`);
    console.log('====================================================');

    if (env.remoteTunnelEnabled) {
      tunnelRef = new CloudflareTunnelService({
        port: env.port,
        binPath: env.cloudflaredPath,
        tunnelToken: env.cloudflareTunnelToken,
        fixedPublicUrl: env.cloudflarePublicUrl,
        remoteKey: env.remoteDiscoveryKey,
      });
      setActiveTunnel(tunnelRef);
      tunnelRef.start();
    }
  });

  server.on('error', (err) => {
    if (err.code === 'EADDRINUSE') {
      console.log(`[INFO] El puerto ${env.port} ya está en uso (otra instancia de Distrito 3D Móvil ya está activa).`);
      process.exit(0);
    }
    throw err;
  });

  const shutdown = async () => {
    console.log('\nDeteniendo servidor Distrito 3D Móvil...');
    if (tunnelRef) tunnelRef.stop();
    server.close(async () => {
      await closeDatabase();
      process.exit(0);
    });
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

start().catch((err) => {
  console.error('Error al iniciar Distrito 3D Móvil API:', err);
  process.exit(1);
});
