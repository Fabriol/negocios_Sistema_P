-- =====================================================================
-- MODELO FISICO DEL DATA WAREHOUSE (esquema estrella)
-- Se ejecuta a mano (Adminer o Spoon > Execute SQL) sobre el contenedor
-- "staging" (base datawarehouse), UNA VEZ que el Staging (schema public,
-- tablas stg_*) ya esta cargado por el Job de Pentaho.
-- Fase 2 del proyecto: Staging -> DW. Sigue la misma regla de negocio:
-- solo activos/personal/mantenimiento, nada de ventas/facturas/dinero.
--
-- 4 cubos OLAP, 3-4 dimensiones cada uno (dimensiones conformadas entre cubos):
--   1. fact_uso_maquinas          -> dim_tiempo, dim_maquinaria, dim_mecanico
--   2. fact_mantenimiento         -> dim_tiempo, dim_maquinaria, dim_tipo_falla
--   3. fact_prestamos_herramientas-> dim_tiempo, dim_herramienta, dim_mecanico
--   4. fact_compras_repuestos     -> dim_tiempo, dim_proveedor, dim_item,
--                                    dim_sucursal, dim_estado_recepcion
--      (reemplaza al antiguo cubo "Eficiencia Operativa"; fuente Excel
--      actualizada a Compras_Repuestos_Taller_2024_2026.xlsx)
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dw;

DROP TABLE IF EXISTS dw.fact_compras_repuestos;
DROP TABLE IF EXISTS dw.fact_prestamos_herramientas;
DROP TABLE IF EXISTS dw.fact_mantenimiento;
DROP TABLE IF EXISTS dw.fact_uso_maquinas;
DROP TABLE IF EXISTS dw.dim_estado_recepcion;
DROP TABLE IF EXISTS dw.dim_item;
DROP TABLE IF EXISTS dw.dim_proveedor;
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

-- NUEVA: 100% de origen Excel (Cond_Comerciales_Proveedores). Catalogo de
-- proveedores externos de repuestos/herramientas/maquinaria. No confundir
-- con proveedores_equipos (PostgreSQL gestion_activos, otro catalogo).
CREATE TABLE dw.dim_proveedor (
    codigo_proveedor        VARCHAR(10) PRIMARY KEY,
    proveedor                VARCHAR(80) NOT NULL,
    condicion_pago            VARCHAR(30),
    dias_entrega_promedio     INT,
    descuento_volumen_pct     NUMERIC(5,2)
);

-- NUEVA: 100% de origen Excel (Catalogo_Precios_Items). Catalogo de items
-- comprables (repuestos, herramientas, maquinaria).
CREATE TABLE dw.dim_item (
    codigo_item     VARCHAR(10) PRIMARY KEY,
    item            VARCHAR(100) NOT NULL,
    tipo_item       VARCHAR(30),
    categoria       VARCHAR(50),
    unidad_compra   VARCHAR(20)
);

-- NUEVA: antes "estado_recepcion" vivia como texto plano en el Excel de
-- compras (dimension degenerada, con errores de formato intencionales:
-- mayusculas/minusculas/espacios). Se promueve a dimension real ya
-- normalizada, mismo patron que dim_tipo_falla.
CREATE TABLE dw.dim_estado_recepcion (
    id_estado_recepcion  SERIAL PRIMARY KEY,
    estado_recepcion     VARCHAR(20) NOT NULL UNIQUE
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

-- CUBO 4 - Compras de Repuestos (Excel). Grano: una linea de compra (orden
-- de compra a un proveedor, por un item, entregada en una sucursal).
CREATE TABLE dw.fact_compras_repuestos (
    id_compra               VARCHAR(10) PRIMARY KEY,
    codigo_proveedor          VARCHAR(10) NOT NULL REFERENCES dw.dim_proveedor(codigo_proveedor),
    codigo_item                VARCHAR(10) NOT NULL REFERENCES dw.dim_item(codigo_item),
    codigo_sucursal            VARCHAR(10) NOT NULL REFERENCES dw.dim_sucursal(codigo_sucursal),
    id_tiempo                  INT NOT NULL REFERENCES dw.dim_tiempo(id_tiempo),
    id_estado_recepcion        INT NOT NULL REFERENCES dw.dim_estado_recepcion(id_estado_recepcion),
    fecha_estimada_entrega     DATE,
    cantidad_comprada          INT NOT NULL,
    costo_unitario_lista       NUMERIC(10,2),
    descuento_pct              NUMERIC(6,4),
    costo_unitario_neto        NUMERIC(10,2),
    valor_neto                 NUMERIC(12,2) NOT NULL
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'dw' ORDER BY table_name;
