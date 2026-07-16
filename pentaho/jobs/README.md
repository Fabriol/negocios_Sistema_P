# Jobs (.kjb)

Guarda aqui el `.kjb` que orquesta las transformaciones de `pentaho/transforms/`.

`jCompras_Stage.kjb` (o el nombre que uses) debe encadenar, cada salto en
condicion **"Este resultado es exitoso"**:

```
[Start] -> [Extract_MySQL_Operaciones.ktr] -> [Extract_Postgres_Gestion.ktr]
        -> [Extract_Excel_Metas.ktr] -> [Success]
```

Detalle completo en `docs/guia_pentaho_staging.md`, seccion 3.
