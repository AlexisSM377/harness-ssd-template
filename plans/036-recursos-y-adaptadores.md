# 036 · Recursos, adaptadores y migración

## Pruebas locales del 18 de diciembre de 2026

- **Linux y systemd de usuario.** Dos procesos de prueba en ejecuciones
  separadas con el control de grupo de la plantilla leyeron `50000 100000`
  en `cpu.max`, 402 653 184 bytes en `memory.max` y 64 en `pids.max`.
  Un bucle de CPU durante dos segundos consumió el 49,9 % y el 50,2 % de un
  núcleo. La vista leyó también uso acumulado de CPU, memoria y tareas del
  grupo en curso. No se probó agotamiento de memoria ni se interrumpió una
  compilación real.
- **Vigilancia y limpieza.** Se observaron cuatro muestras de recursos durante
  una comprobación fresca con una caché en otro volumen. El ensayo de siete
  salidas retiró una ejecución cerrada y conservó las otras seis por actividad,
  escritura posterior, contenido ajeno o enlaces. El segundo intento retiró
  cero bytes. La retirada automática al ejecutar `cleanup` es opcional.
- **Pruebas.** Se ejecutó unittest realmente, con un éxito, un omitido y otra
  ejecución con fallo. Se verificó también la integración con el perfil Lite.
  JUnit XML, TRX y Go JSON se comprobaron con informes de muestra válidos y
  contradictorios. La combinación de dos informes JUnit acreditó dos casos
  y rechazó tanto entradas ausentes como duplicadas. Queda validar los
  dialectos de cada ejecutor del proyecto de destino.

## Migración de una aplicación existente

Se exportó a un directorio temporal el contenido versionado de una aplicación
Rust y web con manifiesto de Harness. Se excluyeron archivos de entorno y
claves. La simulación dejó el árbol limpio. La actualización añadió 375
archivos, actualizó 25 y fusionó seis. Conservó la configuración activa y
no produjo cambios en los directorios de código de la API y de la web.

**La migración necesita intervención.** Dos bloques de `AGENTS.md` se
solapan con cambios locales. La copia conservó el original y generó una
propuesta `.harness-new`. Ambas actualizaciones produjeron el mismo árbol.
El instalador avisa de la propuesta incluso en la segunda pasada. El
comando de Cargo y Vitest también requiere un adaptador de informes para
perfiles que exijan pruebas. No se ejecutaron estos dos clientes ni se
actualizó la aplicación original. No se recomienda adoptar la plantilla allí
hasta resolver la fusión y conseguir un cierre fresco con ambas suites.

## Segunda prueba de migración del 18 de diciembre de 2026

Con la plantilla de `998c595` se resolvieron los dos bloques de `AGENTS.md`
en una copia. Se preservaron el límite local de dos tareas independientes,
una por rama y copia, y la exclusión de operaciones simultáneas sobre las
bases. Se incorporaron el rol del encargo y el cierre fresco independiente.
El instalador presenta la base en las propuestas de texto para distinguir
qué decisión tomó cada parte. Las decisiones concretas de concurrencia
siguen perteneciendo a la aplicación.

La copia pasó `bash init.sh --harness-only`. Una segunda actualización dejó
cero cambios y cero conflictos. Se reprodujo el mismo árbol de Git al aplicar
el parche local en otra copia. La aplicación original se conservó intacta.

El [adaptador de Cargo y Vitest](../template/docs/verification.md#cargo-y-vitest-en-un-mismo-proyecto)
acreditó un ejemplo de Rust con un test y un doctest aprobados y uno
ignorado junto a 41 pruebas reales de Vitest. En una comprobación parcial
de la aplicación, los informes de los seis casos de configuración de Rust
y los 41 de Vitest sumaron 47 aprobados.

El cierre completo sigue pendiente. Docker denegó acceso al servicio local.
En la copia aislada se configuraron direcciones sin servicio para impedir
el uso de bases ajenas. La compilación pasó y el primer conjunto de pruebas
de integración de la API registró siete errores de conexión. El adaptador
propagó el fallo. Para validar la entrega se necesita repetir el control
fresco con las bases de desarrollo aisladas y los submódulos preparados.
