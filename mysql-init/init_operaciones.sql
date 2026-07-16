-- =====================================================================
-- BASE DE DATOS: operaciones_taller (MySQL 8.0)
-- Fuente OLTP 1/3 - Control operativo de maquinaria y herramientas
-- Generacion masiva via WITH RECURSIVE (3000 filas x 7 tablas = 21000)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS operaciones_taller;
USE operaciones_taller;

SET SESSION cte_max_recursion_depth = 10000;

-- Usuario de conexion simplificado para Pentaho/Spoon (acceso total, solo demo academica)
CREATE USER IF NOT EXISTS 'admin'@'%' IDENTIFIED WITH mysql_native_password BY 'admin123';
GRANT ALL PRIVILEGES ON *.* TO 'admin'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;

-- ---------------------------------------------------------------------
-- 1. mecanicos_operarios
-- Error intencional: viola 2FN/3FN (ciudad/provincia repetidas y sucias)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS repuestos_maquinaria;
DROP TABLE IF EXISTS mantenimiento_correctivo;
DROP TABLE IF EXISTS registro_prestamos;
DROP TABLE IF EXISTS herramientas_prestamos;
DROP TABLE IF EXISTS registro_uso_maquinas;
DROP TABLE IF EXISTS maquinaria_pesada;
DROP TABLE IF EXISTS mecanicos_operarios;

CREATE TABLE mecanicos_operarios (
    id_mecanico     INT AUTO_INCREMENT PRIMARY KEY,
    nombres         VARCHAR(60)  NOT NULL,
    apellidos       VARCHAR(60)  NOT NULL,
    cedula          VARCHAR(10)  NOT NULL,
    ciudad          VARCHAR(40),
    provincia       VARCHAR(40),
    telefono        VARCHAR(15),
    especialidad    VARCHAR(50),
    fecha_ingreso   DATE
) ENGINE=InnoDB;

INSERT INTO mecanicos_operarios (nombres, apellidos, cedula, ciudad, provincia, telefono, especialidad, fecha_ingreso)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    CASE WHEN n = 1 THEN 'Paul'
         ELSE ELT(1+FLOOR(RAND()*12), 'Maria','Carlos','Ana','Luis','Jorge','Diana','Fernando','Lucia','Andres','Patricio','Veronica','Santiago')
    END AS nombres,
    CASE WHEN n = 1 THEN 'Antamba'
         ELSE ELT(1+FLOOR(RAND()*12), 'Antamba','Perez','Gomez','Lopez','Ramirez','Torres','Vaca','Chiluisa','Salazar','Naranjo','Quishpe','Cevallos')
    END AS apellidos,
    LPAD(FLOOR(1000000000 + RAND()*899999999), 10, '0') AS cedula,
    ELT(1+FLOOR(RAND()*9), 'Quito','QUITO','quito ','Ambato','AMBATO','ambato ','Latacunga','LATACUNGA','latacunga ') AS ciudad,
    ELT(1+FLOOR(RAND()*9), 'Pichincha','PICHINCHA','pichincha ','Tungurahua','TUNGURAHUA','tungurahua ','Cotopaxi','COTOPAXI','cotopaxi ') AS provincia,
    CONCAT('09', LPAD(FLOOR(RAND()*99999999), 8, '0')) AS telefono,
    ELT(1+FLOOR(RAND()*6), 'Mecanica General','Electricidad Automotriz','Enderezada y Pintura','Diagnostico Electronico','Suspension y Frenos','Motor y Transmision') AS especialidad,
    DATE_ADD('2015-01-01', INTERVAL FLOOR(RAND()*3650) DAY) AS fecha_ingreso
FROM seq;

-- ---------------------------------------------------------------------
-- 2. maquinaria_pesada (catalogo de equipos reales del taller)
-- ---------------------------------------------------------------------
CREATE TABLE maquinaria_pesada (
    id_maquina        INT AUTO_INCREMENT PRIMARY KEY,
    nombre_maquina    VARCHAR(100) NOT NULL,
    marca             VARCHAR(50),
    modelo            VARCHAR(50),
    ubicacion_taller  VARCHAR(50),
    estado_actual     VARCHAR(30),
    fecha_adquisicion DATE
) ENGINE=InnoDB;

INSERT INTO maquinaria_pesada (nombre_maquina, marca, modelo, ubicacion_taller, estado_actual, fecha_adquisicion)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    ELT(idx+1, 'Elevador Hidraulico Launch','Escaner Automotriz Autel MaxiSys','Torno Mecanico Industrial',
               'Alineadora Hunter','Balanceadora Hofmann','Compresor Industrial Schulz',
               'Prensa Hidraulica OTC','Gata de Piso Neumatica Truper') AS nombre_maquina,
    ELT(idx+1, 'Launch','Autel','Genérica','Hunter','Hofmann','Schulz','OTC','Truper') AS marca,
    CONCAT('MOD-', LPAD(FLOOR(RAND()*9999), 4, '0')) AS modelo,
    CONCAT('SUC-', LPAD(1+FLOOR(RAND()*10), 3, '0')) AS ubicacion_taller,
    ELT(1+FLOOR(RAND()*4), 'Operativa','En Mantenimiento','Fuera de Servicio','Standby') AS estado_actual,
    DATE_ADD('2018-01-01', INTERVAL FLOOR(RAND()*2800) DAY) AS fecha_adquisicion
