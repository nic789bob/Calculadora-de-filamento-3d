// Modelo de datos que representa al usuario autenticado devuelto por el backend.

/// Información básica del perfil de usuario y su rol (admin u operador).
class UserModel {
  final int id;
  final String nombre;
  final String email;
  final String rol;
  final String? creadoEn;

  const UserModel({
    required this.id,
    required this.nombre,
    required this.email,
    required this.rol,
    this.creadoEn,
  });

  bool get isAdmin => rol.toLowerCase() == 'admin';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      nombre: (json['nombre'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      rol: (json['rol'] ?? 'operador').toString(),
      creadoEn: json['creado_en']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'email': email,
        'rol': rol,
        'creado_en': creadoEn,
      };
}
