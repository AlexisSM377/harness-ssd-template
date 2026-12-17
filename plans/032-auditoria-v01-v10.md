# 032 · Regresiones de la revisión de Harness SDD 2.0

Base de la auditoría `de5c38c`. La revisión local `ba3aee8` conserva el mismo
código. Los ensayos usan directorios temporales, repositorios Git y worktrees
reales. Herdr y los clientes de IA se simulan.

| Caso | Criterio verificable | Suite en `tests/` |
|---|---|---|
| V01 | Conservar una copia si contiene un archivo ignorado, otro sin seguimiento, un registro modificado o si cambió de rama o tiene actividad. Retirar la copia limpia con las salidas registradas. | `agent-team-test.sh` |
| V02 | Detener el relevo sin candidato independiente. Con un tercer agente, exigir revisión antes de integrar. Volver a comprobar el autor al integrar. | `agent-team-test.sh` |
| V03 | Reconocer archivos nuevos con `src-*.txt` y `src/auth/*` aunque haya otros en la base. Detener la revisión si falla el diff. | `agent-team-test.sh` |
| V04 | Ejecutar de nuevo tras un fallo fresco con el mismo árbol y comando. Respetar `HARNESS_FRESH` y exclusiones externas. | `apply-template-test.sh` |
| V05 | Rechazar un recuento nulo o ausente cuando se exigen pruebas. Exigir también el éxito del proceso. | `apply-template-test.sh` |
| V06 | Verificar recursos al preparar specs, reanudar e integrar. Considerar el margen para crecimiento del equipo. | `agent-team-test.sh` |
| V07 | Conservar los valores simples y exportados durante dos actualizaciones. La vista previa y la actualización deben dejar sin ejecutar el archivo de configuración. | `apply-template-test.sh` |
| V08 | Conservar la decisión del hook ejecutable que rechaza un commit en la ubicación predeterminada. | `hardening-test.sh` |
| V09 | Mantener estable la estimación por cliente al sincronizar. Contabilizar las descripciones una vez, incluso con cuerpo corto o invocación manual. | `hardening-test.sh` |
| V10 | Detectar cambios locales antes de actualizar o eliminar copias gestionadas. | `hardening-test.sh` |

## Al actualizar proyectos

- Revisa primero `bash apply-template.sh --upgrade --dry-run <directorio>`. Las
  opciones nuevas se proponen como comentarios. Adapta el recuento de pruebas
  según [la guía de verificación](../template/docs/verification.md#acreditar-pruebas-obligatorias).
- Las copias de trabajo antiguas sin identidad registrada requieren inspección
  manual. Las skills antiguas sin huella se adoptan solo si coinciden con la
  fuente. Si difieren, compara las carpetas y guarda las ediciones antes de
  reconciliarlas.
- Los mínimos de espacio y memoria se comprueban por fase. El margen de
  crecimiento es una previsión. Ajusta los trabajadores internos del compilador
  en la configuración de cada proyecto.
- Los bytes de salida y la estimación de contexto no miden facturación. El
  ahorro de tokens por entrega requiere mediciones del proveedor, incluidas
  las revisiones y las rondas de corrección.
