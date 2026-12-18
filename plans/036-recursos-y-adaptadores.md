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
