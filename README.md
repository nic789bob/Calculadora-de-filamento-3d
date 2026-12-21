# Calculadora-de-filamento-3d — Distrito 3D Móvil

Aplicación móvil multiplataforma (**Flutter + Dart**) con backend API REST (**Node.js + Express**) para el cálculo de costos de impresión 3D, cotizaciones multi-referencia, gestión de catálogo y control de órdenes con abonos y saldos pendientes.

> [!IMPORTANT]
> ### ¿Por qué la versión publicada en GitHub está desconectada del PC principal?
> Esta versión del repositorio —incluyendo el archivo **`Distrito3D_Movil.apk`**— fue **desconectada intencionalmente del computador principal de producción** por motivos de **seguridad y privacidad**:
> - **Protección de datos reales:** el sistema operativo de escritorio de Distrito 3D contiene clientes reales, pedidos activos, saldos y costos de producción privados. Publicar claves de enlace remoto o conectar el APK de GitHub al PC real expondría información real del negocio a terceros.
> - **Entorno aislado y reproducible:** cualquier persona que clone este repositorio o instale el APK puede ejecutar su propia instancia local con **PostgreSQL (Docker Compose)** o **SQLite local independiente** (`backend/data/distrito3d_movil.db`) cargada con datos ficticios de prueba (`npm run seed`), sin afectar ni depender del PC principal.
> - **Cero secretos en el repositorio:** no se incluye `.env`, claves de túnel remoto ni rutas locales del PC; el APK de GitHub se compiló **sin `REMOTE_LINK_KEY`**, por lo que apunta al servidor local que configures (`http://10.0.2.2:3000` en emulador Android o tu propia IP/URL desde **Configurar API**).

---

## Integrantes

- **Nicolas Cala**

---

## Objetivo

Permitir desde dispositivos móviles consultar el catálogo de piezas 3D, calcular costos reales de producción (gramos de filamento PLA, tiempo de impresión/electricidad, insumos adicionales, margen de ganancia, escalas de mayoreo y envío opcional en Bogotá), armar cotizaciones multi-referencia listas para WhatsApp y registrar órdenes con seguimiento de abonos y saldos pendientes con persistencia en base de datos.

---

## Descarga rápida del APK independiente (Android)

El instalador compilado para Android (desconectado del PC de producción, listo para pruebas locales) está incluido en la raíz del repositorio:

- **[`Distrito3D_Movil.apk`](Distrito3D_Movil.apk)**

*(Para probar el APK en un celular físico, ejecuta el backend en tu propio computador y en la pantalla de Login toca **Configurar API** para escribir `http://<IP-de-tu-PC>:3000`.)*

---

## Tecnologías utilizadas

- **Frontend móvil:** Flutter 3.x, Dart 3.x, Material 3, `provider`, `http`, `shared_preferences`, `crypto`
- **Backend REST:** Node.js, Express, `cors`, `helmet`, `dotenv`, `bcryptjs`, `jsonwebtoken` (JWT), `pg`
- **Base de datos:** PostgreSQL 16 (Docker Compose) y SQLite local en modo WAL
- **Pruebas:** `flutter_test` (7 pruebas unitarias y de widgets) y `node:test` (7 pruebas de integración REST)

---

## Requisitos previos

- **Flutter SDK** 3.24+
- **Node.js** 22.5+ (para SQLite integrado) o **Node.js** 20+ (para PostgreSQL)
- **Android Studio / Emulador Android**, dispositivo físico Android/iOS o navegador Edge/Chrome
- *(Opcional)* **Docker Desktop** o **PostgreSQL 16**

---

## Instalación y ejecución (100% independiente)

### 1. Backend (Node.js + Express)

```bash
cd backend
npm install
cp .env.example .env
```

Edite `backend/.env` ajustando `JWT_SECRET` y elija su motor de base de datos:

#### Modo A: PostgreSQL con Docker Compose
```bash
docker compose up -d postgres
```
En `backend/.env`:
```env
DB_CLIENT=postgres
PGHOST=localhost
PGPORT=5432
PGUSER=distrito3d_user
PGPASSWORD=distrito3d_demo_pass
PGDATABASE=distrito3d_movil
```
Luego inicialice tablas, datos de prueba y servidor:
```bash
cd backend
npm run migrate
npm run seed
npm start
```

#### Modo B: SQLite local independiente *(sin instalar PostgreSQL)*
Con los valores por defecto de `backend/.env.example` (`DB_CLIENT=sqlite`, `SQLITE_DB_PATH=./data/distrito3d_movil.db`), el backend crea automáticamente su propia base de datos local y siembra datos de prueba:

```bash
cd backend
npm run migrate
npm run seed
npm start
```

Verifique el estado en `http://localhost:3000/api/health`.

---

### 2. Aplicación móvil (Flutter)

```bash
cd mobile_app
flutter pub get
```

- **Emulador Android:** `flutter run` *(apunta automáticamente a `http://10.0.2.2:3000`)*
- **Navegador (Edge/Chrome):** `flutter run -d edge` *(apunta automáticamente a `http://localhost:3000`)*
- **Celular físico en la misma red Wi-Fi:** abra la pantalla de inicio de sesión, toque **Configurar API** y escriba `http://<IP-de-tu-PC>:3000` (el backend muestra tu IP local al arrancar).

---

## Credenciales de prueba

Al ejecutar `npm run seed` se crean estas cuentas de prueba con contraseñas cifradas mediante `bcryptjs`:

| Rol | Usuario / Correo | Contraseña |
| :--- | :--- | :--- |
| **Administrador** | `calanicolas608@gmail.com` | `1034777548` |
| **Operador** | `operador` | `8545` |

También es posible registrar cuentas nuevas desde la pantalla **Crear cuenta**.

---

## Endpoints principales de la API REST

| Método | Ruta | Auth | Descripción |
| :---: | :--- | :---: | :--- |
| `GET` | `/api/health` | No | Estado del servidor, motor de BD y conteos |
| `POST` | `/api/auth/register` | No | Registro de usuario (hash `bcrypt` + JWT) |
| `POST` | `/api/auth/login` | No | Inicio de sesión y emisión de JWT |
| `GET` | `/api/auth/me` | JWT | Perfil del usuario autenticado |
| `GET` / `PUT` / `POST` | `/api/config` · `/api/config/reset` | JWT | Costos base y escalas de mayoreo |
| `GET` / `POST` / `PUT` / `DELETE` | `/api/products` · `/api/products/:id` | JWT | CRUD completo del catálogo de productos 3D |
| `GET` / `POST` / `DELETE` | `/api/quotes` · `/api/quotes/:id` | JWT | Cálculo y persistencia de cotizaciones multi-referencia |
| `GET` / `POST` / `PUT` / `PATCH` / `DELETE` | `/api/orders` · `/api/orders/:id/payment` | JWT | Órdenes, resumen financiero diario y registro de abonos |

---

## Pruebas automatizadas

```bash
# Backend
cd backend
npm test

# Frontend Flutter
cd mobile_app
flutter analyze
flutter test
```
