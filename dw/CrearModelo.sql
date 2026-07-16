-- =====================================================================
-- MODELO FISICO DEL DATA WAREHOUSE (esquema estrella)
-- Se ejecuta a mano (Adminer o Spoon > Execute SQL) sobre el contenedor
-- "staging" (base datawarehouse), UNA VEZ que el Staging (schema public,
-- tablas stg_*) ya esta cargado por el Job de Pentaho.
-- Fase 2 del proyecto: Staging -> DW. Sigue la misma regla de negocio:
-- solo activos/personal/mantenimiento, nada de ventas/facturas/dinero.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dw;

DROP TABLE IF EXISTS dw.fact_eficiencia_mensual;
DROP TABLE IF EXISTS dw.fact_prestamos_herramientas;
DROP TABLE IF EXISTS dw.fact_mantenimiento;
DROP TABLE IF EXISTS dw.fact_uso_maquinas;
DROP TABLE IF EXISTS dw.dim_sucursal;
DROP TABLE IF EXISTS dw.dim_herramienta;
DROP TABLE IF EXISTS dw.dim_maquinaria;
DROP TABLE IF EXISTS dw.dim_mecanico;
DROP TABLE IF EXISTS dw.dim_tiempo;

-- ---------------------------------------------------------------------
-- DIMENSIONES
-- ---------------------------------------------------------------------

CREATE TABLE dw.dim_tiempo (
    id_tiempo     DATE PRIMARY KEY,
    anio          INT NOT NULL,
    mes_numero    INT NOT NULL,
    nombre_mes    VARCHAR(15) NOT NULL,
    trimestre     VARCHAR(2)  NOT NULL,
    dia_semana    VARCHAR(15) NOT NULL
);

-- Poblado matematico del rango completo del proyecto (2024-01-01..2026-12-31)
INSERT INTO dw.dim_tiempo (id_tiempo, anio, mes_numero, nombre_mes, trimestre, dia_semana)
WITH RECURSIVE fechas AS (
    SELECT DATE '2024-01-01' AS f
    UNION ALL
    SELECT f + 1 FROM fechas WHERE f < DATE '2026-12-31'
)
SELECT
    f,
    EXTRACT(YEAR FROM f)::INT,
    EXTRACT(MONTH FROM f)::INT,
    TO_CHAR(f, 'TMMonth'),
    'Q' || EXTRACT(QUARTER FROM f)::INT,
    TO_CHAR(f, 'TMDay')
FROM fechas;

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
    ciudad           VARCHAR(40)
);

-- ---------------------------------------------------------------------
-- HECHOS
-- ---------------------------------------------------------------------

-- Grano: un registro de uso de maquina.
CREATE TABLE dw.fact_uso_maquinas (
    id_uso           INT PRIMARY KEY,
    id_maquina       INT NOT NULL REFERENCES dw.dim_maquinaria(id_maquina),
    id_mecanico      INT NOT NULL REFERENCES dw.dim_mecanico(id_mecanico),
    id_tiempo        DATE NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    horas_uso        NUMERIC(6,2) NOT NULL
);

-- Grano: un mantenimiento correctivo.
CREATE TABLE dw.fact_mantenimiento (
    id_mantenimiento   INT PRIMARY KEY,
    id_maquina         INT NOT NULL REFERENCES dw.dim_maquinaria(id_maquina),
    id_tiempo          DATE NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    tipo_falla         VARCHAR(80),
    horas_inactividad  NUMERIC(6,2)
);

-- Grano: un prestamo de herramienta.
CREATE TABLE dw.fact_prestamos_herramientas (
    id_prestamo      INT PRIMARY KEY,
    id_herramienta   INT NOT NULL REFERENCES dw.dim_herramienta(id_herramienta),
    id_mecanico      INT NOT NULL REFERENCES dw.dim_mecanico(id_mecanico),
    id_tiempo        DATE NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    dias_prestamo    INT,
    devuelto         BOOLEAN NOT NULL DEFAULT FALSE
);

-- Grano: sucursal x mes (metas gerenciales del Excel).
CREATE TABLE dw.fact_eficiencia_mensual (
    codigo_sucursal                  VARCHAR(10) NOT NULL REFERENCES dw.dim_sucursal(codigo_sucursal),
    mes_anio                         VARCHAR(7)  NOT NULL,
    meta_horas_operativas            INT,
    limite_horas_muertas             INT,
    meta_mantenimientos_preventivos  INT,
    meta_calibraciones_programadas   INT,
    meta_certificaciones_vigentes    INT,
    PRIMARY KEY (codigo_sucursal, mes_anio)
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'dw' ORDER BY table_name;
