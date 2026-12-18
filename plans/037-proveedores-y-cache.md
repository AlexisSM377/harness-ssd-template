# 037 · Modelos, proveedores y caché

## Alcance de la prueba local del 18 de diciembre de 2026

Se hicieron dos consultas autenticadas desde directorios vacíos en Linux,
una por cliente. El único mensaje del usuario fue `Responde OK`. Se usaron
las sesiones existentes, sin compras, recargas ni archivos del proyecto.
Ambas terminaron con código 0 y respuesta `OK`. Se procesaron los resultados
originales localmente con el lector de la plantilla, sin repetir consultas.

| Cliente | Entrada | Salida | Evidencia de precio |
|---|---:|---:|---|
| Claude Code 2.1.352 | 3 041 | 4 | 0,00048669 USD a precio de lista para `claude-haiku-5-5` |
| Codex 0.179.0 | 11 852 | 5 | Sin importe ni identificador efectivo de modelo en los eventos |

Claude informó 2 tokens de entrada, 2 390 de creación de caché y 649 de
lectura. En Codex los 8 704 tokens en caché están incluidos en la entrada.
Ambas rondas quedaron pendientes al importar los resultados. No se comprobó
un cargo en una factura. Se descartaron los archivos de respuesta.

- **OmniRoute 3.8.55.** Se arrancó una instancia temporal en 127.0.0.1 y se
  creó una clave para esa instancia. De 276 entradas del catálogo, 251
  identificadores distintos cumplieron la política de nombres. Ninguna
  cuenta del usuario se conectó a la instancia. El envío de consultas se
  probó contra un servidor de prueba.
- **OpenRouter.** Se simuló la respuesta HTTPS con un cargo de 0,0000033 USD.
  El informe conservó los decimales y el presupuesto registró 4 micro-USD.
  La recuperación tras un corte, el rechazo de duplicados y la conciliación
  externa también se ensayaron con datos de prueba.
- **Herdr.** El doble del coordinador recibió un modelo ligero para
  implementar y uno de mayor capacidad para revisar con otro cliente.
  Las pruebas autenticadas fueron consultas independientes. Queda comprobar
  una entrega interactiva completa con recibos reales por rol.
- **Migración desde `182c695`.** En un proyecto temporal con medición activa,
  la primera actualización añadió cuatro archivos y actualizó seis. La
  segunda indicó cero cambios. Ambas pasaron `check --fresh`. Se conservó
  la opción de medición sin activar el selector ni la caché.

## Compilaciones reales con sccache 0.21.0

Se usaron servidores temporales por proyecto con un límite de 64 MiB cada
uno. Cargo y CMake se probaron a través de `bash scripts/harness check --fresh`
en proyectos mínimos. Las herramientas adicionales se instalaron fuera de
la plantilla, en directorios temporales.

| Ensayo | Resultado |
|---|---|
| GCC directo, dos compilaciones | Un fallo de caché y un acierto, objetos idénticos |
| CMake 4.5.1 con GCC, dos recompilaciones con caché caliente | Dos aciertos, objetos idénticos. Las marcas de tiempo de los archivos .a cambiaron |
| Cargo y rustc 1.100.1, dos compilaciones con limpieza previa y sin red | Un fallo de caché y un acierto, bibliotecas .rlib idénticas |
| CMake y Cargo simultáneos, cachés calientes | Ambas verificaciones terminaron con 0. El máximo conjunto observado fue 16 432 KiB en 63 muestras con du |

El máximo incluye los dos proyectos instalados y sus cachés. Excluye las
herramientas temporales y puede omitir picos entre muestras. Estos ejemplos
pequeños sirven para verificar el funcionamiento. Para dimensionar el disco
de un equipo hay que repetir la medición con sus proyectos y dependencias.
