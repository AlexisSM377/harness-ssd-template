# Comparación visual local

Usa esta comprobación opcional para C11 cuando cambie una pantalla. Prepara un HTML autocontenido con datos ficticios por estado, por ejemplo vacío, con resultados y con error. Para una interfaz dinámica puedes exportar el HTML ya renderizado e incluir sus estilos. La comparación cubre solo el área visible. Las pruebas de teclado, navegación y comportamiento siguen siendo necesarias.

## Preparación

Se necesitan Node, el ejecutor local `@playwright/test` o `playwright/test` y Chromium. El comando solo utiliza la instalación del proyecto. Si falta el navegador administrado por Playwright, añade `--chromium /ruta/al/binario` para usar una instalación local compatible. Si falta una dependencia o una referencia, la comprobación queda pendiente y devuelve un código distinto de cero.

El ejecutor recibe una configuración temporal, un trabajador, JavaScript de la página desactivado y peticiones de página bloqueadas. No inicia un servidor ni carga la configuración, las sesiones o los hooks de Playwright del proyecto. Usa estilos en línea e imágenes y fuentes embebidas con `data:`. Ejecuta la herramienta en proyectos de confianza y con escenas propias, sin datos privados.

## Crear una referencia

```bash
bash scripts/harness visual pagos-vacio escenas/pagos-vacio.html --candidate
```

La orden genera un PNG en una carpeta temporal y muestra su ruta. Es una propuesta. Una persona revisa la imagen y, si la acepta, la guarda en `tests/visual-baselines/pagos-vacio-1280x720.png` y revisa el cambio en Git. La herramienta no modifica las referencias existentes.

## Comparar la escena

```bash
bash scripts/harness visual pagos-vacio escenas/pagos-vacio.html
bash scripts/harness visual pagos-vacio escenas/pagos-vacio.html --width 390 --height 844
```

Cada tamaño necesita su propia referencia. Repite el proceso con `--candidate` y las dimensiones correspondientes para cada propuesta. Los valores por defecto son 1280 × 720, con zona horaria UTC e idioma es-MX. Para evitar diferencias de renderizado, utiliza las mismas versiones del navegador, sistema operativo y fuentes al producir la base y al comparar.

Cada ejecución informa de la ruta temporal de `visual.json`, con HEAD cuando está disponible y las huellas SHA-256 del HTML y de la referencia utilizada. Si la imagen difiere, busca `actual.png`, `diff.png` y el diagnóstico `runner.log` en la misma carpeta. Una diferencia de dimensiones puede impedir generar el mapa de diferencias. Los resultados son locales. Conserva en el informe de revisión las evidencias necesarias antes de que el sistema retire los temporales. La creación de una propuesta nunca acredita la comparación de una escena.
