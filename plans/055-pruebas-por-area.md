# 055 · Pruebas por área

Un cambio aislado de frontend debe ejecutar sus pruebas durante la
implementación y la revisión. La suite de backend espera hasta la
integración. Para un cambio aislado de backend se invierten los papeles.
El coordinador comprueba el resultado combinado y CI conserva la suite
completa. Consulta la [configuración](../template/docs/verification.md#separar-las-pruebas-de-frontend-y-backend).

| Prueba | Qué comprueba |
|---|---|
| E19 | Con Git real, agentes simulados y perfil Full, el autor prueba la interfaz, el revisor la vuelve a probar tras el commit y el coordinador ejecuta la suite completa una vez. |
| operations | Los cambios nuevos y preparados seleccionan el área. Una edición mixta, crítica, compartida o un traslado entre partes exige ambas. CI y el cierre ignoran resultados parciales. |
| reports | Cargo y Vitest simulados se ejecutan por separado con JUnit válido. El error de la etapa elegida se propaga. El control completo exige ambas etapas. |

El ahorro depende del tiempo que tarde la suite omitida. Los controles de
instalación, build, lint, formato, tipos y auditoría conservan sus reglas.
