# Harness SDD

**Un sistema de trabajo para programar con agentes de IA sin perder el control.**
Se instala en cualquier proyecto, nuevo o existente, y hace que Claude Code, Codex,
Antigravity, OpenCode o Kilo sigan el mismo método: primero acuerdan contigo qué se
va a hacer, luego lo programan con pruebas, otro agente lo revisa y nada llega a
`main` hasta que tú lo dices.

[Instalar](#instalar-en-tres-pasos) ·
[Cómo se trabaja](#cómo-se-trabaja) ·
[Recursos automáticos](#recursos-automáticos) ·
[Todo lo que incluye](#todo-lo-que-incluye) ·
[Guía de cada herramienta](template/docs/guia.md) ·
[Actualizar](docs/actualizar.md) ·
[Contexto y pruebas por módulos](template/docs/contexto-y-control.md) ·
[Supervisar envíos a main](template/docs/monitor.md)

---

## Qué problema resuelve

| Sin harness | Con harness |
|---|---|
| El agente supone lo que querías y programa otra cosa | Escribe los requisitos y espera tu aprobación |
| Dice "listo" y no funciona | Cada requisito tiene una prueba, y otro agente la comprueba |
| Se olvida de todo al cerrar el chat | El estado vive en archivos: la siguiente sesión continúa donde quedó |
| Relee el proyecto entero en cada tarea y gasta tokens | Recibe un resumen con lo justo para esa tarea |
| Ejecuta todas las pruebas a cada paso | Prueba lo afectado y deja la suite completa para integrar |
| Todas las aplicaciones salen con el mismo aspecto | Define contigo el producto y el diseño antes de la primera pantalla |
| Rompe `main` | Trabaja en una rama de prueba y pide permiso para pasar |
| Crea imágenes y despliegues que nadie pidió | Desarrolla en local. Desplegar se activa cuando toca |

Sirve para web, móvil, API, escritorio, CLI o datos, con cualquier lenguaje. No
impone un framework: te ayuda a elegirlo o respeta el que ya tienes.

---

## Instalar en tres pasos

**Necesitas** Git, Bash, Python 3.9 o posterior y al menos un agente, por ejemplo
[Claude Code](https://code.claude.com/docs). Funciona en Linux y macOS. En Windows,
usa WSL2.

**1. Descarga la plantilla** (una vez, fuera de tus proyectos):

```bash
git clone https://github.com/AlexisSM377/harness-ssd-template.git
cd harness-ssd-template
```

**2. Instálala en tu proyecto.** La carpeta debe existir y ser un repositorio de Git:

```bash
mkdir -p ~/proyectos/mi-app && git -C ~/proyectos/mi-app init
bash apply-template.sh --preguntar ~/proyectos/mi-app mi-app
```

`--preguntar` te deja elegir el perfil y si quieres OmniRoute. Si dudas, elige `eco` y pulsa Intro en lo demás. En un proyecto que ya
existe no se sobrescribe ninguno de tus archivos.

**3. Abre tu agente y dile qué quieres:**

```bash
cd ~/proyectos/mi-app
bash scripts/harness hooks                             # protecciones de Git, una vez
git add -A && git commit -m "chore: instala el harness"
bash scripts/harness branch                            # desde aquí, main no se toca
claude
```

> Quiero una app para que un club deportivo reserve sus canchas.

A partir de ahí te guía. **Si el proyecto ya tiene código**, una orden averigua cómo se
instala, se compila y se prueba, lo ejecuta y guarda lo que funciona:

```bash
bash scripts/harness setup
```

Para ver si falta alguna herramienta en tu máquina: `bash scripts/setup-tools`.

---

## Cómo se trabaja

```
  tú pides ─► requisitos ─► TÚ APRUEBAS ─► programa ─► otro revisa ─► pruebas ─► TÚ AUTORIZAS ─► main
              (la spec)                    con pruebas                completas
              └──────────────────── en una rama de prueba ─────────────────────┘
```

**Al empezar el proyecto, una sola vez:**

1. **Producto.** Te entrevista: para quién es, qué problema resuelve, cómo se llaman
   las cosas, qué queda fuera.
2. **Stack.** Compara dos o tres opciones con versiones verificadas y recomienda
   una. Si ya tienes código, lo diagnostica y puedes conservarlo.
3. **Skills y librerías.** Busca las mejores para ese stack en diseño, frontend,
   backend, datos y seguridad. Tú marcas cuáles.
4. **Diseño**, si hay interfaz. Propone dos o tres direcciones con colores,
   tipografía y componentes. Tú eliges.

**Con cada cosa que pidas:**

| Estado | Qué ocurre | Quién |
|---|---|---|
| `pending` | Se escriben los requisitos y cómo se comprobará cada uno | Agente `spec_author` |
| `spec_ready` | Los apruebas | **Tú** |
| `in_progress` | Se programa: primero la prueba, después el código | Agente `implementer` |
| `done` | Otro agente comprueba los criterios C1..C11: pruebas, arquitectura, seguridad, formato, dependencias y diseño | Agente `reviewer` |

Cuando lo has probado y te gusta, dices "pásalo a main". Se ejecuta la suite completa
sobre el resultado final y `main` avanza. El `git push` siempre lo haces tú.

---

## Elige cuánto rigor

```bash
bash scripts/harness profile eco
```

| Perfil | Para qué | Mientras se programa | Al integrar |
|---|---|---|---|
| **`eco`** | Avanzar rápido con pocos tokens | Solo lo afectado, sin repetir lo que ya pasó | Todo |
| **`lite`** | Proyectos pequeños | Pruebas de lo afectado, en la entrega y en la revisión | Todo |
| **`standard`** | Uso general | Lo anterior y que compile | Todo |
| **`full`** | Pagos, permisos, datos personales | Compilación, pruebas, lint, tipos, formato y auditoría | Todo |

Puedes trabajar en `eco` y pedir `full` solo en lo delicado:
`CRITICAL_PATHS="src/auth/* src/pagos/*"` en `init.config.sh`.

---

## Recursos automáticos

**El control de recursos viene activo por defecto** en Linux, WSL2 y macOS.
Antes de cada paso, el harness mide las CPU disponibles, la carga del último
minuto, la RAM disponible y el espacio libre del volumen más ajustado. Los
agentes y proyectos de la misma cuenta comparten las plazas de ejecución.

| Capacidad del equipo | Tareas simultáneas | Trabajos por tarea |
|---|---:|---:|
| Poca capacidad o carga alta | 1 | 1 |
| Capacidad intermedia | 1 | Hasta 2 |
| Capacidad alta y poca carga | Hasta 2 | Hasta 4 |

**La calidad se conserva.** Si eliges `full`, el harness sigue exigiendo
compilación, pruebas, lint, tipos, formato y auditoría. Si faltan recursos,
espera y vuelve a medir. Al agotar el tiempo comunica una pausa (salida 75).
Una pausa no cuenta como prueba aprobada.

Desde un proyecto instalado puedes ver la decisión y ejecutar cualquier programa.

```bash
bash scripts/harness resources
bash scripts/harness check --fresh
bash scripts/harness run -- python3 -m unittest discover
bash scripts/harness run -- cmake --build build
```

Los pasos de `check` ya tienen una plaza. Para tareas externas usa `run --`.
La coordinación funciona con cualquier lenguaje. Los programas que gestionan
sus propios hilos pueden usar `HARNESS_BUILD_JOBS`. Las órdenes ejecutadas
fuera del harness quedan fuera del control.

Al [actualizar un proyecto](docs/actualizar.md), la ausencia de
`HARNESS_RESOURCE_PROFILE` equivale a `auto`. Se respetan los valores
explícitos, incluido `off`. Consulta los [umbrales, reservas y ejemplos por
herramienta](template/docs/resources.md).

---

## Todo lo que incluye

### Para decidir bien antes de programar

| Pieza | Qué hace | Cómo te ayuda |
|---|---|---|
| Definición de producto | Entrevista por rondas y escribe `docs/product.md` | La aplicación habla el idioma de tu negocio y no sale genérica |
| Asesor de stack | Recomienda, diagnostica o planifica una migración en `docs/stack.md` | Empiezas con tecnología estable y con soporte |
| Buscador de skills | Revisa seguridad, compatibilidad y utilidad para tu tarea | Puedes descubrir skills especializadas aunque tengan pocas instalaciones |
| Librerías de componentes | Compara tres o cuatro según tu framework | Eliges con licencia, accesibilidad y mantenimiento a la vista |
| Dirección visual | Propone diseños con colores, tipografía y estados | La interfaz tiene identidad propia |
| Specs | Requisitos comprobables, diseño y tareas por feature | Sabes qué vas a recibir antes de gastar tokens en ello |

### Para programar rápido y gastar menos

| Pieza | Qué hace | Cómo te ayuda |
|---|---|---|
| `harness setup` | Detecta los comandos de tu proyecto, los prueba y los guarda | No tienes que saber qué poner en la configuración |
| `harness context` | Resume una tarea: requisitos, archivos, notas y qué líneas leer | El agente no abre documentos enteros |
| Perfil `eco` | Prueba lo afectado y reutiliza resultados válidos | Menos espera y menos tokens en pruebas |
| Pruebas por área | Separa frontend y backend | Un botón no ejecuta las pruebas del servidor |
| `ponytail` | Obliga a reutilizar antes de escribir | Menos código que mantener |
| Notas y Obsidian | Guarda lo aprendido y lo entrega a quien toca esos archivos | No se paga dos veces por el mismo error |
| graphify | Grafo del código, local y sin modelos | La IA encuentra las cosas sin leerlo todo |
| Modelo según la tarea | Pequeño para lo simple, grande para lo complejo | Guardas la cuota buena para lo difícil |
| OmniRoute con Kilo (opcional) | Reparte entre tus proveedores y recorta registros | Un agente más con lo que ya tienes conectado |

### Para trabajar con varios agentes

| Pieza | Qué hace | Cómo te ayuda |
|---|---|---|
| `harness team` | Reparte features entre agentes con [herdr](https://herdr.dev) | Varias tareas avanzan a la vez, cada una en su copia |
| Revisión cruzada | Revisa un agente distinto del que programó | Se detectan errores que el autor no ve |
| Control de cuota | Comprueba tu suscripción antes de lanzar | No pasa a pago por uso sin que lo decidas |
| [Presupuesto compartido](template/docs/resources.md) | `harness resources` muestra las plazas y `harness run -- …` gestiona cualquier comando | `auto` reparte CPU, RAM y espacio de disco entre tareas desde la instalación |
| `harness watch` | Panel en vivo de tareas, cuota y recursos | Ves qué hace cada uno |

### Para que no se rompa nada

| Pieza | Qué hace | Cómo te ayuda |
|---|---|---|
| Rama de prueba | `harness branch` y `harness publish` | `main` siempre está probada y autorizada |
| `harness protect` | Protege también `main` en GitHub, con tu permiso | Nadie la borra ni reescribe su historia |
| `init.sh` | Comprueba entorno, estado y pruebas de una vez | "Terminado" significa lo mismo para todos |
| Guardián y sandbox | Bloquean secretos, push forzado y skills sin revisar | Un descuido del agente no sale caro |
| Hooks de Git | Las mismas protecciones para cualquier agente | No dependen de qué IA uses |
| Desarrollo en local | Bloquea imágenes hasta que pidas desplegar | Las vueltas son cortas |
| Auditoría | Busca vulnerabilidades y guía cómo corregirlas | Te enteras antes que otros |
| Trazabilidad | Une cada requisito con su prueba y su commit | Sabes por qué existe cada cosa |
| CI | Repite las comprobaciones en GitHub | También se cumple si alguien trabaja sin agente |

### Para entender y mantener el proyecto

| Pieza | Qué hace | Cómo te ayuda |
|---|---|---|
| Diagramas de flujo | Explican el sistema en español, en una página | Puedes enseñarlo a cualquiera |
| archify | Diagramas de cómo está hecho el código | Una persona nueva se orienta rápido |
| Formateador | oxfmt en web y el oficial en cada lenguaje | El código siempre tiene el mismo estilo |
| `setup-tools` | Dice qué falta y lo instala con tu permiso | No buscas comandos para tu sistema |

---

## Qué agentes puedes usar

Los que tengas. Con uno basta, y con dos la revisión es independiente.

| Agente | Se paga con | En el equipo |
|---|---|---|
| Claude Code | Plan de Claude | Coordina, implementa y revisa |
| Codex | Plan de ChatGPT | Implementa y revisa |
| Antigravity | Cuenta de Google | Implementa y revisa con Gemini, sin gastar créditos de pago |
| OpenCode | OpenCode Go | Hasta tres a la vez, cada uno con un modelo distinto |
| Kilo Code (opcional) | Lo que conectes a [OmniRoute](https://github.com/cheaper-inference/OmniRoute) | Implementa y revisa |

OmniRoute viene desactivado. Si lo quieres, `bash scripts/harness omniroute on` te dice
qué falta. Si no, todo lo demás funciona igual.

```bash
bash scripts/harness team doctor                   # qué falta
bash scripts/harness team quota all included 480   # confirmas que hay cuota para 8 horas
bash scripts/harness team propose                  # eliges quién participa
bash scripts/harness team run                      # a trabajar
```

La preparación de cada uno está en la
[guía](template/docs/guia.md#qué-hace-cada-cliente-de-ia) y los modelos de ejemplo,
en [providers.md](template/docs/providers.md#antigravity-opencode-go-y-kilo).

---

## Las órdenes que más usarás

Todas se ejecutan dentro de tu proyecto con `bash scripts/harness …`.

| Orden | Para qué |
|---|---|
| `status` | En qué punto está el proyecto y qué sigue |
| `watch` | Lo mismo, en vivo |
| `setup` | Detectar, probar y guardar los comandos del proyecto |
| `branch [nombre]` | Pasar a la rama de prueba |
| `publish` | Probar todo y pasar a main con tu autorización |
| `protect [--pr]` | Proteger `main` en GitHub. Con `--pr`, solo entra lo que pase el CI |
| `profile [nombre]` | Ver o cambiar el rigor |
| `context [feature]` | El índice del proyecto o el resumen de una feature |
| `check --delivery` | Comprobar una entrega |
| `check --fresh` | Comprobar todo, sin reutilizar nada |
| `team …` | Equipo de agentes: `doctor`, `plan`, `run`, `status`, `quota` |
| `omniroute [on\|off]` | Usar o no OmniRoute, y qué falta para tenerlo listo |
| `skills audit` | Cuánto contexto ocupa cada skill |
| `doctor` | Qué herramientas faltan |
| `report` | En qué se va el tiempo |

---

## Skills incluidas

Se cargan solas cuando hacen falta. Las que dependen de tu stack se proponen aparte.

El buscador propone skills desde **40/100**. Entre **40 y 59** explica en
`.claude/stack-profile.md` qué tarea resuelven, dónde lo comprobó y por qué
obtuvieron esa puntuación. Una auditoría fallida, la falta de licencia o una
incompatibilidad con el harness siguen siendo motivo de rechazo. Tú eliges
cuáles instalar marcando sus casillas y el agente fija la revisión evaluada.

Si ya tenías un perfil, después de actualizar la plantilla pídele al agente
«Busca skills para mi proyecto y vuelve a evaluar las descartadas solo por
puntuación». Se respetan tus rechazos anteriores.

| Tema | Skills |
|---|---|
| Producto y stack | `harness-product-design`, `harness-stack-advisor`, `harness-stack-skills`, `harness-ui-library`, `find-skills` |
| Programar | `ponytail`, `harness-cambio-minimo`, `systematic-debugging`, `harness-code-format`, `harness-app-check` |
| Interfaz | `improve-ui`, `fixing-accessibility`, `fixing-motion-performance` |
| Seguridad y producción | `security-vuln-patch`, `observability-and-instrumentation`, `shipping-and-launch` |
| Equipo y documentación | `harness-agent-team`, `docs-project-maps`, `diagram-design`, `docs-readme-sync` |

Las de terceros están copiadas de una versión revisada, con su licencia y su huella.
Origen y detalles en el [catálogo](template/.claude/skills/README.md).

---

## Qué se añade a tu proyecto

```
mi-app/
├── AGENTS.md            reglas para cualquier agente (CLAUDE.md y GEMINI.md apuntan aquí)
├── CHECKPOINTS.md       qué significa "terminado"
├── feature_list.json    lo pendiente y lo hecho
├── init.sh              comprueba todo
├── init.config.sh       TUS comandos y opciones: es el archivo que editas
├── specs/               requisitos, diseño y pruebas de cada feature
├── progress/            qué se hizo en cada sesión
├── docs/                producto, stack, arquitectura, seguridad, notas y guías
├── scripts/             harness, agent-team, format, project-maps…
├── lib/harness/         módulos de Python que usan los scripts
├── .claude/             roles, skills, permisos y guardián
├── .githooks/           protecciones de Git
└── .github/workflows/   CI
```

El código de tu aplicación va donde diga su framework. El harness no lo toca.

| Quieres saber | Lee |
|---|---|
| Cómo usar cada herramienta | [guia.md](template/docs/guia.md) |
| Cómo se escribe una spec | [specs.md](template/docs/specs.md) |
| Cómo configurar tus pruebas | [verification.md](template/docs/verification.md) |
| Modelos, cuota y OmniRoute | [providers.md](template/docs/providers.md) |
| Operar el equipo y recuperarse de un corte | [team-operations.md](template/docs/team-operations.md) |
| Obsidian | [obsidian.md](template/docs/obsidian.md) |
| Arquitectura por capas | [architecture.md](template/docs/architecture.md) |

---

## Actualizar un proyecto

```bash
cd harness-ssd-template && git pull
bash apply-template.sh --upgrade --dry-run ~/proyectos/mi-app   # enseña qué cambiaría
bash apply-template.sh --upgrade ~/proyectos/mi-app
```

Conserva tus specs, tu configuración y lo que hayas modificado. Si los dos cambiasteis
lo mismo, deja la versión nueva al lado para que decidas. Los casos especiales están en
[Actualizar](docs/actualizar.md).

Si usas las copias de `.agents/skills` con Codex, Gemini o Antigravity, ejecuta
`bash scripts/skills-lock sync-clients` desde la raíz de **tu proyecto**
después de actualizar. Comprueba el resultado con
`bash scripts/skills-lock sync-clients --check`.

---

## Preguntas frecuentes

**¿Cuánto tarda en notarse?** El arranque pide decisiones: producto, stack y diseño.
A cambio, cada feature posterior necesita menos explicaciones y menos correcciones.

**¿Puedo saltarme pasos?** Sí. Producto y diseño admiten `skipped` si marcas su
casilla. Lo que no se salta es aprobar los requisitos ni autorizar el paso a main.

**¿Varios agentes gastan más?** Sí. Acaban antes, pero cada feature usa al menos dos
sesiones. Con una sola tarea, el flujo normal es más barato.

**¿Mi código sale de mi máquina?** Solo hacia los agentes que tú elijas. Los mapas,
las notas y el resumen de contexto se generan en local.

**¿Sirve sin Claude Code?** Sí. Las reglas están en `AGENTS.md`, que leen los demás.
El guardián y el sandbox son de Claude Code, y los hooks de Git cubren lo principal
con el resto.

**¿Qué no garantiza?** Que la IA acierte siempre. Reduce los errores y los hace
visibles, pero las decisiones de producto y la última palabra son tuyas.

---

## Colaborar con la plantilla

`template/` es lo que se copia a los proyectos. Las pruebas usan agentes y cuentas
simulados, así que no gastan nada:

```bash
bash tests/run.sh
```

Cómo está organizada y cómo probar los cambios: [Desarrollo](docs/desarrollo.md). El
estado actual está en [STATUS.md](STATUS.md) y las decisiones, en [plans/](plans/README.md).

La idea parte de *Harness Engineering* (`betta-tech/harness-sdd`): specs por feature,
roles separados y estado en disco.

## Licencia

[MIT](LICENSE). Úsalo también en proyectos cerrados o comerciales. La licencia es del
harness, no de tu proyecto, y las skills de terceros conservan la suya.
