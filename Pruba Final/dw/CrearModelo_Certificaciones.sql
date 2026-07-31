

CREATE SCHEMA IF NOT EXISTS prueba_final;

DROP TABLE IF EXISTS prueba_final.fact_certificaciones;
DROP TABLE IF EXISTS prueba_final.dim_entidad;
DROP TABLE IF EXISTS prueba_final.dim_mecanico;
DROP TABLE IF EXISTS prueba_final.dim_tiempo;

-- ---------------------------------------------------------------------
-- DIMENSION TIEMPO (independiente; mismo patron de surrogate key
-- YYYYMMDD de Kimball usado en todo el proyecto)
-- ---------------------------------------------------------------------
CREATE TABLE prueba_final.dim_tiempo (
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

INSERT INTO prueba_final.dim_tiempo (id_tiempo, fecha, dia, nombre_dia, dia_semana_num,
                           semana_anio, mes, nombre_mes, anio_mes, trimestre,
                           semestre, anio, es_fin_semana)
WITH RECURSIVE fechas AS (
    SELECT DATE '2024-01-01' AS f
    UNION ALL
    SELECT f + 1 FROM fechas WHERE f < DATE '2029-12-31'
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
-- Rango extendido a 2029 porque fecha_vencimiento de las certificaciones
-- llega hasta ~4 años despues de fecha_obtencion (2024-2026).

-- ---------------------------------------------------------------------
-- DIMENSION MECANICO (copia independiente para este modelo)
-- ---------------------------------------------------------------------
CREATE TABLE prueba_final.dim_mecanico (
    id_mecanico    INT PRIMARY KEY,
    nombres        VARCHAR(60) NOT NULL,
    apellidos      VARCHAR(60) NOT NULL,
    ciudad         VARCHAR(40),
    provincia      VARCHAR(40),
    especialidad   VARCHAR(50)
);

-- ---------------------------------------------------------------------
-- DIMENSION ENTIDAD (NUEVA: antes "entidad_certificadora" vivia como
-- texto plano dentro de certificaciones_mecanicos -> dimension
-- degenerada. Se promueve a dimension real, mismo patron usado para
-- dim_tipo_falla / dim_resultado en cubos anteriores).
-- ---------------------------------------------------------------------
CREATE TABLE prueba_final.dim_entidad (
    id_entidad             SERIAL PRIMARY KEY,
    entidad_certificadora  VARCHAR(80) NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------
-- HECHO - Certificaciones Tecnicas. Grano: una certificacion obtenida
-- por un mecanico, para un tipo de equipo, con una entidad certificadora.
-- ---------------------------------------------------------------------
CREATE TABLE prueba_final.fact_certificaciones (
    id_certificacion         INT PRIMARY KEY,
    id_mecanico              INT NOT NULL REFERENCES prueba_final.dim_mecanico(id_mecanico),
    id_tiempo                INT NOT NULL REFERENCES prueba_final.dim_tiempo(id_tiempo),
    id_entidad               INT NOT NULL REFERENCES prueba_final.dim_entidad(id_entidad),
    nombre_equipo_certificado VARCHAR(80),
    fecha_vencimiento        DATE NOT NULL,
    dias_vigencia            INT NOT NULL
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'prueba_final' ORDER BY table_name;
