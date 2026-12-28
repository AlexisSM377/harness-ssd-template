---
status: proposed      # proposed | approved
exposure: unknown     # public (indexable, se propone SEO) | internal | unknown
fingerprint: none     # salida de: bash scripts/detect-stack --fingerprint
mode: normal          # normal | migration (stack destino de docs/stack.md)
updated: YYYY-MM-DD
---

# Perfil de stack y skills

> Generado por la skill `harness-stack-skills`. Para aprobar, marca `[x]` en
> cada skill o MCP que quieras instalar y pide al leader que ejecute la Fase 2.
> Lo que no marques se registrará como rechazado.

## Stack detectado

| Categoría | Tecnología | Evidencia |
|---|---|---|
| framework | nextjs | apps/web/package.json |

## Exposición

- [ ] `public` — sitio o API en internet, debe aparecer en buscadores (se propone SEO)
- [ ] `internal` — uso propio o privado (no se propone SEO)

## Skills propuestas

Puntuación sobre 100 según `sources.md` §Puntuación: **O**rigen, **A**uditorías
de skills.sh, **I**nstalaciones, **E**strellas, **M**antenimiento, **Aj**uste.
El mínimo es **40/100** tras superar la revisión. De 40 a 59 detalla en
"Por qué" la utilidad comprobada y el motivo de la puntuación. Solo el
responsable del proyecto marca las casillas. Sustituye el ejemplo al completar el perfil.

| Aprobar | Tecnología | Skill | Fuente · revisión · licencia | Puntuación | Señales | Temporal | Por qué | Revisión de seguridad |
|---|---|---|---|---|---|---|---|---|
| [ ] | laravel | `owner/repo@skill` | [owner/repo](https://github.com/owner/repo) · `<sha-40>` · MIT | 40 = O0 A20 I0 E0 M10 Aj10 | 37 inst · 8★ · auditorías pass/pass/pass · hace un mes | no | SKILL.md §Colas cubre reintentos en Laravel 11. Autor nuevo y poca difusión. | Solo SKILL.md, sin scripts ni acceso a la red |

Instalación (fijada al commit revisado): `bash scripts/skills-lock install <nombre> https://github.com/owner/repo <sha-40> <ruta>`

## Skills de librerías de componentes

Una por cada librería elegida en `docs/stack.md` §5.1. Si ninguna skill pasa la
revisión, indica el MCP o el `llms.txt` oficial que se usará en su lugar.

| Aprobar | Librería | Skill | Fuente · revisión · licencia | Puntuación | Señales | Por qué | Revisión de seguridad |
|---|---|---|---|---|---|---|---|
| [ ] | mantine | `owner/repo@skill` | … | … | … | … | … |

## Skills por oficio

Según `bash scripts/detect-stack --roles` (frontend, mobile, backend, data) y
`docs/product.md` §8. Frontend y backend juntos = fullstack: aplican los dos.

Roles detectados: `frontend: nextjs, tailwind` · `data: prisma`

| Aprobar | Oficio | Skill | Fuente · revisión · licencia | Puntuación | Señales | Temporal | Por qué | Revisión de seguridad |
|---|---|---|---|---|---|---|---|---|
| [ ] | diseño visual (construir) | `owner/repo@skill` | … | … | … | no | … | … |
| [ ] | diseño visual (revisar) | … | … | … | … | no | … | … |
| [ ] | frontend | … | … | … | … | no | … | … |
| [ ] | backend y API | … | … | … | … | no | … | … |
| [ ] | base de datos | … | … | … | … | no | … | … |

## Skills por necesidad transversal

| Aprobar | Necesidad | Skill | Fuente · revisión · licencia | Puntuación | Señales | Temporal | Por qué | Revisión de seguridad |
|---|---|---|---|---|---|---|---|---|
| [ ] | pruebas | `owner/repo@skill` | … | … | … | no | … | … |
| [ ] | deploy | … | … | … | … | no | … | … |
| [ ] | seguridad | … | … | … | … | no | … | … |
| [ ] | vulnerabilidades | … | … | … | … | no | … | … |
| [ ] | seo (solo public) | … | … | … | … | no | … | … |
| [ ] | migración (solo modo migration) | … | … | … | … | **sí** | … | … |

## Ahorro y velocidad

Qué evita reintentos o contexto de más para este stack y esta arquitectura.
Coste en tokens aproximados (bytes / 4): "siempre" es lo que ocupa en cada
sesión; "al usar", lo que entra al invocarla.

| Aprobar | Propuesta | Tipo | Módulo o rutas | Carga | Siempre | Al usar | Qué ahorra | Cómo comprobarlo |
|---|---|---|---|---|---|---|---|---|
| [ ] | guía oficial de `<framework>` | skill / MCP / llms.txt | todo el backend | auto | ~60 | ~2500 | APIs inventadas y correcciones de versión | menos rondas de `fix` en `agent-team report` |
| [ ] | `.claude/rules/web.md` | regla por ruta | `web/src/**/*.tsx` | al tocar esas rutas | 0 | ~150 | componentes duplicados | diff de la siguiente feature web |
| [ ] | `rtk` | herramienta (opcional, manual) | máquina | a mano | 0 | — | salida de git y tests | comparar `git status` con `rtk git status`; mismo exit y errores |

## Herramientas propuestas (no son skills)

| Aprobar | Herramienta | Para qué | Cambio que implica |
|---|---|---|---|
| [ ] | dependabot | PRs automáticos de actualizaciones de seguridad | `.github/dependabot.yml` |
| [ ] | AUDIT_CMD | Auditar dependencias en cada `./init.sh` | `init.config.sh` |
| [ ] | graphify | Grafo del código para que la IA lo navegue sin buscar archivo por archivo (solo código, sin red) | `uv tool install graphifyy`; `graphify-out/` |
| [ ] | archify | Diagramas de cómo está hecho el código, para personas | `skills-lock install archify …`; `docs/maps/` |

## Para desinstalar

| Quitar | Skill | Motivo |
|---|---|---|

## Para desinstalar al terminar la migración

Solo en modo migración: las temporales y las del stack de origen. Se quitan al
cerrar `migracion-limpieza`.

| Skill | Motivo |
|---|---|

## Sin skill adecuada

| Tecnología | Qué se buscó | Mejor candidata y puntuación | Motivo |
|---|---|---|---|

## Servidores MCP propuestos (opcional)

| Aprobar | Tecnología | Servidor | Fuente oficial | Variables o credenciales |
|---|---|---|---|---|

## Comandos propuestos para init.config.sh (opcional)

```bash
# Solo si init.config.sh aún tiene comandos vacíos.
```

## Instaladas

| Skill | Tecnología | Revisión | Fecha |
|---|---|---|---|

## Rechazadas

| Skill | Motivo | Fecha |
|---|---|---|
