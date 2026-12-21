// Reglas de validación en cliente para los formularios de Flutter (Login, Registro, Productos y Órdenes).
import 'formatters.dart';

/// Conjunto de validadores reutilizables para TextFormField.
class AppValidators {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String? requiredText(String? value, {String label = 'Este campo', int minLength = 1}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label es obligatorio.';
    if (text.length < minLength) {
      return '$label debe tener al menos $minLength caracteres.';
    }
    return null;
  }

  /// Permite iniciar sesión con correo electrónico o nombre de usuario (ej. "operador").
  static String? loginIdentifier(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Ingresa tu usuario o correo electrónico.';
    if (text.contains(' ') || text.length < 3) {
      return 'Ingresa un usuario o correo válido (mínimo 3 caracteres).';
    }
    return null;
  }

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Ingresa tu correo electrónico.';
    if (!_emailRegex.hasMatch(text)) return 'Ingresa un correo electrónico válido.';
    return null;
  }

  static String? password(String? value, {int minLength = 4}) {
    final text = value ?? '';
    if (text.isEmpty) return 'Ingresa tu contraseña.';
    if (text.length < minLength) {
      return 'La contraseña debe tener al menos $minLength caracteres.';
    }
    return null;
  }

  static String? nonNegativeNumber(String? value, {String label = 'Valor'}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label es obligatorio.';
    final clean = text.replaceAll(',', '.');
    final parsed = double.tryParse(clean);
    if (parsed == null) return 'Ingresa un número válido.';
    if (parsed < 0) return '$label no puede ser negativo.';
    return null;
  }

  static String? positiveNumber(String? value, {String label = 'Valor'}) {
    final err = nonNegativeNumber(value, label: label);
    if (err != null) return err;
    final parsed = parseDoubleSafe(value, 0);
    if (parsed <= 0) return '$label debe ser mayor a 0.';
    return null;
  }

  static String? minInt(String? value, int min, {String label = 'Cantidad'}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label es obligatoria.';
    final parsed = int.tryParse(text);
    if (parsed == null) return 'Ingresa un número entero.';
    if (parsed < min) return '$label debe ser mayor o igual a $min.';
    return null;
  }

  static String? discountPct(String? value) {
    final err = nonNegativeNumber(value, label: 'Descuento');
    if (err != null) return err;
    final parsed = parseDoubleSafe(value, 0);
    if (parsed > 95) return 'El descuento máximo permitido es 95%.';
    return null;
  }

  static String? serverUrl(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Ingresa la URL del servidor.';
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return 'Usa un formato válido como http://10.0.2.2:3000';
    }
    return null;
  }
}
