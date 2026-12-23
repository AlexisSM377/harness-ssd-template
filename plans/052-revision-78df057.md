# 052 · Reglas de fusión, diagnósticos y disco sobre `78df057`

Esta revisión parte de [78df057](https://github.com/AlexisSM377/harness-ssd-template/commit/78df057384f749848d9bc0ace606fa45bc8ff5db).
Las pruebas de entrega usan repositorios temporales con Git real y dobles
de Herdr, los clientes de IA y los lanzadores de pruebas.

| Casos | Comprobaciones |
|---|---|
| E18-change, E18-config y E18-empty, manuales y automáticos | Un cambio del hook activo, un veto por configuración local o un mensaje vacío preservan la base, el índice y las dos reservas. Al resolver el bloqueo hay una sola entrega. |
| E10-cases-same, E10-cases y E10-rust | Cambiar el orden de los casos completos mantiene cuatro reservas. Intercambiar sus valores o modificar la aserción de Rust permite una quinta si hay presupuesto. |
| E18-limit | Dos informes de 2 MiB activan el límite acumulado de 3 MiB. Se conserva el primero y se impide el siguiente intento hasta archivar los resultados. |
| E16-retained | El inventario separa los tres productores. Perder los metadatos o la identidad de la copia no autoriza duplicarla. |

La [guía de operación](../template/docs/team-operations.md) explica cómo
declarar claves locales, reconocer copias revisadas y archivar informes.
La supervisión por muestreo exige mantener espacio libre para escrituras
entre mediciones. Las reservas de las pruebas son simuladas.
