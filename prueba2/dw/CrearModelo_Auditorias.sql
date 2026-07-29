-- =====================================================================
-- PRUEBA 2 - MODELO ESTRELLA INDEPENDIENTE (no es el de la actividad
-- autonoma). Proceso de negocio nuevo: AUDITORIAS DE MAQUINARIA
-- (control de calidad/cumplimiento normativo de los activos, hecho por
-- un auditor externo). Origen: PostgreSQL "gestion_activos",
-- tabla auditorias_maquinaria -> nunca usada por los 4 cubos de la
-- actividad autonoma (esos usan uso_maquinas, mantenimiento_correctivo,
-- registro_prestamos y el Excel de metas).
--
-- Se ejecuta a mano (Adminer o Spoon > Execute SQL) sobre el contenedor
-- "staging" (base datawarehouse), UNA VEZ que stg_auditorias (schema
-- public) ya esta cargado.
--
-- 1 cubo OLAP, 3 dimensiones:
--   fact_auditorias -> dim_tiempo, dim_maquinaria, dim_resultado
--
-- Pregunta de negocio que responde (distinta a la de Mantenimiento):
-- "¿Que porcentaje de auditorias externas aprueba cada maquina/mes?"
-- Mantenimiento (cubo de la actividad autonoma) mide HORAS DE
-- INACTIVIDAD por tipo de falla; este cubo mide CUMPLIMIENTO/APROBACION
-- en auditorias externas -> necesidad analitica distinta.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS prueba2;

DROP TABLE IF EXISTS prueba2.fact_auditorias;
DROP TABLE IF EXISTS prueba2.dim_resultado;
DROP TABLE IF EXISTS prueba2.dim_maquinaria;
DROP TABLE IF EXISTS prueba2.dim_tiempo;

-- ---------------------------------------------------------------------
-- DIMENSION TIEMPO (independiente de la de la actividad autonoma;
-- mismo patron de surrogate key YYYYMMDD de Kimball)
-- ---------------------------------------------------------------------
CREATE TABLE prueba2.dim_tiempo (
    id_tiempo        INT PRIMARY KEY,
    fecha            DATE NOT NULL UNIQUE,
    dia              INT NOT NULL,
    nombre_dia       VARCHAR(15) NOT NULL,
    dia_semana_num   INT NOT NULL,
    semana_anio      INT NOT NULL,
    mes              INT NOT NULL,
    nombre_mes       VARCHAR(15) NOT NULL,
    anio_mes         VARCHAR(7)  NOT NULL,
    trimestre        INT NOT NULL,
    semestre         INT NOT NULL,
    anio             INT NOT NULL,
    es_fin_semana    BOOLEAN NOT NULL
);

INSERT INTO prueba2.dim_tiempo (id_tiempo, fecha, dia, nombre_dia, dia_semana_num,
                           semana_anio, mes, nombre_mes, anio_mes, trimestre,
                           semestre, anio, es_fin_semana)
WITH RECURSIVE fechas AS (
    SELECT DATE '2024-01-01' AS f
    UNION ALL
    SELECT f + 1 FROM fechas WHERE f < DATE '2026-12-31'
)
SELECT
    TO_CHAR(f, 'YYYYMMDD')::INT,
    f,
    EXTRACT(DAY FROM f)::INT,
    (ARRAY['Lunes','Martes','Miercoles','Jueves','Viernes','Sabado','Domingo'])[EXTRACT(ISODOW FROM f)::INT],
    EXTRACT(ISODOW FROM f)::INT,
    EXTRACT(WEEK FROM f)::INT,
    EXTRACT(MONTH FROM f)::INT,
    (ARRAY['Enero','Febrero','Marzo','Abril','Mayo','Junio','Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre'])[EXTRACT(MONTH FROM f)::INT],
    TO_CHAR(f, 'YYYY-MM'),
    EXTRACT(QUARTER FROM f)::INT,
    CASE WHEN EXTRACT(MONTH FROM f) <= 6 THEN 1 ELSE 2 END,
    EXTRACT(YEAR FROM f)::INT,
    EXTRACT(ISODOW FROM f) IN (6, 7)
FROM fechas;

-- ---------------------------------------------------------------------
-- DIMENSION MAQUINARIA (copia independiente para este modelo; misma
-- fuente stg_maquinaria del staging comun)
-- ---------------------------------------------------------------------
CREATE TABLE prueba2.dim_maquinaria (
    id_maquina        INT PRIMARY KEY,
    nombre_maquina    VARCHAR(100) NOT NULL,
    marca             VARCHAR(50),
    codigo_sucursal   VARCHAR(10),
    estado_actual     VARCHAR(30)
);

-- ---------------------------------------------------------------------
-- DIMENSION RESULTADO (NUEVA: antes "resultado" era texto plano dentro
-- de auditorias_maquinaria / stg_auditorias -> dimension degenerada.
-- Se promueve a dimension real, mismo patron usado para dim_tipo_falla
-- en la actividad autonoma).
-- ---------------------------------------------------------------------
CREATE TABLE prueba2.dim_resultado (
    id_resultado  SERIAL PRIMARY KEY,
    resultado     VARCHAR(30) NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------
-- HECHO - Auditorias de Maquinaria. Grano: una auditoria externa
-- realizada a una maquina en una fecha.
-- ---------------------------------------------------------------------
CREATE TABLE prueba2.fact_auditorias (
    id_auditoria     INT PRIMARY KEY,
    id_maquina       INT NOT NULL REFERENCES prueba2.dim_maquinaria(id_maquina),
    id_tiempo        INT NOT NULL REFERENCES prueba2.dim_tiempo(id_tiempo),
    id_resultado     INT NOT NULL REFERENCES prueba2.dim_resultado(id_resultado),
    es_aprobada      BOOLEAN NOT NULL
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'prueba2' ORDER BY table_name;
