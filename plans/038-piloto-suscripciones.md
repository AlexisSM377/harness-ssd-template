# 038 · Piloto con suscripciones, cuota y compilación simultánea

Pruebas locales del 18 de diciembre de 2026 en Linux. La plantilla y el
parche se conservaron en local. La aplicación original permaneció intacta.

## Un turno autenticado por cliente

Se reservó un turno por rol en un proyecto temporal con el registro de
`team-budget`. En directorios vacíos, Claude Code implementó una función
para duplicar un entero y Codex revisó la función y el resultado de las
pruebas. El revisor respondió `APROBADO`. Se comprobó el texto antes de
ejecutarlo. Los tres casos reales de Python para cero, positivos y negativos
pasaron antes de la revisión, después de ella y sobre el candidato a integrar
con `check --fresh` en perfil Lite. El coordinador de este ensayo fue un
script local. La prueba no cubre la interfaz interactiva de Herdr ni el
envío de archivos de la aplicación a un agente.

| Rol | Cliente | Entrada | Salida | Evidencia |
|---|---|---:|---:|---|
| Implementación | Claude Code | 3 064 | 13 | Precio de lista de 0,00049579 USD, sin uso de excedente según el evento |
| Revisión | Codex | 11 927 | 7 | Sin importe en el evento de finalización |

El informe importó ambos resultados y registró 15 011 tokens observados.
Las dos liquidaciones permanecieron pendientes. Un precio de lista o la
ausencia de un importe no permiten acreditar el cargo. Las pruebas de
exportaciones agregadas usaron datos ficticios. No se emplearon claves
administrativas. Consulta [los formatos y sus unidades](../template/docs/providers.md).

Se probaron las ventanas de cinco horas y siete días del evento real de
Claude y el método `account/rateLimits/read` de Codex. Las lecturas caducan.
Una ventana solo informa de su propio límite. El usuario controla el
consumo adicional en sus cuentas.

## OmniRoute con inferencia local

OmniRoute 3.8.55 y dos servidores llama.cpp se ejecutaron en un espacio de
nombres de red con la interfaz de bucle local como única red. Se usaron
solo claves efímeras locales. Cada modelo se registró como proveedor
compatible con OpenAI y apareció en el catálogo. Se revisaron los registros
de inferencia y los contadores recibidos por el harness.

| Modelo local cuantizado Q4_K_M | Entrada | Salida | Dos más dos |
|---|---:|---:|---|
| SmolLM2 135M Instruct | 44 | 9 | Respondió seis, incorrecto |
| Qwen2.5 0.5B Instruct | 41 | 2 | Respondió cuatro, correcto |

La prueba acredita el transporte, la selección y la respuesta del servidor.
Una sola suma no permite recomendar un modelo para revisar código.

## Dos trabajos simultáneos en la aplicación Rust y web

Un proceso compiló con Cargo los binarios de prueba de la API sin ejecutarlos.
En otra copia se instalaron las dependencias de la web desde la caché local,
se compiló la web y se ejecutaron Vitest, tipos y lint. Las dos rondas de
ambos trabajos terminaron en verde. Las pruebas de bases de datos se
ejecutaron por separado. El hardware tenía cuatro procesadores lógicos y
31 GiB de RAM. Las herramientas de Oxlint y Oxfmt de este proyecto necesitaron
emulación de CPU mediante QEMU en este equipo.

| Compilaciones | Duración conjunta | CPU acumulada | Pico de RSS sumada | Pico de disco de las copias | Muestras |
|---|---:|---:|---:|---:|---:|
| Sin compilación previa | 205,47 s | 330,04 s | 2 066 232 KiB | 1 824 160 KiB | 731 |
| Con compilación previa | 25,56 s | 27,52 s | 916 568 KiB | 1 824 164 KiB | 88 |

El reloj de CPU incluye los procesos de medición hijos. La RSS suma procesos
y puede contar páginas compartidas varias veces. Se muestreó memoria cada
200 ms más el tiempo de inspección y disco cada cinco muestras. El espacio
libre mínimo del volumen fue de 928 051 MiB. No se incluyen Docker ni las
cachés externas en el tamaño de las carpetas. Hubo carga ajena a los dos
trabajos. Son observaciones de una ejecución, no límites de capacidad.

## Cierre completo de la aplicación en una copia

Se actualizó una copia del commit original con su historial y sus dos
submódulos locales. Un cambio en un requisito de notificaciones posterior
a la aprobación bloqueó la primera ejecución. El titular ratificó el
cambio y se registró en la copia. Una prueba de calidad de la aplicación
exigía ambos comandos visibles. Se corrigió el adaptador y su detección
por el instalador. Se comprobó una segunda actualización sin conflictos
ni cambios y la igualdad entre el árbol probado y el parche aplicado a
otro clon. Los archivos de la API, la web, las bases y el progreso no
cambiaron.

Se usó Docker sin privilegios con un socket privado. Las bases de desarrollo
usaron almacenamiento temporal en memoria para el cierre. Se validaron
PostgreSQL 18 con PostGIS 3.7 y MariaDB 12.3.4, con las migraciones y el
esquema de desarrollo. Los puertos dinámicos del primer intento no
cumplían la prueba de entorno. Se usaron los puertos de desarrollo
requeridos, libres y limitados a la interfaz de bucle local.

El código de salida de `HARNESS_PROFILE=full bash scripts/harness check --fresh`
fue 0. La compilación, las pruebas, el análisis estático, los tipos, el formato
y la auditoría pasaron. El informe conjunto acreditó 297 pruebas en 109 s,
256 de Rust y 41 de Vitest. Se excluyeron del recuento cinco pruebas ignoradas
por el proyecto, una de Clerk y cuatro de grabación PHP. Persistieron avisos
de mapas, hooks de Git sin activar en la copia y una aprobación antigua de una
funcionalidad ya cerrada. La comprobación de estado y la aprobación de tareas
nuevas son independientes de este resultado.
