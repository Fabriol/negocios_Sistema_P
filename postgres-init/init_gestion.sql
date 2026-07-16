-- =====================================================================
-- BASE DE DATOS: gestion_activos (PostgreSQL 15)
-- Fuente OLTP 2/3 - Gestion de red de talleres y ciclo de vida de equipos
-- Generacion masiva via WITH RECURSIVE (3000 filas x 7 tablas = 21000)
-- =====================================================================

-- Usuario de conexion simplificado para Pentaho/Spoon (acceso total, solo demo academica)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'admin') THEN
        CREATE ROLE admin WITH LOGIN PASSWORD 'admin123' SUPERUSER;
    END IF;
END
$$;

DROP TABLE IF EXISTS vida_util_equipos;
DROP TABLE IF EXISTS incidentes_operativos;
DROP TABLE IF EXISTS cronograma_calibracion;
DROP TABLE IF EXISTS auditorias_maquinaria;
DROP TABLE IF EXISTS certificaciones_mecanicos;
DROP TABLE IF EXISTS proveedores_equipos;
DROP TABLE IF EXISTS red_talleres;

-- ---------------------------------------------------------------------
-- 1. red_talleres
-- Error intencional: duplicidad conceptual del nombre de sucursal
-- (codigo_sucursal es el identificador oficial y correcto)
-- ---------------------------------------------------------------------
CREATE TABLE red_talleres (
    id_registro       SERIAL PRIMARY KEY,
    codigo_sucursal   VARCHAR(10) NOT NULL,
    nombre_reportado  VARCHAR(60) NOT NULL,
    ciudad            VARCHAR(40),
    direccion         VARCHAR(100),
    fecha_registro    DATE
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
),
base AS (
    SELECT
        n,
        1 + floor(random()*10)::int AS suc_num,
        floor(random()*3)::int AS variante
    FROM seq
)
INSERT INTO red_talleres (codigo_sucursal, nombre_reportado, ciudad, direccion, fecha_registro)
SELECT
    'SUC-' || lpad(suc_num::text, 3, '0'),
    CASE variante
        WHEN 0 THEN 'TALLER ' || (ARRAY['SUR','NORTE','CENTRO','VALLE','ORIENTE','SANGOLQUI','EL BOSQUE','LA CAROLINA','CHILLOGALLO','CUMBAYA'])[suc_num]
        WHEN 1 THEN (ARRAY['Sur','Norte','Centro','Valle','Oriente','Sangolqui','ElBosque','LaCarolina','Chillogallo','Cumbaya'])[suc_num] || '-Taller'
        ELSE 'Taller' || (ARRAY['Sur','Norte','Centro','Valle','Oriente','Sangolqui','ElBosque','LaCarolina','Chillogallo','Cumbaya'])[suc_num]
    END,
    (ARRAY['Quito','Quito','Ambato','Latacunga','Quito','Quito','Quito','Quito','Quito','Quito'])[suc_num],
    'Av. Principal ' || (100+n) || ', Sector ' || suc_num,
    ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date
FROM base;

-- ---------------------------------------------------------------------
-- 2. proveedores_equipos (marcas industriales reales)
-- ---------------------------------------------------------------------
CREATE TABLE proveedores_equipos (
    id_proveedor      SERIAL PRIMARY KEY,
    nombre_proveedor  VARCHAR(60) NOT NULL,
    pais_origen       VARCHAR(40),
    contacto_email    VARCHAR(80),
    fecha_registro    DATE
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
),
base AS (
    SELECT n, 1+floor(random()*8)::int AS idx FROM seq
)
INSERT INTO proveedores_equipos (nombre_proveedor, pais_origen, contacto_email, fecha_registro)
SELECT
    (ARRAY['Snap-on','Bosch','Hunter Engineering','Launch Tech','Autel','Truper','Hofmann','OTC Tools'])[idx],
    (ARRAY['Estados Unidos','Alemania','Estados Unidos','China','China','Mexico','Alemania','Estados Unidos'])[idx],
    lower((ARRAY['snapon','bosch','hunter','launch','autel','truper','hofmann','otc'])[idx]) || '.contacto' || n || '@proveedores.com',
    ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date
