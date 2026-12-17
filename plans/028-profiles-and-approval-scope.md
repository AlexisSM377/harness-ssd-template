# 028 — Perfiles, aprobación ligada al contenido y menos rondas inútiles

Origen: "Harness SDD 2.0 · Plan integral de evolución" (capítulos 3, 4, 9, 12,
14 y 17), sobre la base del plan 027. Se toma lo que cabe en Bash sin binario
nuevo. Sin configurar nada, el proyecto funciona igual que antes.

## Cambios

| Requisito del documento | Cambio |
|---|---|
| R36–R39 perfiles | `HARNESS_PROFILE` en `init.config.sh` (`lite`: test; `standard`: build y test; `full`: build, test, lint, typecheck, format y audit). Se suma a `REQUIRED_CHECKS`. Entre el del proyecto y el del entorno gana el más exigente: el entorno no puede rebajarlo. Valor desconocido: falla |
| R39 escalamiento | `CRITICAL_PATHS` (globs). Si la rama de una feature toca alguna ruta, `agent-team` la integra con `HARNESS_PROFILE=full` y lo anuncia con el motivo |
| A08 / R28 revisión independiente | En `full`, `agent-team review` no acepta como revisor al mismo agente que implementó; sin `full`, sigue el aviso de antes |
| R41 aprobación ligada al contenido | `validate-feature-gates` busca el commit que trajo la línea de aprobación actual y compara con él los requisitos (`- **R<n>**…` y su continuación, sin espacios finales ni CR). Si cambiaron: falla en `spec_ready` e `in_progress` y avisa en `done`. Se renueva cambiando la línea de aprobación. Sin git o con la aprobación sin commit, no compara |
| R22 / R60 secretos en el resumen | El resumen de `HARNESS_COMPACT=1` tapa `clave=valor` de key/token/secret/password, `Bearer …`, prefijos `sk-`, `ghp_`, `github_pat_`, `glpat-`, `xox?-`, `AKIA`, `AIza` y credenciales en URLs. Funciona igual con GNU sed y con BSD sed. El log completo se queda en local, fuera de git |
| R23 fallo repetido | Si `./init.sh` falla al integrar con la misma firma (líneas ❌ y `falló (exit …)`, sin tiempos) que en la ronda anterior, `agent-team` no lanza otra corrección: la feature espera al humano |

## Pruebas

- `tests/feature-gates-test.sh`: un espacio final no cambia nada; un requisito
  cambiado o añadido (con y sin commit) bloquea `spec_ready` e `in_progress`;
  `done` solo avisa; renovar la línea de aprobación lo resuelve.
- `tests/apply-template-test.sh`: perfil `lite` sin tests, resumen del perfil,
  `full` desde el entorno, el entorno no rebaja, perfil desconocido, secretos
  tapados en el resumen compacto.
- `tests/agent-team-test.sh`: feature `z` que toca `CRITICAL_PATHS`; revisión
  por el mismo agente rechazada; integración con `full`; segundo fallo idéntico
  sin relanzar agente.

## Fuera de esta fase

Siguen fuera de esta fase:

- aprobación firmada o con identidad verificada (R42);
- reservas de CPU y RAM;
- recibos y caché de pruebas;
- adaptadores de hooks por cliente;
- presupuesto de tokens y OmniRoute;
- TUI y CLI `harness`;
- instalador interactivo;
- licencia y releases.

Las decisiones humanas sobre licencia y versionado siguen pendientes.
