-- =====================================================================
-- BASE DE DATOS: datawarehouse (PostgreSQL 16) - contenedor "staging"
-- Staging Area: destino de las transformaciones de Pentaho (Spoon).
-- Solo estructura (tablas vacias); las llena el Job/Transformaciones ETL.
-- Fuentes: MySQL operaciones_taller, PostgreSQL gestion_activos,
--          Excel Compras_Repuestos_Taller_2024_2026.xlsx
-- =====================================================================

DROP TABLE IF EXISTS stg_compras_repuestos;
DROP TABLE IF EXISTS stg_items;
DROP TABLE IF EXISTS stg_proveedores_compras;
DROP TABLE IF EXISTS stg_vida_util;
DROP TABLE IF EXISTS stg_incidentes;
DROP TABLE IF EXISTS stg_calibracion;
DROP TABLE IF EXISTS stg_auditorias;
DROP TABLE IF EXISTS stg_certificaciones;
DROP TABLE IF EXISTS stg_proveedores;
DROP TABLE IF EXISTS dim_sucursal;
DROP TABLE IF EXISTS stg_sucursales;
DROP TABLE IF EXISTS stg_repuestos;
DROP TABLE IF EXISTS stg_mantenimiento;
DROP TABLE IF EXISTS stg_prestamos;
DROP TABLE IF EXISTS stg_herramientas;
DROP TABLE IF EXISTS stg_errores_uso;
DROP TABLE IF EXISTS stg_uso_maquinas;
DROP TABLE IF EXISTS stg_maquinaria;
DROP TABLE IF EXISTS stg_mecanicos;

-- ---------------------------------------------------------------------
-- Origen MySQL: operaciones_taller
-- ---------------------------------------------------------------------

-- 1. mecanicos_operarios -> stg_mecanicos
-- Se descartan cedula/telefono (dato personal, sin valor gerencial).
-- ciudad/provincia llegan ya normalizadas (Trim + Value Mapper en Spoon).
-- area_taller viene de un Lookup (Stream Lookup) contra el catalogo de
-- especialidades; fecha_carga/sistema_origen son trazabilidad ETL (Add
-- constants en la Transformacion Extract_MySQL_Mecanicos.ktr).
CREATE TABLE stg_mecanicos (
    id_mecanico     INT PRIMARY KEY,
    nombres         VARCHAR(60)  NOT NULL,
    apellidos       VARCHAR(60)  NOT NULL,
    ciudad          VARCHAR(40),
    provincia       VARCHAR(40),
    especialidad    VARCHAR(50),
    area_taller     VARCHAR(50),
    fecha_ingreso   DATE,
    fecha_carga     TIMESTAMP DEFAULT now(),
    sistema_origen  VARCHAR(50)
);

-- 2. maquinaria_pesada -> stg_maquinaria
-- Se descarta modelo (codigo interno sin valor analitico).
CREATE TABLE stg_maquinaria (
    id_maquina        INT PRIMARY KEY,
    nombre_maquina    VARCHAR(100) NOT NULL,
    marca             VARCHAR(50),
    codigo_sucursal   VARCHAR(10),
    estado_actual     VARCHAR(30),
    fecha_adquisicion DATE
);

-- 3. registro_uso_maquinas -> stg_uso_maquinas (tabla critica)
-- Se descarta observaciones (texto libre); horas_uso_validado ya paso
-- el Filter Rows (>= 0) en la Transformacion.
CREATE TABLE stg_uso_maquinas (
    id_registro          INT PRIMARY KEY,
    id_maquina           INT NOT NULL,
    id_mecanico          INT NOT NULL,
    fecha_hora_inicio    TIMESTAMP NOT NULL,
    fecha_hora_fin       TIMESTAMP NOT NULL,
    horas_uso_validado   NUMERIC(6,2) NOT NULL
);

-- Bitacora de calidad de datos: filas con horas negativas / fechas
-- invertidas que el Filter Rows saco del flujo principal (guia seccion 2d).
CREATE TABLE stg_errores_uso (
    id_registro        INT PRIMARY KEY,
    id_maquina         INT,
    id_mecanico        INT,
    fecha_hora_inicio  TIMESTAMP,
    fecha_hora_fin     TIMESTAMP,
    horas_uso_original NUMERIC(6,2),
    motivo_rechazo     VARCHAR(100)
);

-- 4. herramientas_prestamos -> stg_herramientas
-- Se descarta fecha_registro (alta de catalogo, no es hecho transaccional).
CREATE TABLE stg_herramientas (
    id_herramienta      INT PRIMARY KEY,
    nombre_herramienta  VARCHAR(80) NOT NULL,
    marca               VARCHAR(50),
    categoria           VARCHAR(50),
    estado_actual       VARCHAR(30)
);

-- 5. registro_prestamos -> stg_prestamos
-- Se descarta fecha_devolucion_estimada (ruido sin SLA definido).
CREATE TABLE stg_prestamos (
    id_prestamo            INT PRIMARY KEY,
    id_herramienta         INT NOT NULL,
    id_mecanico            INT NOT NULL,
    fecha_prestamo         DATE NOT NULL,
    fecha_devolucion_real  DATE,
    estado_prestamo        VARCHAR(30)
);