FROM base;

-- ---------------------------------------------------------------------
-- 3. certificaciones_mecanicos (vincula mecanico <-> equipo habilitado)
-- ---------------------------------------------------------------------
CREATE TABLE certificaciones_mecanicos (
    id_certificacion           SERIAL PRIMARY KEY,
    id_mecanico                INT NOT NULL,
    nombre_equipo_certificado  VARCHAR(80),
    entidad_certificadora      VARCHAR(80),
    fecha_obtencion            DATE,
    fecha_vencimiento          DATE
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
),
base AS (
    SELECT
        n,
        1+floor(random()*3000)::int AS id_mec,
        ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date AS f_obt
    FROM seq
)
INSERT INTO certificaciones_mecanicos (id_mecanico, nombre_equipo_certificado, entidad_certificadora, fecha_obtencion, fecha_vencimiento)
SELECT
    id_mec,
    (ARRAY['Escaner Autel MaxiSys','Alineadora Hunter','Elevador Hidraulico Launch','Torno Mecanico Industrial','Balanceadora Hofmann'])[1+floor(random()*5)::int],
    (ARRAY['SECAP','Autel Academy','Hunter Training Center','Launch Institute'])[1+floor(random()*4)::int],
    f_obt,
    f_obt + INTERVAL '2 years'
FROM base;

