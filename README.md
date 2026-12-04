# Exposure Blend 1.4 para GIMP 3.x / 3.2

Port y adaptación del clásico script **Exposure Blend** (originalmente desarrollado por J.D. Smith para GIMP 2.x) para hacerlo totalmente compatible con la API **Script-Fu v3** y el motor **GEGL** de **GIMP 3.2**.

Este complemento permite combinar tres fotografías con horquillado de exposición (*exposure bracketing*, por ejemplo `-2 EV`, `0 EV`, `+2 EV`) en una única imagen de alto rango dinámico (HDR) de aspecto natural mediante máscaras de capa suavizadas y control de bordes.

---

## Características principales

* **Fusión automática de 3 exposiciones:** Carga las tomas normal, subexpuesta (oscura) y sobreexpuesta (clara) en capas organizadas y genera automáticamente las máscaras de fusión.
* **Suavizado moderno mediante GEGL:** Sustituye los antiguos filtros de GIMP 2.x por filtros nativos `gegl:gaussian-blur` y `gegl:median-blur` para protección de bordes.
* **Caché de máscaras:** Almacena las máscaras generadas en canales ocultos etiquetados (*tattoos*) para reajustar parámetros rápidamente sin recalcular desde cero.
* **Modo de alineación por diferencia:** Permite alinear tomas realizadas a pulso mediante modo de fusión *Diferencia* y desplazamiento píxel a píxel, además de recortar automáticamente al área de solapamiento común.
* **Gestión manual de máscaras:** Herramientas para guardar la máscara de una capa como canal o aplicar el primer canal visible como máscara de capa.

---

## Requisitos

* **GIMP 3.0 / 3.2** o superior (con soporte para `gimp-script-fu-interpreter-3.0`).
* Sistema operativo Linux, macOS o Windows compatible con GIMP 3.x.

---

## Instalación (GIMP 3.2)

En GIMP 3.x, los complementos Script-Fu v3 deben ubicarse dentro de la carpeta `plug-ins` del perfil de usuario, contenidos en una subcarpeta con el **mismo nombre base** que el archivo `.scm` y con permisos de ejecución.

### En Linux / macOS:

1. Crea el directorio del complemento en tu carpeta de configuración de GIMP 3.2:
   ```bash
   mkdir -p ~/.config/GIMP/3.2/plug-ins/exposure-blend-1.4
   ```

2. Copia el archivo `exposure-blend-1.4.scm` dentro de esa ruta:
   ```bash
   cp exposure-blend-1.4.scm ~/.config/GIMP/3.2/plug-ins/exposure-blend-1.4/
   ```

3. Asígnale permisos de ejecución:
   ```bash
   chmod +x ~/.config/GIMP/3.2/plug-ins/exposure-blend-1.4/exposure-blend-1.4.scm
   ```

4. Reinicia GIMP 3.2. El menú aparecerá en **Filtros → Exposure Blend**.

*(Nota: Asegúrate de no tener versiones antiguas del script en `~/.config/GIMP/3.2/scripts/` ni en `/usr/share/gimp/3.0/scripts/` para evitar conflictos).*

---

## Uso rápido

1. Ve a **Filtros → Exposure Blend → Blend...**
2. Selecciona tus tres imágenes:
   * **Normal Exposure:** Toma con exposición base (`0 EV`).
   * **Short Exposure (Dark):** Toma oscura para recuperar altas luces (`-2 EV`).
   * **Long Exposure (Bright):** Toma clara para levantar sombras (`+2 EV`).
3. Ajusta el radio de desenfoque de la máscara (*Blend Mask Blur Radius*) y el tipo de protección de bordes (*Blur Type/Edge Protection*).
4. Pulsa **Aceptar**. Se creará una nueva imagen con las tres capas configuradas y sus respectivas máscaras.
5. Si necesitas reajustar los parámetros sobre la imagen ya generada, utiliza **Filtros → Exposure Blend → Reset Blend Details...**
6. Si las fotos se tomaron sin trípode, usa **Filtros → Exposure Blend → Align Exposures** (`Dark` o `Bright`) para alinear con la herramienta Mover y las teclas de dirección, vuelve a `Off` y recorta los bordes sobrantes con **Trim Image to Overlap Area**.

---

## Cambios en la versión 1.4 (Migración a GIMP 3.2)

* Añadida cabecera `#!/usr/bin/env gimp-script-fu-interpreter-3.0`.
* Actualización de las llamadas de carga de archivos (`gimp-file-load`), gestión de capas e ítems (`gimp-item-*`, `gimp-image-insert-layer`, `gimp-image-get-selected-layers`) y vectores de retorno de la PDB v3.
* Adaptación de `gimp-channel-new` a la nueva firma de parámetros y formato de color de GIMP 3.2.
* Reemplazo de `plug-in-gauss-iir` y `plug-in-sel-gauss` por filtros GEGL (`gimp-drawable-filter-new` y `gimp-drawable-merge-filter`).
* Implementación de funciones matemáticas auxiliares compatibles con TinyScheme v3 (`eb-pow2`, `truncate`).

---

## Licencia y créditos

* **Autor original (v1.0 – v1.3c):** J.D. Smith (2006–2009), basado en el método de enmascaramiento de Daniel Schwen.
* **Adaptación a GIMP 3.2 (v1.4):** 2026.
* Distribuido bajo licencia **GNU General Public License v2 (GPL-2.0)** o posterior.
