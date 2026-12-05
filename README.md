# Proyecto Final — Programación Declarativa
## PD6: Conectar columnas con datos oficiales y Wikidata

Proyecto integrador para el sistema KORI (LIDI) — Universidad del Azuay, diciembre 2026.

**Integrantes:**
* Angel Angamarca
* Nicolas Coronel
* Martina Polo

---

## 1. Descripción
Sistema híbrido que utiliza una base de conocimiento y reglas en SWI-Prolog para verificar las propuestas de una IA al mapear columnas de datasets en español contra catálogos oficiales del INEC (DPA) y Wikidata. Incluye validación recursiva de valores y aprendizaje persistente de alias y variantes de escritura.

---

## 2. Requisitos y versiones de software
* **SWI-Prolog:** versión [ej. 9.2.x] (debe estar en el `PATH` del sistema).
* **Python:** versión [ver tu `.python-version`, ej. 3.12].
* **Gestor de dependencias:** `uv` versión [ej. 0.5.x].
* **Librerías principales:** [listar las de `pyproject.toml`, ej. `pyswip` / `janus-swi`, `pandas`, etc.].

---

## 3. Estructura del proyecto
* `kb_inec.pl`: Base de conocimiento con la División Político Administrativa (INEC).
* `kb_wikidata.pl`: Base de conocimiento con entidades oficiales de Ecuador desde Wikidata.
* `reglas_validacion.pl`: Reglas declarativas y predicados recursivos de validación.
* `aprendizaje.pl`: Lógica de aprendizaje dinámico (`assert`/`retract`) para nuevos alias.
* `db_alias.pl`: Archivo de persistencia con los alias aprendidos usados en los resultados.
* `main.py`: Interfaz que captura entradas, consulta a SWI-Prolog y muestra resultados.
* `linea_base.json`: Resultados de la línea base (IA sin verificación) para comparación.
* `figuras/`: Diagramas y gráficos incluidos en el artículo junto con sus scripts generadores.

---

## 4. Origen de los datos
* `catalogo_inec_dpa_parroquias_2026.csv`: INEC — https://www.ecuadorencifras.gob.ec/documentos/web-inec/Geografia_Estadistica/Micrositio_geoportal/index.html
* `catalogo_wikidata_ecuador_2026.csv`: Wikidata SPARQL — https://query.wikidata.org/
* `dataset_1_salud_camas_hospitalarias_2024.csv`: Portal de Datos Abiertos del Ecuador — https://www.ecuadorencifras.gob.ec/camas-y-egresos-hospitalarios/
* `dataset_2_tramites_registro_civil_matrimonios_2025.csv`: Portal de Datos Abiertos del Ecuador — https://www.ecuadorencifras.gob.ec/matrimonios-divorcios/

---

## 5. Instalación
1. Clonar el repositorio o descomprimir el paquete de reproducción.
2. Verificar que SWI-Prolog esté instalado:
```bash
  swipl --version
```
3. Instalar las dependencias de Python:
```bash
  uv lock
  uv sync
  uv add streamlit
```

## 6. Ejecución y reproducción de resultados
1. Ejecutar la interfaz principal:
```bash
uv run streamlit run main.py
```
2. Reproducir experimentos del artículo:*
* [Paso 1: ej. Seleccionar `dataset_1_salud_camas_hospitalarias_2024.csv` en la interfaz...]
* [Paso 2: ej. Ejecutar la validación contra `linea_base.json` para obtener las métricas de la Tabla X del artículo.]

3. Verificar aprendizaje persistente:
* [Paso 1: Ingresar una variante desconocida, ej. `"Sto. Domingo"`.]
* [Paso 2: Confirmar el alias en la interfaz; se guardará en `db_alias.pl`.]
* [Paso 3: Reiniciar el programa y volver a consultar para comprobar que el sistema la reconoce.]

## 7. Enlaces

* **Video de funcionamiento:** https://www.youtube.com/watch?v=wpYZTUatQLE
* **Repositorio de GitHub:** https://github.com/angeluda/PD6/
