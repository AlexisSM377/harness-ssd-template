# Verification — Cómo demostrar que una feature funciona

> El implementer entrega una feature verificada. El reviewer comprueba por su
> cuenta la misma versión antes de aprobarla.

---

## Qué ejecutar en cada momento

| Momento | Responsable | Verificación |
|---|---|---|
| Arranque de sesión | Leader | `./init.sh --harness-only` comprueba el entorno, las specs, la trazabilidad y el conteo de features. |
| Rojo, verde y refactor | Implementer | Ejecuta los tests del requisito y de los módulos afectados. |
| Entrega de la feature integrada | Implementer | Ejecuta una vez `./init.sh` sin argumentos. En el reporte registra el resultado del build y la suite de esa ejecución. |
| Revisión | Reviewer | Ejecuta personalmente `./init.sh` sin argumentos y registra su propio resultado antes de aprobar. |
| Cierre administrativo | Leader | Tras actualizar `feature_list.json` y `STATUS.md`, ejecuta `./init.sh --harness-only`. |

Configura en `init.config.sh` el build y la suite completa del proyecto. El
init completo mide instalación, build y tests por separado.

- **Controles obligatorios.** Un comando vacío solo avisa, y `init.sh` acaba
  diciendo `Verde sin: …`. Un verde sin tests no acredita pruebas. En cuanto el
  proyecto tenga tests, el humano pone `REQUIRED_CHECKS="test"` (o más
  controles) en `init.config.sh`. A partir de ahí, dejar vacío uno de esos
  comandos hace fallar `init.sh`.
- **Recibos.** Con `RESULT_CACHE` (build, test, lint, typecheck), un paso que
  ya pasó con el mismo código, comando y perfil no se repite. La clave cubre
  lo versionado, lo cambiado y lo nuevo sin ignorar. No ve variables de
  entorno ni archivos ignorados (`.env`). Nunca se usa en CI, con `full`, con
  `HARNESS_FRESH=1`, al integrar con `agent-team` ni para el revisor: la
  verificación final siempre es completa.
- **Aprobación firmada.** Con `APPROVERS`, `validate-feature-gates` exige que
  la línea de aprobación haya entrado en un commit con firma válida
  (`git commit -S`) de una de esas identidades.
- **Perfiles.** `HARNESS_PROFILE` (`lite`, `standard`, `full`) fija un
  mínimo de controles: `lite` exige tests; `standard`, build y tests; `full`,
  además lint, typecheck, formato y auditoría. Si una feature toca
  `CRITICAL_PATHS`, `agent-team` la prueba con `full` y no deja que la revise
  el mismo agente que la implementó. Del entorno solo se acepta un perfil más
  exigente que el del proyecto.
- **Salida compacta para agentes.** `HARNESS_COMPACT=1 ./init.sh` guarda la
  salida de cada paso en `.harness-logs/<paso>.log` (fuera de git). En
  pantalla deja solo el resumen y, si algo falla, las líneas de error y el
  final. Comprueba lo mismo con menos texto para el modelo. Lo que parece un
  secreto (`API_KEY=…`, `Bearer …`, `sk-…`, `ghp_…`, contraseñas en URLs)
  aparece como `[oculto]` en el resumen. Abre el log completo solo si el
  resumen no basta. Si faltan
dependencias para empezar el ciclo TDD, instálalas con el comando del proyecto.

Por ejemplo, con Jest puedes ejecutar `pnpm exec jest --runTestsByPath <archivo>`
desde el paquete de Nest o el de Expo. Si cambia el contrato de un endpoint,
incluye tanto las pruebas del servidor como las del cliente que lo consume.
Si hay cambios de código, tests o configuración después de la revisión,
verifica y revisa de nuevo la versión que se va a entregar.

---

## Disciplina TDD

Esta es la regla central de verificación de este harness, no una sugerencia:

1. **El implementer escribe el test ANTES que el código.** Por cada requisito
   `R<n>` de `specs/<feature>/requirements.md`: primero un test que falla
   (rojo), después la implementación mínima que lo pasa (verde), después
   refactor manteniendo los tests en verde. Esto es exactamente el checklist
   de `specs/<feature>/tasks.md`.
2. **Cada test nombra su requisito.** Convención: `describe('R1: ...', ...)`
   o el equivalente idiomático del framework de test de `{{STACK}}`
   (documentado en `docs/conventions.md`).
3. **El reviewer verifica en el diff/historia** que los tests existen y
   nombran los R-ids correctos — no le basta con que "algo" tenga cobertura.
   Si una feature no tiene tests que nombren sus requisitos, el reviewer
   **rechaza**, sin excepción.
4. **`specs/<feature>/traceability.md` se actualiza en cada commit**, nunca
   al final: cada fila pasa de "pendiente" a `test::nombre` + `hash commit`
   tan pronto ese requisito queda verde.

---

## Verificación por feature (a rellenar por el proyecto)

<!-- Cuando el proyecto tenga features concretas, añade aquí un bloque de
     verificación manual por feature (curl, comandos de CLI, pasos de UI),
     análogo a:

### Feature <id> — <nombre>

```bash
# pasos de verificación manual específicos de esta feature
```
-->

---

## Notas para el implementer

- No declares done solo porque el build pasa. Prueba los casos edge (errores,
  permisos, condiciones límite).
- Los scripts de verificación manual (curl, CLI, etc.) no sustituyen a los
  tests automáticos exigidos por la disciplina TDD.
- Si alguna verificación falla, documenta por qué en `progress/impl_<feature>.md`
  antes de reportar al leader.
