-- =====================================================================
-- MODELO FISICO DEL DATA WAREHOUSE (esquema estrella)
-- Se ejecuta a mano (Adminer o Spoon > Execute SQL) sobre el contenedor
-- "staging" (base datawarehouse), UNA VEZ que el Staging (schema public,
-- tablas stg_*) ya esta cargado por el Job de Pentaho.
-- Fase 2 del proyecto: Staging -> DW. Sigue la misma regla de negocio:
-- solo activos/personal/mantenimiento, nada de ventas/facturas/dinero.
--
-- 4 cubos OLAP, 3 dimensiones cada uno (dimensiones conformadas entre cubos):
--   1. fact_uso_maquinas          -> dim_tiempo, dim_maquinaria, dim_mecanico
--   2. fact_mantenimiento         -> dim_tiempo, dim_maquinaria, dim_tipo_falla
--   3. fact_prestamos_herramientas-> dim_tiempo, dim_herramienta, dim_mecanico
--   4. fact_eficiencia_mensual    -> dim_tiempo, dim_sucursal, dim_turno
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dw;

DROP TABLE IF EXISTS dw.fact_eficiencia_mensual;
DROP TABLE IF EXISTS dw.fact_prestamos_herramientas;
DROP TABLE IF EXISTS dw.fact_mantenimiento;
DROP TABLE IF EXISTS dw.fact_uso_maquinas;
DROP TABLE IF EXISTS dw.dim_responsable;
DROP TABLE IF EXISTS dw.dim_turno;
DROP TABLE IF EXISTS dw.dim_tipo_falla;
DROP TABLE IF EXISTS dw.dim_sucursal;
DROP TABLE IF EXISTS dw.dim_herramienta;
DROP TABLE IF EXISTS dw.dim_maquinaria;
DROP TABLE IF EXISTS dw.dim_mecanico;
DROP TABLE IF EXISTS dw.dim_tiempo;

-- ---------------------------------------------------------------------
-- DIMENSION TIEMPO (conformada: la usan los 4 cubos)
-- id_tiempo es un entero YYYYMMDD (surrogate key clasico de Kimball),
-- separado de la fecha real, tal como pidio el profesor.
-- ---------------------------------------------------------------------
CREATE TABLE dw.dim_tiempo (
    id_tiempo        INT PRIMARY KEY,        -- formato YYYYMMDD, ej. 20240115
    fecha            DATE NOT NULL UNIQUE,
    dia              INT NOT NULL,            -- dia del mes: 1-31
    nombre_dia       VARCHAR(15) NOT NULL,    -- Lunes, Martes...
    dia_semana_num   INT NOT NULL,            -- 1=Lunes ... 7=Domingo (ISO)
    semana_anio      INT NOT NULL,            -- 1-53
    mes              INT NOT NULL,            -- 1-12
    nombre_mes       VARCHAR(15) NOT NULL,
    anio_mes         VARCHAR(7)  NOT NULL,    -- 'YYYY-MM', para cruzar con el Excel
    trimestre        INT NOT NULL,            -- 1-4
    semestre         INT NOT NULL,            -- 1-2
    anio             INT NOT NULL,
    es_fin_semana    BOOLEAN NOT NULL
);

