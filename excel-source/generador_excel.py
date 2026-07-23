"""
Genera Metas_Eficiencia_2024_2026.xlsx - Fuente 3/3 (Excel Gerencial)

REGLA DE DISENO: esta fuente NO debe mezclarse ni duplicar atributos de
MySQL (operaciones_taller) ni PostgreSQL (gestion_activos). Solo contiene
informacion que NO existe en ninguna de las dos bases: metas/planificacion
gerencial y catalogos de RRHH/turnos que el taller nunca digitalizo.

La UNICA relacion con las otras fuentes es a traves de una llave
(codigo_sucursal), nunca copiando sus atributos descriptivos (nombre,
ciudad, zona). Esos datos se resuelven por JOIN en el modelo, no se
repiten aqui.

El libro tiene 4 hojas:
  1) Metas_2024_2026       -> metas mensuales de eficiencia por sucursal
                               (hecho de planificacion, 100% exclusivo del Excel)
  2) Catalogo_Responsables -> gerentes zonales (RRHH, exclusivo del Excel)
  3) Catalogo_Turnos       -> horarios de turno (exclusivo del Excel)
  4) Metadatos             -> ficha tecnica del reporte
"""

import random
from datetime import date

import pandas as pd
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

random.seed(42)

NUM_SUCURSALES = 10
CODIGOS_SUCURSAL = [f"SUC-{i:03d}" for i in range(1, NUM_SUCURSALES + 1)]
CODIGOS_TURNO = ["DIU", "NOC", "MIX"]
CODIGOS_RESPONSABLE = ["R001", "R002", "R003", "R004", "R005"]

RESPONSABLES = [
    ("R001", "Ing. Carlos Mejia", "Gerente Zonal", "0990020" + "01", "carlos.mejia@redtalleres.ec"),
    ("R002", "Ing. Daniela Ortiz", "Gerente Zonal", "0990020" + "02", "daniela.ortiz@redtalleres.ec"),
    ("R003", "Ing. Esteban Vaca", "Gerente Zonal", "0990020" + "03", "esteban.vaca@redtalleres.ec"),
    ("R004", "Ing. Fernanda Rios", "Gerente Zonal", "0990020" + "04", "fernanda.rios@redtalleres.ec"),
    ("R005", "Ing. Paul Antamba", "Gerente Zonal", "0990020" + "05", "paul.antamba@redtalleres.ec"),
]

TURNOS = [
    ("DIU", "Diurno", "07:00", "15:00", "Turno de operacion diurna del taller"),
    ("NOC", "Nocturno", "22:00", "06:00", "Turno de operacion nocturna del taller"),
    ("MIX", "Mixto", "07:00", "22:00", "Turno mixto de cobertura extendida"),
]

ESTADOS_META = ["VIGENTE", "VIGENTE", "VIGENTE", "EN_REVISION"]
OBSERVACIONES = ["", "", "", "Meta ajustada por temporada alta",
                  "Meta ajustada por mantenimiento programado", "Sin observaciones"]


def generar_metas() -> pd.DataFrame:
    filas = []
    id_meta = 0
    for anio in range(2024, 2027):
        for mes in range(1, 13):
            for codigo in CODIGOS_SUCURSAL:
                id_meta += 1
                meta_horas_operativas = random.randint(680, 720)
                limite_horas_muertas = random.randint(30, 50)
                meta_horas_netas = meta_horas_operativas - limite_horas_muertas
                eficiencia_objetivo_pct = round(meta_horas_netas / meta_horas_operativas, 4)
                filas.append({
                    "id_meta": id_meta,
                    "codigo_sucursal": codigo,
                    "mes_anio": date(anio, mes, 1).strftime("%Y-%m"),
                    "codigo_turno": random.choice(CODIGOS_TURNO),
                    "codigo_responsable": random.choice(CODIGOS_RESPONSABLE),
                    "meta_horas_operativas": meta_horas_operativas,
                    "limite_horas_muertas": limite_horas_muertas,
                    "meta_horas_netas": meta_horas_netas,
                    "eficiencia_objetivo_pct": eficiencia_objetivo_pct,
                    "meta_mantenimientos_preventivos": random.randint(2, 6),
                    "meta_calibraciones_programadas": random.randint(3, 8),
                    "meta_certificaciones_vigentes": random.randint(5, 15),
                    "estado_meta": random.choice(ESTADOS_META),
                    "fecha_actualizacion_meta": date(anio, mes, random.randint(1, 28)),
                    "observaciones_meta": random.choice(OBSERVACIONES),
                })
    return pd.DataFrame(filas)


