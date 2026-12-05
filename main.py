import json
import subprocess
import tempfile
import os
import pandas as pd
import streamlit as st
import io

st.set_page_config(page_title="PD6 - Verificador Declarativo KORI", layout="wide")
st.title("Verificación Semántica de Columnas (IA + SWI-Prolog)")

def limpiar_celda(val):
    if pd.isna(val):
        return ""
    return " ".join(str(val).replace("\xa0", " ").split())

# Puente puro E/S hacia SWI-Prolog
def consultar_prolog(payload: dict) -> dict:
    with tempfile.NamedTemporaryFile(mode="w", suffix=".json", delete=False, encoding="utf-8") as f_in:
        json.dump(payload, f_in, ensure_ascii=False)
        in_path = f_in.name.replace("\\", "/")
    out_path = in_path.replace(".json", "_out.json")

    swipl_path = r"C:\Program Files\swipl\bin\swipl.exe"
    base_dir = os.path.dirname(os.path.abspath(__file__))
    prolog_file = os.path.join(base_dir, "reglas_validacion.pl").replace("\\", "/")

    cmd = [
        swipl_path, "-q",
        "-s", prolog_file,
        "-g", f"ejecutar_desde_json('{in_path}', '{out_path}')",
        "-t", "halt"
    ]
    
    res = subprocess.run(
        cmd, cwd=base_dir, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=60
    )

    if res.returncode != 0:
        st.error(f"Error de SWI-Prolog (código {res.returncode}):\n\n{res.stderr}\n{res.stdout}")
        st.stop()

    with open(out_path, "r", encoding="utf-8") as f_out:
        resultado = json.load(f_out)

    os.remove(in_path)
    os.remove(out_path)
    return resultado

# Carga de archivos
col1, col2 = st.columns(2)
with col1:
    archivo_csv = st.file_uploader("1. Sube el dataset CSV", type=["csv"])
with col2:
    archivo_ia = st.file_uploader("2. Sube las propuestas de la IA (linea_base.json)", type=["json"])

if archivo_csv and archivo_ia:
    # Usamos utf-8 con replace para conservar tal cual los caracteres ASCII del CSV
    raw_bytes = archivo_csv.getvalue()
    try:
        contenido = raw_bytes.decode("utf-8")
    except UnicodeDecodeError:
        contenido = raw_bytes.decode("latin1")

    df = pd.read_csv(io.StringIO(contenido), sep=None, engine="python")
        
    ia_data = json.load(archivo_ia)

    # Selector si el JSON tiene varios datasets
    nombres_ds = [d["dataset"] for d in ia_data]
    ds_elegido = st.selectbox("Selecciona el bloque de predicciones de la IA:", nombres_ds)
    predicciones = next(d["predicciones"] for d in ia_data if d["dataset"] == ds_elegido)

    st.subheader("Vista previa del Dataset")
    st.dataframe(df.head(5))

    if st.button("Verificar con SWI-Prolog", type="primary"):
        columnas_a_evaluar = []
        for idx, pred in enumerate(predicciones):
            etiqueta = pred["etiqueta_propuesta"]
            if etiqueta in ["provincia", "canton", "parroquia"] and idx < len(df.columns):
                valores = df.iloc[:, idx].dropna().astype(str).unique().tolist()
                columnas_a_evaluar.append({
                    "nombre": f"{pred['columna']} ({df.columns[idx]})",
                    "tipo": etiqueta,
                    "valores": valores
                })

        respuesta = consultar_prolog({"accion": "evaluar", "columnas": columnas_a_evaluar})
        st.session_state["resultados"] = respuesta["resultados"]

    # Mostrar resultados devueltos por Prolog
    if "resultados" in st.session_state:
        st.subheader("Veredicto del Motor SWI-Prolog")
        for r in st.session_state["resultados"]:
            with st.expander(f"{r['columna']} → Propuesta IA: '{r['propuesta']}' | Estado: {r['estado'].upper()} ({r['porcentaje']:.1f}%)", expanded=True):
                if r["invalidos"]:
                    unicos = list(dict.fromkeys(r["invalidos"]))
                    st.warning(f"Valores no reconocidos en catálogos oficiales ({len(r['invalidos'])} filas): {unicos[:15]}")
                else:
                    st.success("Todos los valores coinciden con los catálogos oficiales o alias aprendidos.")

        # Modulo de aprendizaje interactivo
        st.divider()
        st.subheader("Entrenar Alias (Aprendizaje Persistente en Prolog)")
        with st.form("form_aprender"):
            c1, c2, c3 = st.columns(3)
            variante = c1.text_input("Texto no reconocido (ej. con código ASCII):")
            oficial = c2.text_input("Nombre oficial en catálogo (ej. los rios):")
            tipo_alias = c3.selectbox("Tipo de entidad:", ["provincia", "canton", "parroquia"])
            if st.form_submit_button("Guardar alias en Prolog"):
                if variante and oficial:
                    resp = consultar_prolog({
                        "accion": "aprender",
                        "variante": variante,
                        "oficial": oficial,
                        "tipo": tipo_alias
                    })
                    if resp.get("estado") == "guardado":
                        st.success(f"Alias guardado en db_alias.pl: '{variante}' → '{oficial}'. Vuelve a pulsar 'Verificar con SWI-Prolog'.")
                    else:
                        st.error(f"'{oficial}' no existe en tus catálogos como {tipo_alias}. Revisa si en los catalogos si está sin tildes o sin ñ.")

        # Validacion de jerarquia geografica fila por fila
        st.divider()
        st.subheader("Validación de Jerarquía Geográfica (Parroquia → Cantón → Provincia)")

        if st.button("Validar Jerarquía en SWI-Prolog"):
            idx_prov = next((i for i, p in enumerate(predicciones) if p["etiqueta_propuesta"] == "provincia" and i < len(df.columns)), None)
            idx_cant = next((i for i, p in enumerate(predicciones) if p["etiqueta_propuesta"] == "canton" and i < len(df.columns)), None)
            idx_parr = next((i for i, p in enumerate(predicciones) if p["etiqueta_propuesta"] == "parroquia" and i < len(df.columns)), None)

            if idx_prov is None and idx_cant is None:
                st.info("No se detectaron columnas suficientes (provincia/cantón) para validar jerarquía.")
            else:
                cols_jer = [c for c in [idx_prov, idx_cant, idx_parr] if c is not None]
                df_unico = df.drop_duplicates(subset=df.columns[cols_jer])

                filas_payload = []
                for idx_fila, row in df_unico.iterrows():
                    filas_payload.append({
                        "fila": int(idx_fila) + 1,
                        "provincia": "" if idx_prov is None else limpiar_celda(row.iloc[idx_prov]),
                        "canton": "" if idx_cant is None else limpiar_celda(row.iloc[idx_cant]),
                        "parroquia": "" if idx_parr is None else limpiar_celda(row.iloc[idx_parr]),
                    })

                resp_jer = consultar_prolog({"accion": "jerarquia", "filas": filas_payload})
                errores_jer = resp_jer.get("errores_jerarquia", [])

                if not errores_jer:
                    st.success(f"Jerarquía válida en todas las {len(filas_payload)} filas del dataset.")
                else:
                    st.error(f"Se encontraron {len(errores_jer)} inconsistencias jerárquicas:")
                    st.dataframe(pd.DataFrame(errores_jer))