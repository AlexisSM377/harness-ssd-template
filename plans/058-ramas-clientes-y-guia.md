# 058 · Rama de prueba, clientes y guía de uso

Peticiones del uso real: que nada llegue a `main` sin probarlo y autorizarlo, que no
se preparen imágenes al crear una aplicación, usar todas las suscripciones que ya se
pagan y una documentación que cualquiera pueda seguir.

| Hallazgo | Cambio |
|---|---|
| Los agentes trabajaban en la rama abierta, a menudo `main` | `harness branch` crea `prueba/<nombre>`. El guardián y el hook de Git rechazan commits en la principal, y el equipo sale de ella al arrancar |
| Pasar a `main` dependía de que alguien se acordara de probar | `harness publish` une la principal, ejecuta la suite completa sobre ese resultado y avanza solo si pasa y la persona lo autoriza. Nunca hace push |
| La guía de stacks recomendaba un `Dockerfile` como punto de partida, y la de skills preguntaba por el despliegue al empezar | El despliegue se decide cuando la persona quiere publicar. Hasta entonces se bloquean `docker build` y el primer `Dockerfile`. `DEPLOY_ENABLED=1` lo permite |
| OpenCode podía usar OmniRoute aunque ya tiene su suscripción | OmniRoute solo se usa desde Kilo |
| Usar OmniRoute o no dependía de editar un JSON a mano, y activarlo dejaba fuera a los clientes sin modelos en esa lista | Es una elección por proyecto, apagada por defecto: `harness omniroute on\|off`, o al instalar con `--preguntar`. Kilo ya no necesita modelos y, apagado, el equipo funciona como si no estuviera |
| Antigravity exigía el modo con cargos | Entra por suscripción, con la cuota leída de `agy usage`, solo modelos Gemini y sin créditos de pago |
| No se podían usar varios OpenCode a la vez | `opencode2` y `opencode3`, cada uno con sus modelos. No cuenta como revisión independiente si el modelo es el mismo |
| Con `TEAM_MODEL_ROUTING=1`, un cliente sin modelos en la lista dejaba de participar sin aviso | `team doctor` lo dice, y también la pausa cuando no queda nadie más |
| OpenCode y Kilo podían hacer `git push` | Se les prohíbe, igual que `sudo`, instalar skills y construir imágenes |
| El README tenía 1104 líneas, muchas de revisiones pasadas | Unas 340 líneas sobre lo que hace hoy. El detalle está en `docs/` y la guía de cada herramienta en `template/docs/guia.md` |
| `apply-template.sh` no era ejecutable: el primer paso del README fallaba | Lo es, y se documenta con `bash` |

| Prueba | Qué comprueba |
|---|---|
| `work-branch-test.sh` | Rama nueva o existente con cambios sin guardar, paso rechazado si fallan las pruebas o no hay autorización, `main` atrasada, commits directos, imágenes y sus excepciones |
| E21 y E22 | Kilo con OmniRoute y OpenCode con Go, Antigravity con cuota, dos OpenCode, y el equipo saliendo de `main` |
| `eco-test.sh omniroute` | Apagado al instalar, lo que falta al activarlo, solo lo cambia el humano y desactivarlo deja la configuración como estaba |
| `docs-consistency.sh` | Enlaces y secciones de la documentación, skills citadas en el README y número de suites |

## Comprobado con los programas reales

- OpenCode 2.5.1 y Kilo 7.11.2 contra una pasarela simulada: rechazan `git push` y
  `docker build` y ejecutan el resto.
- Antigravity 1.5.32: lectura de cuota sin abrir conversación, y arranque dentro de
  herdr con los ajustes de la sesión.

## Límites

- No se ha hecho una feature completa con modelos reales de Kilo, OpenCode ni
  Antigravity.
- La protección de `main` es local. Para que valga en GitHub, protege también la rama
  en sus ajustes.
- El bloqueo de imágenes reconoce las órdenes habituales de Docker, Podman y nerdctl. Un
  script propio que las llame por dentro no se detecta.
