# 054 · Reglas del worktree, informes y reintentos

Revisión de [e0f9d00](https://github.com/AlexisSM377/harness-ssd-template/commit/e0f9d00d4d3e406100666280b150b425f889b7d9).
Las pruebas de entrega usan repositorios temporales, Git real y agentes simulados.

| Pruebas | Resultado exigido |
|---|---|
| E18-worktree y E18-worktree-run | El hook lee el valor del destino y veta la entrega. Al invertir las reglas, el reintento entrega una vez con las mismas dos reservas. |
| E18-outside y resiliencia | El diagnóstico y la integración aceptan el prefijo `./` y rechazan rutas externas. Una clave ambigua detiene el cierre sin exponer su valor. |
| E16-retained, E18-limit, E18-patch y recursos | El inventario distingue el checkout. Cada muestra vuelve a contar los bloques de parches e informes, incluidos archivos heredados. |
| E10-truthy-same, E10-multiline y worker-runtime | Jest admite un método reconocido con un único valor. Cambiar la causa de Rust permite otra corrección dentro del presupuesto. Repetirla detiene el ciclo. |

## Medición local en Linux

Mediana de siete ejecuciones por fila y versión de un hook que solo devuelve
éxito. Cada carpeta contenía un informe pequeño. Un contador delegó las
llamadas a `du` al binario del sistema. Los tiempos incluyen el arranque del
supervisor y las muestras inicial y final.

| Carpetas | Llamadas antes | Llamadas después | Antes | Después |
|---:|---:|---:|---:|---:|
| 0 | 0 | 0 | 115,9 ms | 117,2 ms |
| 1 | 2 | 0 | 121,7 ms | 117,0 ms |
| 10 | 20 | 0 | 174,0 ms | 118,8 ms |
| 40 | 80 | 0 | 344,8 ms | 122,8 ms |

El tiempo depende del equipo y del contenido del historial. El control por
muestreo puede detectar una escritura después de que rebase el límite.
La [guía de operación](../template/docs/team-operations.md) explica cómo
revisar las copias conservadas y el espacio disponible.
