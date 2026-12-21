// Manejo centralizado de errores HTTP para responder siempre en JSON limpio (400, 401, 404, 409, 500).
class AppError extends Error {
  constructor(message, statusCode = 400, details = null) {
    super(message);
    this.statusCode = statusCode;
    this.details = details;
  }
}

function notFoundHandler(req, res) {
  res.status(404).json({
    ok: false,
    error: `Ruta no encontrada: ${req.method} ${req.originalUrl}`,
  });
}

function errorHandler(err, req, res, _next) {
  const status = err.statusCode || 500;
  const payload = {
    ok: false,
    error: err.message || 'Error interno del servidor.',
  };
  if (err.details) {
    payload.details = err.details;
  }
  if (status >= 500 && process.env.NODE_ENV !== 'test') {
    console.error('[API ERROR]', err);
  }
  res.status(status).json(payload);
}

module.exports = {
  AppError,
  notFoundHandler,
  errorHandler,
};
