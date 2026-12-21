-- ============================================================================
-- Distrito 3D Móvil — Datos semilla base para PostgreSQL
-- Nota: Para crear también los usuarios de prueba con hash bcrypt ejecute:
--       npm run seed
-- ============================================================================

INSERT INTO configuracion (clave, valor_json)
VALUES (
  'distrito3d_config',
  '{"costos_base":{"costo_por_gramo_pla":55,"costo_por_hora_luz":500,"costo_cadena":200,"costo_bolsa":300,"costo_pintura":2087,"costo_barniz":3750,"costo_pasaje_bogota":3550},"escalas_mayoreo":[{"cantidad":12,"descuento_pct":5},{"cantidad":24,"descuento_pct":9},{"cantidad":45,"descuento_pct":12},{"cantidad":90,"descuento_pct":15}],"generadores_orden":["Sebastian Ballesteros","Nicolas Cala"]}'
)
ON CONFLICT (clave) DO NOTHING;
