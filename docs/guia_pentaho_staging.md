# Guia rapida - Staging Area en Pentaho Data Integration (Spoon)

Contexto: 3 fuentes (MySQL `operaciones_taller`, PostgreSQL `gestion_activos`,
Excel `Metas_Eficiencia.xlsx`). El profesor pidio traer solo lo que aporta
valor gerencial al Staging, no todos los atributos de origen, y coordinar
todo con un **Job (.kjb)** que orqueste las **Transformaciones (.ktr)**.

## 1. Columnas a OMITIR en el Select Values (por tabla)

### MySQL - operaciones_taller

| Tabla | Columnas a descartar | Motivo |
|---|---|---|
| `mecanicos_operarios` | `cedula`, `telefono` | Dato de identificacion personal, no aporta a metricas de uso/desgaste |
| `maquinaria_pesada` | `modelo` | Codigo interno sin valor analitico (la marca y el tipo ya narran el activo) |
| `registro_uso_maquinas` | `observaciones` | Texto libre; el error se detecta mejor con una regla numerica (`horas_uso < 0`) que con el string |
| `herramientas_prestamos` | `fecha_registro` | Alta de catalogo, no es un hecho transaccional relevante para KPIs de uso |
| `registro_prestamos` | `fecha_devolucion_estimada` | Mantener solo la fecha real de devolucion para calcular atraso; la estimada es ruido si no se cruza contra un SLA |
| `mantenimiento_correctivo` | `descripcion` | Texto libre repetitivo, sin valor de agregacion |
| `repuestos_maquinaria` | `costo_unitario`, `cantidad` | Fuera del alcance del proyecto (control de tiempo de inactividad/desgaste, no costeo); dejarlas fuera evita reabrir el debate de "esto ya es venta/costo" |

### PostgreSQL - gestion_activos

| Tabla | Columnas a descartar | Motivo |
|---|---|---|
| `red_talleres` | `direccion` | Nivel de detalle de calle no aporta al analisis por sucursal; con `codigo_sucursal` + `ciudad` alcanza |
| `proveedores_equipos` | `contacto_email` | Dato de contacto, no metrica de gestion |
| `certificaciones_mecanicos` | `entidad_certificadora` | Solo interesa si el mecanico esta habilitado o no para el equipo, no quien certifico |
| `auditorias_maquinaria` | `observaciones` | Texto libre; usar `resultado` (categorico) para el Staging |
| `incidentes_operativos` | `descripcion` | Texto libre; usar `tipo_incidente` + `gravedad` (ya categoricos) |
| `vida_util_equipos` | `evaluado_por` | No es una dimension de analisis, es metadato de auditoria |

Regla general para el Select Values: si la columna es texto libre (VARCHAR
descriptivo sin categorias fijas) o dato de contacto/identificacion
personal, se descarta. Si es fecha, codigo, categoria o metrica numerica,
se queda.

## 2. Estrategia de depuracion antes del Staging

### a) Ciudad / Provincia sucias (`Quito`, `QUITO`, `quito `)
En la Transformacion de `mecanicos_operarios`:
1. **Select Values** (modo *Meta-data*) -> aplicar `Trim type = both` sobre `ciudad` y `provincia`.
2. **Uppercase/Lowercase** step o funcion en **Calculator** -> normalizar a un solo caso (ej. Proper Case).
3. **Value Mapper** -> diccionario final: `QUITO/quito/Quito -> Quito`, idem para provincia. Esto resuelve en un solo paso la variante de mayusculas/espacios sin escribir codigo.

### b) `red_talleres` con nombres duplicados conceptualmente
1. Ignorar `nombre_reportado` para el Staging (no se selecciona).
2. Usar `codigo_sucursal` como identificador oficial (es el campo limpio, formato `SUC-00X`).
3. Si se requiere un nombre "bonito" para dashboards, crear una tabla de dimension estatica `dim_sucursal` en el propio Staging con la relacion 1 a 1 `codigo_sucursal -> nombre_oficial`, en vez de confiar en el dato sucio de origen.

### c) `vida_util_equipos.porcentaje_vida_util` (VARCHAR corrupto)
1. **Regex Evaluation** -> step booleano que valida si el string matchea `^\d{1,3}%?$`.
2. **Value Mapper / Filter Rows** -> separar el flujo en dos:
   - Filas validas: extraer el numero con **Replace in string** (quitar el `%`), castear a entero con **Select Values (Meta-data change)**.
   - Filas invalidas (`En buen estado`, `Para descarte`, `N/A`) -> mapear a un codigo categorico (ej. `-1` = "no aplica valor numerico") y conservar el texto original en una columna secundaria `estado_textual` para no perder informacion.
