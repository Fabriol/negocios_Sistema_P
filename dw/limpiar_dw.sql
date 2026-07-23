-- Reinicia TODO el esquema dw (hechos y dimensiones) en un solo TRUNCATE.
-- Necesario porque Postgres no permite truncar una dimension referenciada
-- por FK a menos que la tabla de hechos se trunque en el MISMO comando.
-- Ejecutar esto (en Adminer o psql) antes de correr jCargar_DW.kjb de nuevo.
TRUNCATE TABLE
    dw.fact_uso_maquinas,
    dw.fact_mantenimiento,
    dw.fact_prestamos_herramientas,
    dw.fact_eficiencia_mensual,
    dw.dim_mecanico,
    dw.dim_maquinaria,
    dw.dim_herramienta,
    dw.dim_sucursal,
    dw.dim_turno,
    dw.dim_tipo_falla,
    dw.dim_responsable;
