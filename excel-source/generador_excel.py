"""
Genera Metas_Eficiencia.xlsx - Fuente 3/3 (Excel Gerencial)
Planificacion anual de eficiencia operativa por sucursal (NO ventas,
NO facturacion, NO metas comerciales). Los codigos de sucursal coinciden
exactamente con 'SUC-00X' generados en PostgreSQL (red_talleres.codigo_sucursal)
para permitir el JOIN en el Staging Area.

El libro incluye 3 hojas para simular un archivo gerencial real:
  1) Metas_Eficiencia      -> metas mensuales de eficiencia por sucursal
  2) Catalogo_Sucursales   -> nombres/zonas reportados por Gerencia
                              (con su propia inconsistencia de nombre,
                              distinta a la de PostgreSQL, a proposito)
  3) Metadatos             -> ficha tecnica del reporte
"""

import random
from datetime import date

import pandas as pd
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

random.seed(42)

NUM_SUCURSALES = 10
CODIGOS_SUCURSAL = [f"SUC-{i:03d}" for i in range(1, NUM_SUCURSALES + 1)]

NOMBRES_BASE = ['Sur', 'Norte', 'Centro', 'Valle', 'Oriente', 'Sangolqui',
                'El Bosque', 'La Carolina', 'Chillogallo', 'Cumbaya']
ZONAS = ['Zona 1', 'Zona 1', 'Zona 2', 'Zona 2', 'Zona 3',
         'Zona 3', 'Zona 1', 'Zona 2', 'Zona 3', 'Zona 1']
CIUDADES = ['Quito', 'Quito', 'Ambato', 'Latacunga', 'Quito',
            'Quito', 'Quito', 'Quito', 'Quito', 'Quito']

GERENTES = ['Ing. Paul Antamba', 'Ing. Fernanda Rios', 'Ing. Carlos Mejia',
            'Ing. Daniela Ortiz', 'Ing. Esteban Vaca']
TURNOS = ['Diurno', 'Nocturno', 'Mixto', 'diurno ', 'MIXTO']
OBSERVACIONES = ['', '', '', 'Meta ajustada por temporada alta',
                  'Meta ajustada por mantenimiento programado', 'Sin observaciones']
MESES_ES = ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
            'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre']


def generar_metas_eficiencia() -> pd.DataFrame:
    filas = []
    for anio in range(2024, 2027):
        for mes in range(1, 13):
            for codigo in CODIGOS_SUCURSAL:
                filas.append({
                    "codigo_sucursal": codigo,
                    "anio": anio,
                    "mes_numero": mes,
                    "mes_nombre": MESES_ES[mes - 1],
                    "mes_anio": date(anio, mes, 1).strftime("%Y-%m"),
                    "trimestre": f"Q{((mes - 1) // 3) + 1}",
                    "meta_horas_operativas": random.randint(680, 720),
                    "limite_horas_muertas": random.randint(30, 50),
                    "meta_mantenimientos_preventivos": random.randint(2, 6),
                    "meta_calibraciones_programadas": random.randint(3, 8),
                    "meta_certificaciones_vigentes": random.randint(5, 15),
                    "turno_evaluado": random.choice(TURNOS),
                    "responsable_gerencial": random.choice(GERENTES),
                    "fecha_actualizacion_meta": date(anio, mes, random.randint(1, 28)),
                    "observaciones_meta": random.choice(OBSERVACIONES),
                })
    return pd.DataFrame(filas)


def generar_catalogo_sucursales() -> pd.DataFrame:
    filas = []
    for idx, codigo in enumerate(CODIGOS_SUCURSAL):
        nombre_base = NOMBRES_BASE[idx]
        # Inconsistencia propia de esta fuente (distinta a la de PostgreSQL):
        # aqui el error es de formato ("Taller X" vs "X Taller"), no de mayusculas.
        nombre_reportado = f"Taller {nombre_base}" if idx % 2 == 0 else f"{nombre_base} Taller"
        filas.append({
            "codigo_sucursal": codigo,
            "nombre_sucursal_reportado": nombre_reportado,
            "zona_gerencial": ZONAS[idx],
            "ciudad": CIUDADES[idx],
            "gerente_zonal": random.choice(GERENTES),
        })
    return pd.DataFrame(filas)


def generar_metadatos() -> pd.DataFrame:
    return pd.DataFrame([{
        "reporte": "Metas de Eficiencia Operativa - Red de Talleres",
        "fecha_generacion": date.today().isoformat(),
        "periodo_cubierto": "Enero 2024 - Diciembre 2026",
        "responsable_general": "Gerencia de Operaciones",
        "fuente": "Planificacion anual de eficiencia (archivo Excel gerencial)",
        "nota_integracion": "codigo_sucursal debe coincidir con red_talleres.codigo_sucursal "
                             "(PostgreSQL) para el JOIN en el Staging Area",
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
    df_metas = generar_metas_eficiencia()
    df_sucursales = generar_catalogo_sucursales()
    df_metadatos = generar_metadatos()

    nombre_archivo = "Metas_Eficiencia.xlsx"
    with pd.ExcelWriter(nombre_archivo, engine="openpyxl") as writer:
        df_metas.to_excel(writer, index=False, sheet_name="Metas_Eficiencia")
        df_sucursales.to_excel(writer, index=False, sheet_name="Catalogo_Sucursales")
        df_metadatos.to_excel(writer, index=False, sheet_name="Metadatos")

        aplicar_formato(writer, "Metas_Eficiencia", df_metas)
        aplicar_formato(writer, "Catalogo_Sucursales", df_sucursales)
        aplicar_formato(writer, "Metadatos", df_metadatos)

    print(f"Archivo generado: {nombre_archivo}")
    print(f"Hoja Metas_Eficiencia: {len(df_metas)} filas, {len(df_metas.columns)} columnas")
    print(f"Hoja Catalogo_Sucursales: {len(df_sucursales)} filas, {len(df_sucursales.columns)} columnas")
    print(f"Hoja Metadatos: {len(df_metadatos)} filas, {len(df_metadatos.columns)} columnas")


if __name__ == "__main__":
    main()
