// Configuración principal de Express: seguridad (Helmet), CORS, lectura de JSON y registro de rutas REST.
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const env = require('./config/env');

const healthRoutes = require('./routes/health.routes');
const authRoutes = require('./routes/auth.routes');
const configRoutes = require('./routes/config.routes');
const productsRoutes = require('./routes/products.routes');
const quotesRoutes = require('./routes/quotes.routes');
const ordersRoutes = require('./routes/orders.routes');
const { notFoundHandler, errorHandler } = require('./middleware/errorHandler');

function createApp() {
  const app = express();

  app.use(helmet({ crossOriginResourcePolicy: false }));
  app.use(
    cors({
      origin: env.corsOrigin === '*' ? true : env.corsOrigin.split(',').map((s) => s.trim()),
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization'],
    })
  );
  app.use(express.json({ limit: '2mb' }));

  app.get('/', (_req, res) => {
    res.json({
      ok: true,
      app: 'Distrito 3D Móvil API REST',
      docs: '/api/health',
    });
  });

  app.use('/api/health', healthRoutes);
  app.use('/api/auth', authRoutes);
  app.use('/api/config', configRoutes);
  app.use('/api/products', productsRoutes);
  app.use('/api/quotes', quotesRoutes);
  app.use('/api/orders', ordersRoutes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

module.exports = createApp;
