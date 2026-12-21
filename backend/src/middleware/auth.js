// Middleware de seguridad JWT: firma tokens al iniciar sesión y protege las rutas privadas validando "Bearer <token>".
const jwt = require('jsonwebtoken');
const env = require('../config/env');

function signAccessToken(user) {
  return jwt.sign(
    {
      sub: user.id,
      email: user.email,
      nombre: user.nombre,
      rol: user.rol,
    },
    env.jwtSecret,
    { expiresIn: env.jwtExpiresIn }
  );
}

function authRequired(req, res, next) {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');

  if (scheme !== 'Bearer' || !token) {
    return res.status(401).json({
      ok: false,
      error: 'Autenticación requerida. Inicia sesión para continuar.',
    });
  }

  try {
    const payload = jwt.verify(token, env.jwtSecret);
    req.user = {
      id: Number(payload.sub),
      email: payload.email,
      nombre: payload.nombre,
      rol: payload.rol || 'operador',
    };
    return next();
  } catch (err) {
    return res.status(401).json({
      ok: false,
      error: 'Tu sesión expiró o el token es inválido. Vuelve a iniciar sesión.',
    });
  }
}

module.exports = {
  signAccessToken,
  authRequired,
};
