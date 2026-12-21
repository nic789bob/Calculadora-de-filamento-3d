// Rutas de autenticación (/api/auth): registro, inicio de sesión con bcrypt + JWT y consulta de perfil.
const express = require('express');
const bcrypt = require('bcryptjs');
const { queryOne } = require('../db');
const { signAccessToken, authRequired } = require('../middleware/auth');
const { AppError } = require('../middleware/errorHandler');

const router = express.Router();

const IDENTIFIER_REGEX = /^[^\s]{3,160}$/;
const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function sanitizeUser(row) {
  return {
    id: Number(row.id),
    nombre: row.nombre,
    email: row.email,
    rol: row.rol,
    creado_en: row.creado_en,
  };
}

/**
 * POST /api/auth/register
 * Registra un nuevo usuario validando datos y almacenando hash bcrypt seguro.
 */
router.post('/register', async (req, res, next) => {
  try {
    const nombre = String(req.body?.nombre || '').trim();
    const email = String(req.body?.email || req.body?.usuario || '').trim().toLowerCase();
    const password = String(req.body?.password || '');

    if (nombre.length < 3 || nombre.length > 100) {
      throw new AppError('El nombre completo debe tener entre 3 y 100 caracteres.', 400);
    }
    if (!EMAIL_REGEX.test(email)) {
      throw new AppError('Ingresa un correo electrónico válido.', 400);
    }
    if (password.length < 4) {
      throw new AppError('La contraseña debe tener al menos 4 caracteres.', 400);
    }

    const existente = await queryOne('SELECT id FROM usuarios WHERE LOWER(email) = $1', [email]);
    if (existente) {
      throw new AppError('Ya existe una cuenta registrada con ese correo o usuario.', 409);
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const created = await queryOne(
      `INSERT INTO usuarios (nombre, email, password_hash, rol)
       VALUES ($1, $2, $3, $4)
       RETURNING id, nombre, email, rol, creado_en`,
      [nombre, email, passwordHash, 'operador']
    );

    const user = sanitizeUser(created);
    const token = signAccessToken(user);

    res.status(201).json({
      ok: true,
      message: 'Cuenta creada correctamente.',
      token,
      user,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * POST /api/auth/login
 * Autentica un usuario por correo o nombre de usuario verificando su hash bcrypt.
 */
router.post('/login', async (req, res, next) => {
  try {
    const identifier = String(req.body?.email || req.body?.usuario || '').trim().toLowerCase();
    const password = String(req.body?.password || '');

    if (!IDENTIFIER_REGEX.test(identifier)) {
      throw new AppError('Ingresa tu correo electrónico o usuario (mínimo 3 caracteres).', 400);
    }
    if (password.length < 4) {
      throw new AppError('Ingresa tu contraseña (mínimo 4 caracteres).', 400);
    }

    const row = await queryOne(
      'SELECT id, nombre, email, password_hash, rol, activo, creado_en FROM usuarios WHERE LOWER(email) = $1',
      [identifier]
    );

    if (!row || !row.activo) {
      throw new AppError('Credenciales inválidas. Verifica tu usuario/correo y contraseña.', 401);
    }

    const validPassword = await bcrypt.compare(password, row.password_hash);
    if (!validPassword) {
      throw new AppError('Credenciales inválidas. Verifica tu usuario/correo y contraseña.', 401);
    }

    const user = sanitizeUser(row);
    const token = signAccessToken(user);

    res.json({
      ok: true,
      token,
      user,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * GET /api/auth/me
 * Devuelve el perfil del usuario autenticado por JWT.
 */
router.get('/me', authRequired, async (req, res, next) => {
  try {
    const row = await queryOne(
      'SELECT id, nombre, email, rol, activo, creado_en FROM usuarios WHERE id = $1',
      [req.user.id]
    );
    if (!row || !row.activo) {
      throw new AppError('Usuario no encontrado o inactivo.', 401);
    }
    res.json({
      ok: true,
      user: sanitizeUser(row),
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