-- 6. mantenimiento_correctivo -> stg_mantenimiento
-- Se descarta descripcion (texto libre repetitivo).
CREATE TABLE stg_mantenimiento (
    id_mantenimiento     INT PRIMARY KEY,
    id_maquina           INT NOT NULL,
    fecha_mantenimiento  DATE NOT NULL,
    tipo_falla           VARCHAR(80),
    tecnico_responsable  VARCHAR(80),
    horas_inactividad    NUMERIC(6,2)
);

-- 7. repuestos_maquinaria -> stg_repuestos
-- Se descartan cantidad/costo_unitario (fuera de alcance: control de
-- tiempo de inactividad/desgaste, no costeo).
CREATE TABLE stg_repuestos (
    id_repuesto        INT PRIMARY KEY,
    id_mantenimiento   INT NOT NULL,
    nombre_repuesto    VARCHAR(80)
);

-- ---------------------------------------------------------------------
-- Origen PostgreSQL: gestion_activos
-- ---------------------------------------------------------------------

-- 1. red_talleres -> stg_sucursales
-- Se descartan direccion y nombre_reportado (sucio/duplicado).
CREATE TABLE stg_sucursales (
    id_registro       INT PRIMARY KEY,
    codigo_sucursal   VARCHAR(10) NOT NULL,
    ciudad            VARCHAR(40),
    fecha_registro    DATE
);

-- Dimension estatica de apoyo: nombre oficial limpio por sucursal
-- (evita depender del nombre sucio de origen para dashboards).
CREATE TABLE dim_sucursal (
    codigo_sucursal  VARCHAR(10) PRIMARY KEY,
    nombre_oficial   VARCHAR(60) NOT NULL
);

INSERT INTO dim_sucursal (codigo_sucursal, nombre_oficial) VALUES
    ('SUC-001', 'Taller Sur'),
    ('SUC-002', 'Taller Norte'),
    ('SUC-003', 'Taller Centro'),
    ('SUC-004', 'Taller Valle'),
    ('SUC-005', 'Taller Oriente'),
    ('SUC-006', 'Taller Sangolqui'),
    ('SUC-007', 'Taller El Bosque'),
    ('SUC-008', 'Taller La Carolina'),
    ('SUC-009', 'Taller Chillogallo'),
    ('SUC-010', 'Taller Cumbaya');

-- 2. proveedores_equipos -> stg_proveedores
-- Se descarta contacto_email (dato de contacto, no metrica de gestion).
CREATE TABLE stg_proveedores (
    id_proveedor      INT PRIMARY KEY,
    nombre_proveedor  VARCHAR(60) NOT NULL,
    pais_origen       VARCHAR(40),
    fecha_registro    DATE
);

-- 3. certificaciones_mecanicos -> stg_certificaciones
-- Se descarta entidad_certificadora (solo interesa si esta habilitado).
CREATE TABLE stg_certificaciones (
    id_certificacion           INT PRIMARY KEY,
    id_mecanico                INT NOT NULL,
    nombre_equipo_certificado  VARCHAR(80),
    fecha_obtencion            DATE,
    fecha_vencimiento          DATE
);

-- 4. auditorias_maquinaria -> stg_auditorias
-- Se descarta observaciones (texto libre; se usa resultado categorico).
CREATE TABLE stg_auditorias (
    id_auditoria      INT PRIMARY KEY,
    codigo_sucursal   VARCHAR(10),
    id_maquina        INT NOT NULL,
    fecha_auditoria   DATE,
    auditor_externo   VARCHAR(80),
    resultado         VARCHAR(30)
);

-- 5. cronograma_calibracion -> stg_calibracion (se conserva completa)
CREATE TABLE stg_calibracion (
    id_calibracion       INT PRIMARY KEY,
    id_maquina           INT NOT NULL,
    fecha_programada     DATE,
    fecha_realizada      DATE,
    tecnico_calibrador   VARCHAR(80),
    estado_calibracion   VARCHAR(30)
);

-- 6. incidentes_operativos -> stg_incidentes
-- Se descarta descripcion (texto libre; se usan tipo_incidente/gravedad).
CREATE TABLE stg_incidentes (
    id_incidente      INT PRIMARY KEY,
    id_maquina        INT NOT NULL,
    id_mecanico       INT NOT NULL,
    codigo_sucursal   VARCHAR(10),
    fecha_incidente   DATE,
    tipo_incidente    VARCHAR(60),
    gravedad          VARCHAR(20)
);

