# 043 · Auditoría A–E, disco y diagnóstico

Base `48f26cc545ad32d76ebc809f1e11014c1a05869c`, revisada el 20 de diciembre
de 2026. Pruebas locales en Linux del 21 de diciembre de 2026, con Git y
Python reales en directorios temporales. Herdr, los clientes de IA, Cargo y
Vitest se simularon. Los importes de reserva no representan cargos reales.

## Regresiones

| Caso | Fallo de partida | Resultado con el cambio |
|---|---|---|
| A | En Full, `Veredicto: NO APROBADO` y un informe con `APROBADO` y luego `RECHAZADO` se integraban con salida 0. | El lector exige un único campo «Veredicto» y compara el valor completo con `APROBADO` o `RECHAZADO`. Un valor distinto o dos campos dejan la tarea en «problema», `integrate --strict` sale con 1, `HEAD` no cambia, no se anota entrega ni resultado y `run` espera al humano sin abrir otra ronda. Se conservan las dos reservas. |
| B | En modo externo, `team fix a opencode` abría un tercer turno con un agente desmarcado y la reserva pasaba de 100 a 150. | `launch` comprueba que el cliente final esté marcado en el perfil para todos los roles, antes de reservar o abrir un panel. `fix` también rechaza de entrada un agente explícito ajeno. El intento conserva dos turnos, dos reservas y el panel. Si el autor anterior sale del equipo, `team fix a` no lo reutiliza. `team fix a claude` sí corrige. |
| C | Con `TEST_REPORT_MAX_KIB=8`, el adaptador de Cargo y Vitest descartaba el informe y salía con 1, pero un hijo del lanzador de `pnpm` escribía 4 096 bytes 1,5 s después. | Fuera del equipo, cada suite arranca en su propia sesión con la entrada en `/dev/null`. Al fallar se retira ese grupo completo, también lo que el lanzador deja atrás, sin enviar señales al grupo de la terminal. Bajo el supervisor, los procesos siguen en su grupo y el adaptador detiene el árbol del lanzador. El motivo se escribe en el momento, el informe incompleto se descarta y el temporal se borra. En ambos modos no hay escrituras tardías y un proceso ajeno de control sigue vivo. SIGTERM, SIGINT y SIGHUP salen con 143, 130 y 129. |
| D | Con `/lib/*` propio antes de instalar `8dafd71`, `--upgrade --strict` salía con 1 en simulación y al aplicar. | El instalador reconoce el bloque que solo abre `lib/harness/` cuando la regla del proyecto queda antes del encabezado. Dos actualizaciones estrictas terminan con 0, los diez módulos siguen versionados y `lib/app/nuevo.py` sigue ignorado. Un bloque alterado, repetido o con `/lib/*` detrás del encabezado sigue pidiendo revisión manual. |
| E | Con `lib/` en el `.gitignore` compartido de una instalación de `f4c60ac`, `--repair-gitignore --strict --dry-run` salía con 1 y la aplicación con 0. | La simulación construye en un directorio temporal el `.gitignore` resultante, con la reparación y las excepciones previstas, y valida contra él con el índice y las exclusiones privadas reales. Ambas modalidades terminan con 0 y la vista previa no modifica el proyecto ni el índice. Una exclusión que persiste hace fallar las dos. |

## Mejoras

1. **Disco.** `team artifacts` separa los archivos registrados con `--store`
   de las carpetas registradas con `--build-dir`. Las carpetas de Cargo,
   CMake y Vitest se conservan y se informa de sus bytes por adaptador, sin
   impedir que se retiren los archivos desechables de la misma ejecución. En
   la prueba con dos ejecuciones cerradas, la que tenía una carpeta de Cargo
   también liberó sus 4 096 bytes. Una carpeta sustituida, un enlace, un
   archivo desconocido o una ejecución activa siguen conservando el conjunto.
2. **Diagnóstico.** El resumen de un paso fallido empieza por la línea que
   causó el fallo: límite superado, informe descartado, pausa por recursos o
   `panicked at`. Ya no presenta como error resúmenes positivos como
   `test result: ok … 0 failed`, y no repite las líneas que ya muestra la
   cola final. En el caso C con `--brief`, la salida pasó de 1 232 a
   1 134 bytes (−8 %) y la causa quedó en la primera línea de error. El tiempo
   total siguió en unos 850 ms (mediana de cinco). Se conservan el código de
   salida y el registro local. Las reglas dan la misma salida con gawk, mawk,
   nawk y el awk de BusyBox.

## Límites

- Bajo el supervisor, un hijo que queda huérfano después de que termine el
  lanzador solo lo cubre la espera del supervisor exterior.
- Sin `os.waitid` (macOS con Python anterior a 3.13), el adaptador consulta
  `ps` cada 0,1 s. Esa ruta se probó en Linux ocultando `waitid`.

## Repetición local

```bash
bash tests/verdict-test.sh
bash tests/delivery-test.sh
bash tests/reports-test.sh
bash tests/resources-test.sh
bash tests/apply-template-test.sh
bash tests/main-review-test.sh
bash tests/operations-test.sh
bash tests/control-test.sh
bash tests/run.sh
```

`delivery-test.sh` incluye los casos `A1`–`A4` y `B1`–`B2`.
`main-review-test.sh` incluye `M06` (D) y `M07` (E). La comprobación local
cubre Linux. ShellCheck y macOS quedan para la CI.
