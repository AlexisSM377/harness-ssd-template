# 053 · Políticas y recuperación sobre `666f48e`

La revisión parte de [666f48e](https://github.com/AlexisSM377/harness-ssd-template/commit/666f48eea9340c9c91bba21d8e24d0b3b467a69b).
Los ensayos de entrega usan Git real en proyectos temporales. Herdr, los
clientes de IA y los lanzadores de pruebas se simulan.

| Pruebas | Resultado exigido |
|---|---|
| E18-bool y E18-bool-run | Una clave implícita y un verdadero explícito activan el veto. Una cadena vacía permite una sola entrega con dos reservas. |
| E18-helper y E18-outside en ambas rutas | La tarea que modifica una regla versionada espera revisión separada antes de las pruebas. El reintento conserva la base revisada y la implementación. |
| Resiliencia | Cambiar el enlace al directorio de hooks también requiere revisión. Un cambio ordinario en un subproyecto puede continuar. |
| E18-patch y recursos | Los cambios idénticos conservan un único par de parches. Las versiones distintas se guardan por separado. El inventario y el presupuesto incluyen parches e informes heredados. |
| E10-cases-same, E10-unwrap y worker-runtime | La consola de Jest no altera la firma. Un cambio en la causa de un pánico permite otra corrección dentro del presupuesto. Una repetición la detiene. |

La [guía de operación](../template/docs/team-operations.md) describe cómo
declarar las rutas de política externas y las claves locales. El límite de
disco admite una escritura entre muestras y conserva los parches completos.
