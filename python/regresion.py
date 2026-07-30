import pandas as pd
import matplotlib.pyplot as plt

from sqlalchemy import create_engine
from sklearn.linear_model import LinearRegression


# 0. Item a analizar (cambia el codigo para ver la tendencia de otro item)
CODIGO_ITEM = "I008"  # Torquimetro


# 1. Conexion a PostgreSQL (contenedor "staging", esquema dw ya cargado por Pentaho)
conexion = create_engine(
    "postgresql+psycopg://admin:admin123@staging:5432/datawarehouse"
)


# 2. Consultar el historial de costos del item en el cubo Compras de Repuestos
sql = f"""
SELECT t.fecha AS fecha_compra, f.costo_unitario_neto AS costo_unitario
FROM dw.fact_compras_repuestos f
JOIN dw.dim_tiempo t ON f.id_tiempo = t.id_tiempo
JOIN dw.dim_item i ON f.codigo_item = i.codigo_item
WHERE i.codigo_item = '{CODIGO_ITEM}'
ORDER BY t.fecha
"""

compras = pd.read_sql(sql, conexion)


# 3. Preparar los datos
compras["fecha_compra"] = pd.to_datetime(compras["fecha_compra"])

compras["dias"] = (
    compras["fecha_compra"] - compras["fecha_compra"].min()
).dt.days


# 4. Variables del modelo
X = compras[["dias"]]
y = compras["costo_unitario"]


# 5. Crear y entrenar el modelo
modelo = LinearRegression()

modelo.fit(X, y)


# 6. Calcular predicciones
compras["costo_estimado"] = modelo.predict(X)


# 7. Mostrar resultados
print("Item analizado:", CODIGO_ITEM)
print("Intercepto:", modelo.intercept_)
print("Pendiente:", modelo.coef_[0])


# 8. Graficar
plt.scatter(
    compras["fecha_compra"],
    compras["costo_unitario"],
    label="Costo real"
)

plt.plot(
    compras["fecha_compra"],
    compras["costo_estimado"],
    linewidth=2,
    label="Regresion"
)

plt.xlabel("Fecha de compra")
plt.ylabel("Costo unitario neto")
plt.title(f"Regresion del costo unitario - Item {CODIGO_ITEM}")
plt.legend()

# Guardar el grafico en un archivo
plt.savefig(
    "/app/resultados/regresion.png",
    dpi=150,
    bbox_inches="tight"
)

plt.close()

print("Grafico guardado en resultados/regresion.png")
