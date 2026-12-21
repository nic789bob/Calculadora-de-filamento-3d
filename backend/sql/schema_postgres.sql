-- ============================================================================
-- Distrito 3D Móvil — Esquema PostgreSQL
-- Compatible con todas las entidades de catálogo, cotizaciones, órdenes y auth
-- ============================================================================

CREATE TABLE IF NOT EXISTS usuarios (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL,
    email VARCHAR(160) NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    rol VARCHAR(30) NOT NULL DEFAULT 'operador' CHECK (rol IN ('admin', 'operador')),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS configuracion (
    clave VARCHAR(80) PRIMARY KEY,
    valor_json TEXT NOT NULL,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS consultas (
    id SERIAL PRIMARY KEY,
    fecha TEXT NOT NULL,
    referencia TEXT NOT NULL DEFAULT '',
    producto TEXT NOT NULL,
    cliente TEXT DEFAULT 'General',
    gramos DOUBLE PRECISION NOT NULL DEFAULT 0,
    tiempo_formateado TEXT DEFAULT '0h 0m 0s',
    horas_totales DOUBLE PRECISION NOT NULL DEFAULT 0,
    adicionales_json TEXT DEFAULT '{}',
    costo_material DOUBLE PRECISION NOT NULL DEFAULT 0,
    costo_tiempo DOUBLE PRECISION NOT NULL DEFAULT 0,
    costo_adicionales DOUBLE PRECISION NOT NULL DEFAULT 0,
    costo_produccion_unit DOUBLE PRECISION NOT NULL DEFAULT 0,
    margen_pct DOUBLE PRECISION NOT NULL DEFAULT 100,
    monto_extra DOUBLE PRECISION NOT NULL DEFAULT 0,
    precio_venta_unit DOUBLE PRECISION NOT NULL DEFAULT 0,
    ganancia_unit_normal DOUBLE PRECISION NOT NULL DEFAULT 0,
    cantidad_lote INTEGER NOT NULL DEFAULT 1,
    descuento_mayoreo_pct DOUBLE PRECISION NOT NULL DEFAULT 0,
    precio_unit_mayoreo DOUBLE PRECISION NOT NULL DEFAULT 0,
    ganancia_unit_mayoreo DOUBLE PRECISION NOT NULL DEFAULT 0,
    costo_total_lote DOUBLE PRECISION NOT NULL DEFAULT 0,
    ganancia_total_lote DOUBLE PRECISION NOT NULL DEFAULT 0,
    valor_total_exportar DOUBLE PRECISION NOT NULL DEFAULT 0,
    escalas_json TEXT DEFAULT '[]',
    items_cotizacion_json TEXT DEFAULT '[]',
    modo_venta TEXT DEFAULT 'Unidades',
    estado_pago TEXT DEFAULT 'Pendiente',
    monto_abono DOUBLE PRECISION DEFAULT 0,
    saldo_pendiente DOUBLE PRECISION DEFAULT 0,
    piezas_json TEXT DEFAULT '[]'
);

CREATE TABLE IF NOT EXISTS ordenes (
    id SERIAL PRIMARY KEY,
    numero_orden TEXT NOT NULL DEFAULT '',
    fecha TEXT NOT NULL,
    cliente TEXT NOT NULL,
    resumen_items TEXT NOT NULL,
    cantidad_total INTEGER NOT NULL DEFAULT 1,
    costo_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    ganancia_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    valor_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    estado_pago TEXT NOT NULL DEFAULT 'Pendiente',
    monto_abono DOUBLE PRECISION NOT NULL DEFAULT 0,
    saldo_pendiente DOUBLE PRECISION NOT NULL DEFAULT 0,
    items_json TEXT DEFAULT '[]',
    notas TEXT DEFAULT '',
    generado_por TEXT DEFAULT '',
    costo_envio DOUBLE PRECISION NOT NULL DEFAULT 0,
    pasajes_envio INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS cotizaciones (
    id SERIAL PRIMARY KEY,
    codigo TEXT NOT NULL UNIQUE,
    fecha TEXT NOT NULL,
    cliente TEXT NOT NULL DEFAULT 'Cliente General',
    notas TEXT DEFAULT '',
    aplicar_mayoreo_global BOOLEAN NOT NULL DEFAULT FALSE,
    cantidad_total INTEGER NOT NULL DEFAULT 1,
    subtotal_productos DOUBLE PRECISION NOT NULL DEFAULT 0,
    costo_envio DOUBLE PRECISION NOT NULL DEFAULT 0,
    pasajes_envio INTEGER NOT NULL DEFAULT 0,
    costo_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    ganancia_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    valor_total DOUBLE PRECISION NOT NULL DEFAULT 0,
    items_json TEXT NOT NULL DEFAULT '[]',
    creado_por TEXT DEFAULT '',
    usuario_id INTEGER REFERENCES usuarios(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_consultas_ref ON consultas(referencia);
CREATE INDEX IF NOT EXISTS idx_consultas_prod ON consultas(producto);
CREATE INDEX IF NOT EXISTS idx_ordenes_num ON ordenes(numero_orden);
CREATE INDEX IF NOT EXISTS idx_ordenes_cli ON ordenes(cliente);
CREATE INDEX IF NOT EXISTS idx_ordenes_pago ON ordenes(estado_pago);
CREATE INDEX IF NOT EXISTS idx_ordenes_fec ON ordenes(fecha);
CREATE INDEX IF NOT EXISTS idx_cotizaciones_cod ON cotizaciones(codigo);
CREATE INDEX IF NOT EXISTS idx_cotizaciones_cli ON cotizaciones(cliente);