FROM (
    SELECT n, FLOOR(RAND()*8) AS idx FROM seq
) t;

-- ---------------------------------------------------------------------
-- 3. registro_uso_maquinas (TABLA CRITICA TRANSACCIONAL)
-- Error intencional: ~5% de filas con horas negativas y fecha_fin < fecha_inicio
-- ---------------------------------------------------------------------
CREATE TABLE registro_uso_maquinas (
    id_registro        INT AUTO_INCREMENT PRIMARY KEY,
    id_maquina         INT NOT NULL,
    id_mecanico        INT NOT NULL,
    fecha_hora_inicio  DATETIME NOT NULL,
    fecha_hora_fin     DATETIME NOT NULL,
    horas_uso          DECIMAL(6,2),
    observaciones      VARCHAR(100),
    FOREIGN KEY (id_maquina) REFERENCES maquinaria_pesada(id_maquina),
    FOREIGN KEY (id_mecanico) REFERENCES mecanicos_operarios(id_mecanico)
) ENGINE=InnoDB;

INSERT INTO registro_uso_maquinas (id_maquina, id_mecanico, fecha_hora_inicio, fecha_hora_fin, horas_uso, observaciones)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    1+FLOOR(RAND()*3000) AS id_maquina,
    1+FLOOR(RAND()*3000) AS id_mecanico,
    inicio AS fecha_hora_inicio,
    CASE WHEN err = 1 THEN DATE_SUB(inicio, INTERVAL (1+FLOOR(RAND()*4)) HOUR)
         ELSE DATE_ADD(inicio, INTERVAL (1+FLOOR(RAND()*8)) HOUR)
    END AS fecha_hora_fin,
    CASE WHEN err = 1 THEN -1 * (1+FLOOR(RAND()*4))
         ELSE (1+FLOOR(RAND()*8))
    END AS horas_uso,
    CASE WHEN err = 1 THEN 'ERROR: tiempo de uso negativo detectado' ELSE 'Uso normal registrado' END AS observaciones
FROM (
    SELECT
        n,
        DATE_ADD('2024-01-01', INTERVAL FLOOR(RAND()*1096) DAY) + INTERVAL FLOOR(RAND()*23) HOUR AS inicio,
        CASE WHEN n % 20 = 0 THEN 1 ELSE 0 END AS err
    FROM seq
) t;

-- ---------------------------------------------------------------------
-- 4. herramientas_prestamos (catalogo real de herramientas)
-- ---------------------------------------------------------------------
CREATE TABLE herramientas_prestamos (
    id_herramienta      INT AUTO_INCREMENT PRIMARY KEY,
    nombre_herramienta  VARCHAR(80) NOT NULL,
    marca               VARCHAR(50),
    categoria           VARCHAR(50),
    estado_actual       VARCHAR(30),
    fecha_registro      DATE
) ENGINE=InnoDB;

INSERT INTO herramientas_prestamos (nombre_herramienta, marca, categoria, estado_actual, fecha_registro)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    ELT(idx+1, 'Torquimetro','Llave de Impacto','Juego de Dados','Gata Hidraulica',
               'Multimetro','Extractor de Rodamientos','Compresor de Aire Portatil','Juego de Llaves Allen') AS nombre_herramienta,
    ELT(idx+1, 'Truper','DeWalt','Stanley','OTC','Fluke','Truper','Craftsman','Bosch') AS marca,
    ELT(1+FLOOR(RAND()*4), 'Herramienta Manual','Herramienta Neumatica','Instrumento de Medicion','Equipo Portatil') AS categoria,
    ELT(1+FLOOR(RAND()*3), 'Disponible','Prestada','En Reparacion') AS estado_actual,
    DATE_ADD('2019-01-01', INTERVAL FLOOR(RAND()*2500) DAY) AS fecha_registro
FROM (
    SELECT n, FLOOR(RAND()*8) AS idx FROM seq
) t;

-- ---------------------------------------------------------------------
-- 5. registro_prestamos (log de prestamo de herramientas)
-- ---------------------------------------------------------------------
CREATE TABLE registro_prestamos (
    id_prestamo               INT AUTO_INCREMENT PRIMARY KEY,
    id_herramienta             INT NOT NULL,
    id_mecanico                INT NOT NULL,
    fecha_prestamo             DATE NOT NULL,
    fecha_devolucion_estimada  DATE,
    fecha_devolucion_real      DATE,
    estado_prestamo            VARCHAR(30),
    FOREIGN KEY (id_herramienta) REFERENCES herramientas_prestamos(id_herramienta),
    FOREIGN KEY (id_mecanico) REFERENCES mecanicos_operarios(id_mecanico)
) ENGINE=InnoDB;

