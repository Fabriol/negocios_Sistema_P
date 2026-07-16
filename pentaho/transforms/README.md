# Transformaciones (.ktr)

Guarda aqui los `.ktr` que crees en Spoon. Nombres sugeridos (ver
`docs/guia_pentaho_staging.md`, seccion 3):

- `Extract_MySQL_Operaciones.ktr` — Table Input (x7, `operaciones_taller`) -> Select Values -> Value Mapper/Regex -> Filter Rows -> Table Output (`stg_*` en `staging`)
- `Extract_Postgres_Gestion.ktr` — Table Input (x7, `gestion_activos`) -> Select Values -> Value Mapper/Regex -> Filter Rows -> Table Output (`stg_*` en `staging`)
- `Extract_Excel_Metas.ktr` — Microsoft Excel Input (`excel-source/Metas_Eficiencia.xlsx`) -> Select Values -> Table Output (`stg_metas_eficiencia`)