def generar_catalogo_responsables() -> pd.DataFrame:
    return pd.DataFrame(RESPONSABLES, columns=[
        "codigo_responsable", "responsable", "cargo", "telefono", "correo",
    ])


def generar_catalogo_turnos() -> pd.DataFrame:
    return pd.DataFrame(TURNOS, columns=[
        "codigo_turno", "turno", "hora_inicio", "hora_fin", "descripcion",
    ])


def generar_metadatos() -> pd.DataFrame:
    return pd.DataFrame([{
        "reporte": "Metas de Eficiencia Operativa - Red de Talleres",
        "fecha_generacion": date.today().isoformat(),
        "periodo_cubierto": "Enero 2024 - Diciembre 2026",
        "responsable_general": "Gerencia de Operaciones",
        "fuente": "Planificacion anual de eficiencia (archivo Excel gerencial, "
                  "independiente de MySQL y PostgreSQL)",
        "nota_integracion": "codigo_sucursal es la unica llave de relacion con "
                             "PostgreSQL (dim_sucursal). codigo_turno y "
                             "codigo_responsable son catalogos exclusivos de "
                             "esta fuente, sin equivalente en ninguna base de datos.",
    }])


def aplicar_formato(writer: pd.ExcelWriter, hoja: str, df: pd.DataFrame) -> None:
    ws = writer.sheets[hoja]
    header_fill = PatternFill(start_color="1F4E78", end_color="1F4E78", fill_type="solid")
    header_font = Font(color="FFFFFF", bold=True)
    for col_idx, columna in enumerate(df.columns, start=1):
        celda = ws.cell(row=1, column=col_idx)
        celda.fill = header_fill
        celda.font = header_font
        celda.alignment = Alignment(horizontal="center", vertical="center")
        ancho = max(len(str(columna)), df[columna].astype(str).map(len).max() if len(df) else 0) + 4
        ws.column_dimensions[get_column_letter(col_idx)].width = min(ancho, 45)
    ws.freeze_panes = "A2"


def main() -> None:
    df_metas = generar_metas()
    df_responsables = generar_catalogo_responsables()
    df_turnos = generar_catalogo_turnos()
    df_metadatos = generar_metadatos()

    nombre_archivo = "Metas_Eficiencia_2024_2026.xlsx"
    with pd.ExcelWriter(nombre_archivo, engine="openpyxl") as writer:
        df_metas.to_excel(writer, index=False, sheet_name="Metas_2024_2026")
        df_responsables.to_excel(writer, index=False, sheet_name="Catalogo_Responsables")
        df_turnos.to_excel(writer, index=False, sheet_name="Catalogo_Turnos")
        df_metadatos.to_excel(writer, index=False, sheet_name="Metadatos")

        aplicar_formato(writer, "Metas_2024_2026", df_metas)
        aplicar_formato(writer, "Catalogo_Responsables", df_responsables)
        aplicar_formato(writer, "Catalogo_Turnos", df_turnos)
        aplicar_formato(writer, "Metadatos", df_metadatos)

    print(f"Archivo generado: {nombre_archivo}")
    print(f"Hoja Metas_2024_2026: {len(df_metas)} filas, {len(df_metas.columns)} columnas")
    print(f"Hoja Catalogo_Responsables: {len(df_responsables)} filas, {len(df_responsables.columns)} columnas")
    print(f"Hoja Catalogo_Turnos: {len(df_turnos)} filas, {len(df_turnos.columns)} columnas")
    print(f"Hoja Metadatos: {len(df_metadatos)} filas, {len(df_metadatos.columns)} columnas")


if __name__ == "__main__":
    main()