3. **Filter Rows / Value Mapper adicional** -> para valores numericos fuera de rango logico (`150`, `-10`), aplicar un tope: si `valor > 100` o `valor < 0`, marcar como `NULL` + flag `dato_fuera_de_rango = true`, en vez de descartarlo silenciosamente (para poder auditarlo en el Staging).

### d) `registro_uso_maquinas` con horas negativas / fechas invertidas
1. **Calculator** -> recalcular `horas_uso_validado = DATEDIFF(fecha_hora_fin, fecha_hora_inicio, hours)`.
2. **Filter Rows** -> dividir el flujo:
   - `horas_uso_validado >= 0` sigue hacia el Staging.
   - `horas_uso_validado < 0` se envia a una salida secundaria (**Text File Output** o tabla `stg_errores_uso`) como bitacora de calidad de datos, tal como pediria un profesor que evalua tu proceso de depuracion.

## 3. Orquestacion con un Job (.kjb)

```
[Start]
   |
   v
[Transformacion 1: Extract_MySQL_Operaciones.ktr]
   (Table Input x7 -> Select Values -> Value Mapper/Regex -> Filter Rows)
   |
   v
[Transformacion 2: Extract_Postgres_Gestion.ktr]
   (Table Input x7 -> Select Values -> Value Mapper/Regex -> Filter Rows)
   |
   v
[Transformacion 3: Extract_Excel_Metas.ktr]
   (Microsoft Excel Input -> Select Values)
   |
   v
[Transformacion 4: Load_Staging.ktr]
   (Table Output hacia stg_mecanicos, stg_maquinaria, stg_uso_maquinas,
    stg_herramientas, stg_prestamos, stg_mantenimiento, stg_repuestos,
    stg_sucursales, stg_proveedores, stg_certificaciones, stg_auditorias,
    stg_calibracion, stg_incidentes, stg_vida_util, stg_metas_eficiencia)
   |
   v
[Success]
```

Cada hop entre transformaciones debe configurarse con la condicion
**"Este resultado es exitoso"** para que el Job se detenga y reporte error
si alguna extraccion falla (por ejemplo, si Pentaho no puede conectarse a
`db_operaciones` o `db_gestion`).

## 4. Conexiones JDBC de referencia (segun docker-compose.yml)

- **MySQL**: host `localhost`, puerto `3308` (remapeado; el 3306 nativo del
  host ya estaba ocupado y el 3307 lo ocupa el contenedor "ventas" de otro
  proyecto en esta misma maquina), base `operaciones_taller`, usuario
  **`admin`** / **`admin123`** (acceso total, creado en
  `init_operaciones.sql` para simplificar la conexion desde Spoon). Tambien
  existen `root` / `root_pass_2024` y `etl_user` / `etl_pass_2024`.
- **PostgreSQL**: host `localhost`, puerto `5434` (remapeado; el 5432 lo
  ocupa el contenedor "gestion" de otro proyecto en esta misma maquina),
  base `gestion_activos`, usuario **`admin`** / **`admin123`** (rol
  SUPERUSER creado en `init_gestion.sql`). Tambien existe `postgres` /
  `postgres_pass_2024`.
- **Excel**: archivo `excel-source/Metas_Eficiencia.xlsx`, hojas
  `Metas_Eficiencia`, `Catalogo_Sucursales` y `Metadatos`, generado con
  `python generador_excel.py`.
- **Staging (destino)**: contenedor `staging_taller`, host `localhost`,
  puerto `5451` (el 5432 lo ocupa `db_gestion` y el 5450 ya lo usa el
  proyecto `BI_Farmacias` en esta misma maquina), base `datawarehouse`,
  usuario `admin` / `admin123`. Estructura creada
  automaticamente por `datawarehouse-init/01_staging.sql` (tablas `stg_*`
  vacias — las llena el Job de Spoon). En el **Table Output** de cada
  Transformacion, esta es la conexion de destino.

Ambas conexiones de origen fueron probadas end-to-end desde el host (no
solo desde dentro del contenedor) con el usuario `admin` antes de entregar
esta guia.

## 5. Fase 2 — Data Warehouse (posterior al Staging)

El modelo estrella final (hechos + dimensiones) vive en el **mismo**
contenedor `staging`, en el schema `dw` (separado de `public`, donde
quedan las tablas `stg_*`). Se crea a mano una vez cargado el Staging:

```
psql -h localhost -p 5451 -U admin -d datawarehouse -f dw/CrearModelo.sql
```

o ejecutando el contenido de `dw/CrearModelo.sql` desde Adminer
(`localhost:8091`, sistema PostgreSQL, servidor `staging_taller`). Los `.kjb`/`.ktr`
que muevan datos de `stg_*` hacia `dw.fact_*`/`dw.dim_*` van en
`pentaho/jobs/` y `pentaho/transforms/` (ver README de cada carpeta).