-- 7. vida_util_equipos -> stg_vida_util (metrica corrupta ya depurada)
-- Se descarta evaluado_por (metadato de auditoria, no dimension de analisis);
-- si aporta si esta bien homologado (Value Mapper), pero no se persiste.
-- porcentaje_vida_util llega numerico y limpio (Regex Evaluation valida el
-- formato en Extract_Postgres_VidaUtil.ktr); lo que no matchea el regex o cae
-- fuera de rango logico (>100 o <0), o cuyo id_maquina no existe en el
-- catalogo (Database Lookup contra MySQL maquinaria_pesada), se envia a
-- stg_auditoria_rechazos en vez de cargarse aqui.
-- nombre_maquina viene del Lookup; fecha_carga/sistema_origen son
-- trazabilidad ETL (Add constants).
CREATE TABLE stg_vida_util (
    id_registro           INT PRIMARY KEY,
    id_maquina            INT NOT NULL,
    nombre_maquina        VARCHAR(100),
    fecha_evaluacion      DATE,
    porcentaje_vida_util  INT,
    estado_textual        VARCHAR(30),
    dato_fuera_de_rango   BOOLEAN DEFAULT FALSE,
    fecha_carga           TIMESTAMP DEFAULT now(),
    sistema_origen        VARCHAR(50)
);

-- ---------------------------------------------------------------------
-- Origen Excel: Compras_Repuestos_Taller_2024_2026.xlsx
-- Fuente 3/3 (Excel Gerencial) - Compras de repuestos/herramientas/
-- maquinaria a proveedores externos. Reemplaza a la antigua fuente
-- Metas_Eficiencia (descontinuada).
-- ---------------------------------------------------------------------

-- 1. Cond_Comerciales_Proveedores -> stg_proveedores_compras
-- Se descartan contacto_compras/telefono_contacto/correo_compras (dato
-- de contacto, no metrica de gestion). No confundir con stg_proveedores
-- (origen PostgreSQL gestion_activos, otro catalogo de proveedores).
DROP TABLE IF EXISTS stg_proveedores_compras;
CREATE TABLE stg_proveedores_compras (
    codigo_proveedor        VARCHAR(10) PRIMARY KEY,
    proveedor                VARCHAR(80) NOT NULL,
    condicion_pago            VARCHAR(30),
    dias_entrega_promedio     INT,
    descuento_volumen_pct     NUMERIC(5,2)
);

-- 2. Catalogo_Precios_Items -> stg_items
-- Se descartan precio_lista_referencial_usd (referencial, ya viaja el
-- costo real en cada compra) y codigo_proveedor_preferente (no es
-- atributo descriptivo del item).
DROP TABLE IF EXISTS stg_items;
CREATE TABLE stg_items (
    codigo_item     VARCHAR(10) PRIMARY KEY,
    item            VARCHAR(100) NOT NULL,
    tipo_item       VARCHAR(30),
    categoria       VARCHAR(50),
    unidad_compra   VARCHAR(20)
);

-- 3. Compras_Repuestos_2024_2026 -> stg_compras_repuestos (tabla critica)
-- Se descartan orden_compra/factura_proveedor (documentales, sin valor
-- analitico), proveedor/tipo_item/item/categoria_item/unidad_compra
-- (atributos descriptivos que ya viven en las dimensiones, se resuelven
-- por JOIN), subtotal_bruto/valor_descuento (redundantes, se derivan de
-- costo_unitario_lista/descuento_pct/cantidad_comprada si se necesitan),
-- observacion (texto libre) y anio_aux/mes_aux (redundantes con
-- fecha_compra). estado_recepcion
-- ya llega normalizado (Trim + Value Mapper en Extract_Excel_Compras).
CREATE TABLE stg_compras_repuestos (
    id_compra               VARCHAR(10) PRIMARY KEY,
    fecha_compra             DATE NOT NULL,
    codigo_proveedor          VARCHAR(10) NOT NULL,
    codigo_item                VARCHAR(10) NOT NULL,
    codigo_sucursal            VARCHAR(10) NOT NULL,
    fecha_estimada_entrega     DATE,
    estado_recepcion           VARCHAR(20) NOT NULL,
    cantidad_comprada          INT NOT NULL,
    costo_unitario_lista       NUMERIC(10,2),
    descuento_pct              NUMERIC(6,4),
    costo_unitario_neto        NUMERIC(10,2),
    valor_neto                 NUMERIC(12,2)
);

-- ---------------------------------------------------------------------
-- Dimension derivada por ETL (patron: Select -> Sort rows -> Unique rows)
-- Categorias distintas extraidas de herramientas_prestamos.categoria.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS stg_categoria_herramienta;
CREATE TABLE stg_categoria_herramienta (
    categoria  VARCHAR(50) PRIMARY KEY
);

-- ---------------------------------------------------------------------
-- Auditoria generica de rechazos ETL (patron: Filter Rows -> rama FALSE)
-- Cualquier transformacion puede escribir aqui las filas que no pasaron
-- una validacion (ej. codigo_sucursal que no existe en dim_sucursal).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS stg_auditoria_rechazos;
CREATE TABLE stg_auditoria_rechazos (
    id_rechazo       SERIAL PRIMARY KEY,
    origen_dato      VARCHAR(50) NOT NULL,
    codigo_sucursal  VARCHAR(10),
    motivo_rechazo   VARCHAR(150) NOT NULL,
    fecha_rechazo    TIMESTAMP NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Verificacion rapida de estructura (debe listar las 16 tablas + dim_sucursal)
-- ---------------------------------------------------------------------
SELECT table_name FROM information_schema.tables
WHERE table_schema = 'public' ORDER BY table_name;