-- ---------------------------------------------------------------------
-- 4. auditorias_maquinaria (evaluaciones externas de las maquinas)
-- ---------------------------------------------------------------------
CREATE TABLE auditorias_maquinaria (
    id_auditoria      SERIAL PRIMARY KEY,
    codigo_sucursal   VARCHAR(10),
    id_maquina        INT NOT NULL,
    fecha_auditoria   DATE,
    auditor_externo   VARCHAR(80),
    resultado         VARCHAR(30),
    observaciones     VARCHAR(150)
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
INSERT INTO auditorias_maquinaria (codigo_sucursal, id_maquina, fecha_auditoria, auditor_externo, resultado, observaciones)
SELECT
    'SUC-' || lpad((1+floor(random()*10))::int::text, 3, '0'),
    1+floor(random()*3000)::int,
    ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date,
    (ARRAY['Bureau Veritas','SGS Ecuador','TUV Rheinland','Cotecna'])[1+floor(random()*4)::int],
    (ARRAY['Aprobado','Aprobado con Observaciones','Rechazado'])[1+floor(random()*3)::int],
    'Auditoria externa de cumplimiento de seguridad industrial'
FROM seq;

-- ---------------------------------------------------------------------
-- 5. cronograma_calibracion (fechas programadas de calibracion)
-- ---------------------------------------------------------------------
CREATE TABLE cronograma_calibracion (
    id_calibracion       SERIAL PRIMARY KEY,
    id_maquina           INT NOT NULL,
    fecha_programada     DATE,
    fecha_realizada      DATE,
    tecnico_calibrador   VARCHAR(80),
    estado_calibracion   VARCHAR(30)
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
),
base AS (
    SELECT
        n,
        ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date AS f_prog,
        random() AS r
    FROM seq
)
INSERT INTO cronograma_calibracion (id_maquina, fecha_programada, fecha_realizada, tecnico_calibrador, estado_calibracion)
SELECT
    1+floor(random()*3000)::int,
    f_prog,
    CASE WHEN r < 0.8 THEN f_prog + (floor(random()*5))::int ELSE NULL END,
    (ARRAY['Ing. Paul Antamba','Ing. Carla Freire','Tec. Ivan Morales','Tec. Gabriela Suarez'])[1+floor(random()*4)::int],
    CASE WHEN r < 0.8 THEN 'Completada' WHEN r < 0.95 THEN 'Pendiente' ELSE 'Vencida' END
FROM base;

-- ---------------------------------------------------------------------
-- 6. incidentes_operativos (fallas graves por mal uso de equipos)
-- ---------------------------------------------------------------------
CREATE TABLE incidentes_operativos (
    id_incidente      SERIAL PRIMARY KEY,
    id_maquina        INT NOT NULL,
    id_mecanico       INT NOT NULL,
    codigo_sucursal   VARCHAR(10),
    fecha_incidente   DATE,
    tipo_incidente    VARCHAR(60),
    gravedad          VARCHAR(20),
    descripcion       VARCHAR(150)
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
INSERT INTO incidentes_operativos (id_maquina, id_mecanico, codigo_sucursal, fecha_incidente, tipo_incidente, gravedad, descripcion)
SELECT
    1+floor(random()*3000)::int,
    1+floor(random()*3000)::int,
    'SUC-' || lpad((1+floor(random()*10))::int::text, 3, '0'),
    ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date,
    (ARRAY['Uso Indebido de Equipo','Sobrecarga de Maquina','Falta de Mantenimiento Preventivo','Manipulacion sin Certificacion','Fallo por Desgaste no Reportado'])[1+floor(random()*5)::int],
    (ARRAY['Leve','Moderada','Grave','Critica'])[1+floor(random()*4)::int],
    'Incidente operativo registrado en bitacora de planta'
FROM seq;

-- ---------------------------------------------------------------------
-- 7. vida_util_equipos (TABLA METRICA CORRUPTA)
-- Error intencional: porcentaje_vida_util es VARCHAR con textos, numeros
-- y valores fuera de rango logico (150%, -10)
-- ---------------------------------------------------------------------
CREATE TABLE vida_util_equipos (
    id_registro            SERIAL PRIMARY KEY,
    id_maquina             INT NOT NULL,
    fecha_evaluacion       DATE,
    porcentaje_vida_util   VARCHAR(20),
    evaluado_por           VARCHAR(80)
);

WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
),
base AS (
    SELECT n, floor(random()*7)::int AS tipo FROM seq
)
INSERT INTO vida_util_equipos (id_maquina, fecha_evaluacion, porcentaje_vida_util, evaluado_por)
SELECT
    1+floor(random()*3000)::int,
    ('2024-01-01'::date + (floor(random()*1096) || ' days')::interval)::date,
    CASE tipo
        WHEN 0 THEN (floor(random()*100))::text || '%'
        WHEN 1 THEN '150%'
        WHEN 2 THEN '-10'
        WHEN 3 THEN 'En buen estado'
        WHEN 4 THEN 'Para descarte'
        WHEN 5 THEN (floor(random()*100))::text
        ELSE 'N/A'
    END,
    (ARRAY['Paul Antamba','Ing. Rosa Chavez','Tec. Marco Vinueza'])[1+floor(random()*3)::int]
FROM base;

-- ---------------------------------------------------------------------
-- Verificacion rapida de volumen (debe devolver 3000 en cada fila)
-- ---------------------------------------------------------------------
SELECT 'red_talleres' AS tabla, COUNT(*) AS filas FROM red_talleres
UNION ALL SELECT 'proveedores_equipos', COUNT(*) FROM proveedores_equipos
UNION ALL SELECT 'certificaciones_mecanicos', COUNT(*) FROM certificaciones_mecanicos
UNION ALL SELECT 'auditorias_maquinaria', COUNT(*) FROM auditorias_maquinaria
UNION ALL SELECT 'cronograma_calibracion', COUNT(*) FROM cronograma_calibracion
UNION ALL SELECT 'incidentes_operativos', COUNT(*) FROM incidentes_operativos
UNION ALL SELECT 'vida_util_equipos', COUNT(*) FROM vida_util_equipos;