INSERT INTO registro_prestamos (id_herramienta, id_mecanico, fecha_prestamo, fecha_devolucion_estimada, fecha_devolucion_real, estado_prestamo)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    1+FLOOR(RAND()*3000) AS id_herramienta,
    1+FLOOR(RAND()*3000) AS id_mecanico,
    prestamo AS fecha_prestamo,
    DATE_ADD(prestamo, INTERVAL (1+FLOOR(RAND()*7)) DAY) AS fecha_devolucion_estimada,
    CASE WHEN devuelto = 1 THEN DATE_ADD(prestamo, INTERVAL (1+FLOOR(RAND()*10)) DAY) ELSE NULL END AS fecha_devolucion_real,
    CASE WHEN devuelto = 1 THEN 'Devuelto' ELSE 'Pendiente' END AS estado_prestamo
FROM (
    SELECT
        n,
        DATE_ADD('2024-01-01', INTERVAL FLOOR(RAND()*1096) DAY) AS prestamo,
        CASE WHEN RAND() < 0.85 THEN 1 ELSE 0 END AS devuelto
    FROM seq
) t;

-- ---------------------------------------------------------------------
-- 6. mantenimiento_correctivo (arreglos a maquinas del taller)
-- ---------------------------------------------------------------------
CREATE TABLE mantenimiento_correctivo (
    id_mantenimiento     INT AUTO_INCREMENT PRIMARY KEY,
    id_maquina           INT NOT NULL,
    fecha_mantenimiento  DATE NOT NULL,
    tipo_falla           VARCHAR(80),
    tecnico_responsable  VARCHAR(80),
    horas_inactividad    DECIMAL(6,2),
    descripcion          VARCHAR(150),
    FOREIGN KEY (id_maquina) REFERENCES maquinaria_pesada(id_maquina)
) ENGINE=InnoDB;

INSERT INTO mantenimiento_correctivo (id_maquina, fecha_mantenimiento, tipo_falla, tecnico_responsable, horas_inactividad, descripcion)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    1+FLOOR(RAND()*3000) AS id_maquina,
    DATE_ADD('2024-01-01', INTERVAL FLOOR(RAND()*1096) DAY) AS fecha_mantenimiento,
    ELT(1+FLOOR(RAND()*6), 'Falla Electrica','Falla Hidraulica','Desgaste de Piezas','Falla de Sensor','Sobrecalentamiento','Falla Mecanica') AS tipo_falla,
    ELT(1+FLOOR(RAND()*5), 'Paul Antamba','Ing. Roberto Salinas','Ing. Monica Reyes','Tec. Diego Paredes','Tec. Sandra Molina') AS tecnico_responsable,
    ROUND(1+RAND()*47, 2) AS horas_inactividad,
    'Mantenimiento correctivo registrado por incidencia operativa' AS descripcion
FROM seq;

-- ---------------------------------------------------------------------
-- 7. repuestos_maquinaria (repuestos gastados en arreglar maquinas, NO autos)
-- ---------------------------------------------------------------------
CREATE TABLE repuestos_maquinaria (
    id_repuesto        INT AUTO_INCREMENT PRIMARY KEY,
    id_mantenimiento   INT NOT NULL,
    nombre_repuesto    VARCHAR(80),
    cantidad           INT,
    costo_unitario     DECIMAL(8,2),
    FOREIGN KEY (id_mantenimiento) REFERENCES mantenimiento_correctivo(id_mantenimiento)
) ENGINE=InnoDB;

INSERT INTO repuestos_maquinaria (id_mantenimiento, nombre_repuesto, cantidad, costo_unitario)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 3000
)
SELECT
    1+FLOOR(RAND()*3000) AS id_mantenimiento,
    ELT(1+FLOOR(RAND()*7), 'Manguera Hidraulica','Sello Retenedor','Rodamiento Industrial','Fusible de Potencia',
                            'Correa de Transmision','Filtro de Aceite Industrial','Sensor de Presion') AS nombre_repuesto,
    1+FLOOR(RAND()*5) AS cantidad,
    ROUND(2+RAND()*198, 2) AS costo_unitario
FROM seq;

-- ---------------------------------------------------------------------
-- Verificacion rapida de volumen (debe devolver 3000 en cada fila)
-- ---------------------------------------------------------------------
SELECT 'mecanicos_operarios' AS tabla, COUNT(*) AS filas FROM mecanicos_operarios
UNION ALL SELECT 'maquinaria_pesada', COUNT(*) FROM maquinaria_pesada
UNION ALL SELECT 'registro_uso_maquinas', COUNT(*) FROM registro_uso_maquinas
UNION ALL SELECT 'herramientas_prestamos', COUNT(*) FROM herramientas_prestamos
UNION ALL SELECT 'registro_prestamos', COUNT(*) FROM registro_prestamos
UNION ALL SELECT 'mantenimiento_correctivo', COUNT(*) FROM mantenimiento_correctivo
UNION ALL SELECT 'repuestos_maquinaria', COUNT(*) FROM repuestos_maquinaria;