-- Poblado matematico del rango completo del proyecto (2024-01-01..2026-12-31)
INSERT INTO dw.dim_tiempo (id_tiempo, fecha, dia, nombre_dia, dia_semana_num,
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
-- OTRAS DIMENSIONES
-- ---------------------------------------------------------------------

CREATE TABLE dw.dim_mecanico (
    id_mecanico    INT PRIMARY KEY,
    nombres        VARCHAR(60) NOT NULL,
    apellidos      VARCHAR(60) NOT NULL,
    ciudad         VARCHAR(40),
    provincia      VARCHAR(40),
    especialidad   VARCHAR(50)
);

CREATE TABLE dw.dim_maquinaria (
    id_maquina        INT PRIMARY KEY,
    nombre_maquina    VARCHAR(100) NOT NULL,
    marca             VARCHAR(50),
    codigo_sucursal   VARCHAR(10),
    estado_actual     VARCHAR(30)
);

CREATE TABLE dw.dim_herramienta (
    id_herramienta      INT PRIMARY KEY,
    nombre_herramienta  VARCHAR(80) NOT NULL,
    marca               VARCHAR(50),
    categoria           VARCHAR(50)
);

CREATE TABLE dw.dim_sucursal (
    codigo_sucursal  VARCHAR(10) PRIMARY KEY,
    nombre_oficial   VARCHAR(60) NOT NULL,
    ciudad           VARCHAR(40),
    latitud          NUMERIC(9,6),
    longitud         NUMERIC(9,6)
);

-- NUEVA: antes "tipo_falla" vivia como texto plano dentro de fact_mantenimiento
-- (dimension degenerada). Se promueve a dimension real para completar las
-- 3 dimensiones exigidas del Cubo Mantenimiento.
CREATE TABLE dw.dim_tipo_falla (
    id_tipo_falla  SERIAL PRIMARY KEY,
    tipo_falla     VARCHAR(80) NOT NULL UNIQUE
);

-- NUEVA: 100% de origen Excel (Catalogo_Turnos). No existe en MySQL/Postgres.
CREATE TABLE dw.dim_turno (
    codigo_turno  VARCHAR(10) PRIMARY KEY,
    turno         VARCHAR(20) NOT NULL,
    hora_inicio   VARCHAR(5),
    hora_fin      VARCHAR(5)
);

-- NUEVA: 100% de origen Excel (Catalogo_Responsables). Disponible para otros
-- reportes; no se usa como una de las 3 dimensiones del Cubo Eficiencia
-- (ver justificacion en la guia de sustentacion).
CREATE TABLE dw.dim_responsable (
    codigo_responsable  VARCHAR(10) PRIMARY KEY,
    responsable         VARCHAR(80) NOT NULL,
    cargo               VARCHAR(50)
);

-- ---------------------------------------------------------------------
-- HECHOS
-- ---------------------------------------------------------------------

-- CUBO 1 - Uso de Maquinaria. Grano: un registro de uso de maquina.
CREATE TABLE dw.fact_uso_maquinas (
    id_uso           INT PRIMARY KEY,
    id_maquina       INT NOT NULL REFERENCES dw.dim_maquinaria(id_maquina),
    id_mecanico      INT NOT NULL REFERENCES dw.dim_mecanico(id_mecanico),
    id_tiempo        INT NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    horas_uso        NUMERIC(6,2) NOT NULL
);

-- CUBO 2 - Mantenimiento Correctivo. Grano: un mantenimiento correctivo.
CREATE TABLE dw.fact_mantenimiento (
    id_mantenimiento   INT PRIMARY KEY,
    id_maquina         INT NOT NULL REFERENCES dw.dim_maquinaria(id_maquina),
    id_tipo_falla      INT NOT NULL REFERENCES dw.dim_tipo_falla(id_tipo_falla),
    id_tiempo          INT NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    horas_inactividad  NUMERIC(6,2)
);

-- CUBO 3 - Prestamo de Herramientas. Grano: un prestamo de herramienta.
CREATE TABLE dw.fact_prestamos_herramientas (
    id_prestamo      INT PRIMARY KEY,
    id_herramienta   INT NOT NULL REFERENCES dw.dim_herramienta(id_herramienta),
    id_mecanico      INT NOT NULL REFERENCES dw.dim_mecanico(id_mecanico),
    id_tiempo        INT NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    dias_prestamo    INT,
    devuelto         BOOLEAN NOT NULL DEFAULT FALSE
);

-- CUBO 4 - Eficiencia Operativa (Excel). Grano: sucursal x mes.
CREATE TABLE dw.fact_eficiencia_mensual (
    codigo_sucursal                  VARCHAR(10) NOT NULL REFERENCES dw.dim_sucursal(codigo_sucursal),
    id_tiempo                        INT NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    codigo_turno                     VARCHAR(10) NOT NULL REFERENCES dw.dim_turno(codigo_turno),
    meta_horas_operativas            INT,
    limite_horas_muertas             INT,
    meta_mantenimientos_preventivos  INT,
    meta_calibraciones_programadas   INT,
    meta_certificaciones_vigentes    INT,
    PRIMARY KEY (codigo_sucursal, id_tiempo)
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'dw' ORDER BY table_name;
