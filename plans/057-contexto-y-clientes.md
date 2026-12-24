# 057 · Contexto mínimo, Kilo y OmniRoute

El uso real mostró que los agentes gastaban más en leer y probar que en
programar. El plan 056 redujo las pruebas repetidas. Este reduce la lectura y
abre el equipo a clientes con cuota incluida.

| Hallazgo | Cambio |
|---|---|
| Cada rol mandaba abrir documentos enteros, 59 KB en un proyecto de prueba | `harness context <feature> [rol]`: requisitos, archivos, notas y líneas de cada tema, 2 KB |
| OpenCode y Kilo cargan `AGENTS.md` solos y el encargo les mandaba leerlo otra vez | El encargo lo tiene en cuenta por cliente |
| La tabla de `AGENTS.md` ocupaba 8,3 KB en cada sesión | 4,8 KB, con los mismos archivos |
| El grafo de un proyecto nuevo tenía 589 nodos, 564 del propio harness | `.graphifyignore` los excluye. Quedan 25 |
| Obsidian solo aportaba enlaces | Índice generado, notas que se muestran a quien le tocan y tablero con *Bases* |
| OpenCode 2 rechaza `--model` en su interfaz: el equipo no arrancaba con modelos elegidos | Recibe el modelo en su configuración. Con la versión 1 sigue `--model` |
| `skills-lock` clonaba el historial entero: archify no terminaba en 100 s | Clon parcial, 3 s. El commit debe colgar de una rama o un tag |
| `--upgrade --strict` nombraba solo el primer módulo excluido de Git, que podía no ser el de la regla culpable | Los nombra todos |

Kilo entra en modo de suscripción con `omniroute/…` y OpenCode con `opencode-go/…`,
los dos con la cuota declarada por el titular. En la primera versión OpenCode también
admitía OmniRoute. El [plan 058](058-ramas-clientes-y-guia.md) lo retiró. La clave de OmniRoute vive
en un archivo privado y no pasa por el entorno ni por los argumentos.

| Prueba | Qué comprueba |
|---|---|
| `context-test.sh` | Contenido por rol, líneas correctas, notas que tocan, grafo roto, índice sin enlaces rotos, copia de un agente sin archivos nuevos, ajustes propios de Obsidian y exclusiones del grafo |
| E21 | En suscripción, sin cuota, sin clave o sin OmniRoute no se reserva nada. Después Kilo implementa, OpenCode Go revisa y se integra. La clave no aparece en ningún registro. Un modelo con cargos se rechaza |
| `hardening-test.sh` | `skills-lock` rechaza un commit ajeno a las ramas del repositorio |

## Comprobado con los programas reales

- OpenCode 2.5.1 y Kilo 7.11.2, dentro de herdr 0.9.5, contra una pasarela
  simulada: arrancan, reciben el modelo, la clave y la cabecera de compresión.
- OmniRoute 3.8.55 en local: límites de red, exigencia de clave y recorte de
  registros con su vista previa.
- archify 3.4.0 y graphify 0.9.127: diagrama y grafo reales.

## Límites

- No se han medido tokens con modelos reales ni una feature completa con Kilo.
- El harness no ve la factura de OpenCode Go ni de OmniRoute: confía en lo que
  declara el titular.
- El tablero sigue la sintaxis documentada de *Bases*. No se abrió en Obsidian.
