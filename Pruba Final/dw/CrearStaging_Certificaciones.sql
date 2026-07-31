

DROP TABLE IF EXISTS stg_pf_certificaciones;
CREATE TABLE stg_pf_certificaciones (
    id_certificacion            INT PRIMARY KEY,
    id_mecanico                 INT NOT NULL,
    nombre_equipo_certificado   VARCHAR(80),
    entidad_certificadora       VARCHAR(80),
    fecha_obtencion              DATE NOT NULL,
    fecha_vencimiento             DATE NOT NULL
);

DROP TABLE IF EXISTS pf_auditoria_incidencias;
CREATE TABLE pf_auditoria_incidencias (
    id_incidencia                SERIAL PRIMARY KEY,
    id_certificacion             INT NOT NULL,
    id_mecanico                  INT NOT NULL,
    nombre_equipo_certificado    VARCHAR(80),
    entidad_certificadora        VARCHAR(80),
    fecha_obtencion               DATE,
    fecha_vencimiento              DATE,
    motivo_incidencia             VARCHAR(150) NOT NULL,
    fecha_deteccion                TIMESTAMP NOT NULL DEFAULT now()
);
