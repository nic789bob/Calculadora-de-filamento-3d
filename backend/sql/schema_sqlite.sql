-- ============================================================================
-- Distrito 3D Móvil — Esquema SQLite
-- 100% compatible con la base de datos compartida historial_distrito3d.db de PC
-- ============================================================================

CREATE TABLE IF NOT EXISTS usuarios (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    rol TEXT NOT NULL DEFAULT 'operador',
    activo INTEGER NOT NULL DEFAULT 1,
    creado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS configuracion (
    clave TEXT PRIMARY KEY,
    valor_json TEXT NOT NULL,
    actualizado_en TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS consultas (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    fecha TEXT NOT NULL,
    referencia TEXT DEFAULT '',
    producto TEXT NOT NULL,
    cliente TEXT,
    gramos REAL,
    tiempo_formateado TEXT,
    horas_totales REAL,
    adicionales_json TEXT,
    costo_material REAL,
    costo_tiempo REAL,
    costo_adicionales REAL,
    costo_produccion_unit REAL,
    margen_pct REAL,
    monto_extra REAL,
    precio_venta_unit REAL,
    ganancia_unit_normal REAL,
    cantidad_lote INTEGER,
    descuento_mayoreo_pct REAL,
    precio_unit_mayoreo REAL,
    ganancia_unit_mayoreo REAL,
    costo_total_lote REAL,
    ganancia_total_lote REAL,
    valor_total_exportar REAL,
    escalas_json TEXT,
    items_cotizacion_json TEXT DEFAULT '[]',
    modo_venta TEXT DEFAULT 'Unidades',
    estado_pago TEXT DEFAULT 'Pendiente',
    monto_abono REAL DEFAULT 0.0,
    saldo_pendiente REAL DEFAULT 0.0,
    piezas_json TEXT DEFAULT '[]'
);

CREATE TABLE IF NOT EXISTS ordenes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    numero_orden TEXT DEFAULT '',
    fecha TEXT NOT NULL,
    cliente TEXT NOT NULL,
    resumen_items TEXT NOT NULL,
    cantidad_total INTEGER DEFAULT 1,
    costo_total REAL DEFAULT 0.0,
    ganancia_total REAL DEFAULT 0.0,
    valor_total REAL DEFAULT 0.0,
    estado_pago TEXT DEFAULT 'Pendiente',
    monto_abono REAL DEFAULT 0.0,
    saldo_pendiente REAL DEFAULT 0.0,
    items_json TEXT DEFAULT '[]',
    notas TEXT DEFAULT '',
    generado_por TEXT DEFAULT '',
    costo_envio REAL DEFAULT 0.0,
    pasajes_envio INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS cotizaciones (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    codigo TEXT NOT NULL UNIQUE,
    fecha TEXT NOT NULL,
    cliente TEXT NOT NULL DEFAULT 'Cliente General',
    notas TEXT DEFAULT '',
    aplicar_mayoreo_global INTEGER NOT NULL DEFAULT 0,
    cantidad_total INTEGER NOT NULL DEFAULT 1,
    subtotal_productos REAL NOT NULL DEFAULT 0.0,
    costo_envio REAL NOT NULL DEFAULT 0.0,
    pasajes_envio INTEGER NOT NULL DEFAULT 0,
    costo_total REAL NOT NULL DEFAULT 0.0,
    ganancia_total REAL NOT NULL DEFAULT 0.0,
    valor_total REAL NOT NULL DEFAULT 0.0,
    items_json TEXT NOT NULL DEFAULT '[]',
    creado_por TEXT DEFAULT '',
    usuario_id INTEGER
);

CREATE INDEX IF NOT EXISTS idx_consultas_ref ON consultas(referencia);
CREATE INDEX IF NOT EXISTS idx_consultas_prod ON consultas(producto);
CREATE INDEX IF NOT EXISTS idx_consultas_cli ON consultas(cliente);
CREATE INDEX IF NOT EXISTS idx_consultas_fec ON consultas(fecha);
CREATE INDEX IF NOT EXISTS idx_ordenes_num ON ordenes(numero_orden);
CREATE INDEX IF NOT EXISTS idx_ordenes_cli ON ordenes(cliente);
CREATE INDEX IF NOT EXISTS idx_ordenes_pago ON ordenes(estado_pago);
CREATE INDEX IF NOT EXISTS idx_ordenes_fec ON ordenes(fecha);
CREATE INDEX IF NOT EXISTS idx_cotizaciones_cod ON cotizaciones(codigo);
CREATE INDEX IF NOT EXISTS idx_cotizaciones_cli ON cotizaciones(cliente);
