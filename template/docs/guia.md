# Guía de uso: el día a día y cada herramienta

Para la persona que dirige el proyecto. No hace falta leerla entera: la primera
sección basta para trabajar, y cada herramienta opcional tiene su apartado.

- [Contexto, módulos, recibos, skills y proveedores](contexto-y-control.md)
- [Recursos y retención de compilaciones](resources.md)
- [Revisar envíos desde otro equipo](monitor.md)
- [Comparación visual opcional](visual.md)
- [El día a día](#el-día-a-día)
- [Configurar los comandos del proyecto](#configurar-los-comandos-del-proyecto)
- [Gastar menos tokens y tardar menos](#gastar-menos-tokens-y-tardar-menos)
- [Rama de prueba y paso a main](#rama-de-prueba-y-paso-a-main)
- [Varios agentes a la vez con herdr](#varios-agentes-a-la-vez-con-herdr)
- [Qué hace cada cliente de IA](#qué-hace-cada-cliente-de-ia)
- [Kilo Code con OmniRoute](#kilo-code-con-omniroute)
- [Obsidian](#obsidian)
- [Mapas: graphify, archify y diagramas](#mapas-graphify-archify-y-diagramas)
- [Formato del código](#formato-del-código)
- [Skills](#skills)
- [Desplegar, cuando toque](#desplegar-cuando-toque)
- [Permisos](#permisos)
- [Si algo falla](#si-algo-falla)

---

## El día a día

Abre tu agente (por ejemplo `claude`) en la carpeta del proyecto y háblale normal.
Lo que tú haces es decidir. Lo demás lo hace el harness.

| Momento | Qué dices o haces tú | Qué pasa |
|---|---|---|
| Empezar un proyecto | "Quiero una app para reservar canchas" | Te entrevista, escribe `docs/product.md` y propone el stack y el diseño. Apruebas cada uno marcando su casilla |
| Pedir algo nuevo | "Añade recordatorios por correo" | Escribe los requisitos en `specs/<feature>/requirements.md` y se detiene |
| Aprobar | Lees los requisitos, corriges lo que quieras y marcas la casilla | Un agente lo programa con pruebas y otro lo revisa |
| Probar | Abres la aplicación en la rama de prueba | Si algo no te gusta, lo dices y se corrige ahí |
| Pasar a main | "Sí, pásalo a main" | Prueba todo otra vez y avanza `main`. El `git push` lo haces tú |

Tres órdenes para saber cómo va todo:

```bash
bash scripts/harness            # en qué punto está el proyecto y qué sigue
bash scripts/harness watch      # lo mismo, en vivo
bash scripts/harness doctor     # qué herramientas faltan
```

## Configurar los comandos del proyecto

El harness necesita saber cómo se instala, se compila y se prueba tu proyecto. Cuando
ya haya código, una sola vez:

```bash
bash scripts/harness setup
```

Mira los archivos del proyecto, te enseña lo que ha encontrado y, si dices que sí,
ejecuta cada comando y **guarda solo los que funcionan**. Lo que ya tenías escrito no
se toca. Si algo falla, enseña el final del error: arréglalo y repite la orden.

- Reconoce Node (Vitest, Jest y `node --test`), Python (pytest y unittest), Go, Rust,
  PHP y .NET. En Java, Kotlin y lo demás dice qué falta poner a mano.
- Con el frontend y el backend en carpetas (`web` y `api`, `frontend` y `backend`),
  los une en un solo resultado y además los separa. Así, mientras se programa, un
  cambio en la interfaz no ejecuta las pruebas del servidor.
- Los comandos quedan en `init.config.sh`. Puedes cambiarlos cuando quieras.


## Gastar menos tokens y tardar menos

El perfil decide cuánto se comprueba. Se cambia cuando quieras:

```bash
bash scripts/harness profile eco
```

| Perfil | Para qué | Qué comprueba |
|---|---|---|
| `eco` | Avanzar rápido con pocos tokens | Solo lo afectado por el cambio. No repite lo que ya pasó con el mismo código |
| `lite` | Proyectos pequeños | Pruebas, una vez al entregar y otra al revisar |
| `standard` | Uso general | Lo anterior y que compile |
| `full` | Pagos, datos personales, permisos | Todo: compilación, pruebas, lint, tipos, formato y auditoría |

Con los cuatro, la suite completa se ejecuta al integrar y al pasar a main. Eso es
lo que permite probar menos mientras se programa.

Para que eco se note:

1. **Separa las pruebas.** Con `FRONTEND_TEST_CMD` y `BACKEND_TEST_CMD`, un cambio
   en la interfaz no ejecuta las del servidor. `harness setup` lo hace solo si están
   en carpetas distintas. Sin separar, la entrega las ejecuta todas una vez. Ver [verification.md](verification.md#separar-las-pruebas-de-frontend-y-backend).
2. **Marca lo delicado.** `CRITICAL_PATHS="src/auth/* src/pagos/*"` aplica `full`
   solo a esas carpetas.
3. **Usa modelos pequeños para lo pequeño.** Ver [providers.md](providers.md#elegir-el-modelo-antes-de-lanzar-una-ronda).
4. **Pide features pequeñas.** Una que se prueba sola cuesta menos que una grande
   que vuelve tres veces de la revisión.

El ritmo exacto de cada rol está en [eco.md](eco.md).

## Rama de prueba y paso a main

Nadie trabaja directo en `main`. Vale para ti, para Claude Code y para cualquier
otro agente.

```bash
bash scripts/harness branch            # crea prueba/<fecha>, o vuelve a la que esté abierta
bash scripts/harness branch pagos      # crea prueba/pagos
bash scripts/harness publish           # prueba todo, te pregunta y lo pasa a main
```

- `branch` conserva los cambios que tengas sin guardar.
- `publish` une primero lo nuevo de `main`, ejecuta la suite completa sobre ese
  resultado y solo avanza `main` si pasa. Al terminar dice cómo deshacerlo.
- **Nunca hace `git push`.** Cuando quieras subirlo: `git push origin main`.
- Un commit directo en `main` se rechaza. Para que también se cumpla fuera de
  Claude Code, activa los hooks una vez en cada copia: `bash scripts/harness hooks`.
- **Para que GitHub también lo impida**, `bash scripts/harness protect`: nadie podrá
  borrar `main` ni reescribir su historia. Con `--pr`, además, solo entra por un pull
  request con el CI en verde, y `git push origin main` deja de funcionar. Usa tu sesión
  de `gh`, pregunta antes y se quita con `--off`. En un repositorio privado, GitHub
  puede pedir un plan de pago.
- Si tu rama principal tiene otro nombre, pon `MAIN_BRANCH="develop"` en
  `init.config.sh`. Para no usar esta protección, `PROTECT_MAIN=0`.

## Varios agentes a la vez con herdr

[herdr](https://herdr.dev) abre varios agentes en paralelo. El harness reparte las
features: cada una en su copia del proyecto, un agente la hace y **otro distinto**
la revisa.

La primera vez:

```bash
bash scripts/harness team doctor                    # qué falta por instalar o configurar
bash scripts/harness team quota all included 480    # confirmas que tienes cuota para 8 horas
bash scripts/harness team propose                   # escribe .claude/agent-team.md
```

Abre `.claude/agent-team.md`, marca los agentes que quieras y la aprobación. Abre
cada uno una vez en la carpeta y acepta confiar en ella.

Después, cada vez que haya specs aprobadas:

```bash
bash scripts/harness team plan      # qué puede empezar y qué espera
bash scripts/harness team run       # reparte, revisa, corrige e integra en la rama de prueba
```

| Si pasa esto | Significa |
|---|---|
| `run` termina con `0` | No queda nada que pueda avanzar solo |
| `run` termina con `3` | Te necesita: lee la última línea |
| Un agente se queda preguntando | Contéstale tú en su ventana |
| Se cortó la luz o cerraste la terminal | Repite `team run`: continúa donde estaba |

Compensa con dos o más features que no se tocan entre sí. Con una sola, el flujo
normal gasta menos. Los detalles están en [team-operations.md](team-operations.md).

## Qué hace cada cliente de IA

Usa los que tengas. Ninguno es obligatorio.

| Cliente | Se paga con | Buen uso | Preparación |
|---|---|---|---|
| Claude Code | Tu plan de Claude | Coordinar, tareas complejas y revisar | Iniciar sesión |
| Codex | Tu plan de ChatGPT | Implementar y revisar | Iniciar sesión |
| Antigravity (`agy`) | Tu cuenta de Google | Implementar o revisar con Gemini | Iniciar sesión y confiar en la carpeta |
| OpenCode | OpenCode Go | Varias tareas pequeñas a la vez con modelos baratos | [Modelos Go](providers.md#antigravity-opencode-go-y-kilo) |
| Kilo Code (opcional) | Lo que conectes a OmniRoute | Sumar otro agente con tus proveedores | [OmniRoute](#kilo-code-con-omniroute) |

**Tres OpenCode a la vez.** En `.claude/agent-team.md` marca `opencode`, `opencode2`
y `opencode3`, da un modelo distinto a cada uno en `docs/team-models.json` y pon
`TEAM_MODEL_ROUTING=1` en `init.config.sh`. Los tres gastan de la misma suscripción.
El ejemplo listo para copiar está en
[providers.md](providers.md#antigravity-opencode-go-y-kilo).

Un reparto que aprovecha bien las cuentas: OpenCode ×3 implementa lo pequeño,
Codex o Antigravity lo mediano, y Claude Code coordina y revisa lo delicado.

```bash
bash scripts/harness team quota                 # qué tiene cuota y cuánta
bash scripts/harness team quota refresh codex   # lectura real, sin gastar nada
bash scripts/harness team quota refresh agy
```

El harness nunca pasa a pago por uso por su cuenta. Si se acaba la cuota, para y lo dice.

## Kilo Code con OmniRoute

[OmniRoute](https://github.com/cheaper-inference/OmniRoute) es un programa local que
reparte las peticiones entre los proveedores que conectes y puede recortar los
registros largos antes de enviarlos. Aquí se usa **solo con Kilo Code**. OpenCode
sigue con su suscripción Go.

**Tú eliges si lo usas.** Viene desactivado, y sin él todo lo demás funciona igual:
Kilo no entra en el equipo y nadie te lo pide.

```bash
bash scripts/harness omniroute        # si está activo y qué falta
bash scripts/harness omniroute on     # usarlo en este proyecto
bash scripts/harness omniroute off    # dejar de usarlo
```

Compensa si tienes proveedores que no usas desde otro agente, o si te quedas sin
cuota a menudo. Con Claude Code, Codex, Antigravity u OpenCode Go y cuota de sobra,
no lo necesitas.

**Para prepararlo, una vez:**

1. Instala los dos: `npm install -g omniroute @kilocode/cli` y
   `herdr integration install kilo`.
2. Arráncalo solo para tu equipo y con clave obligatoria:

   ```bash
   OMNIROUTE_SERVER_HOST=127.0.0.1 REQUIRE_API_KEY=true omniroute
   ```

   Sin esas dos variables, cualquiera en tu wifi podría gastar tus cuentas.
3. Abre `http://localhost:20128`, conecta tus proveedores, crea una clave de API y
   **activa la compresión RTK**. Viene apagada, y sin ella no ahorra nada.
4. Actívalo y guarda la clave. Te la pide sin mostrarla y no queda en el proyecto:

   ```bash
   bash scripts/harness omniroute on
   bash scripts/harness omniroute key
   ```

5. Marca `kilo` en `.claude/agent-team.md` y declara su cuota con
   `bash scripts/harness team quota kilo included 480`.

No hace falta elegir modelos: OmniRoute reparte solo. Para fijarlos, añade `kilo` a
`docs/team-models.json`.

**Cada día:** deja OmniRoute abierto y comprueba que responde con
`bash scripts/harness omniroute check`.

**Cómo saber si ahorra:** su panel muestra los tokens antes y después de recortar.
Lo que recorta y sus riesgos están en [providers.md](providers.md#antigravity-opencode-go-y-kilo).

## Obsidian

Sirve para dos cosas: ver el proyecto como notas enlazadas y enseñar a los agentes
lo que no está en el código. Los agentes no necesitan que esté abierto.

```bash
bash scripts/harness context --obsidian
```

Después, en Obsidian, *Abrir carpeta como bóveda* y elige la raíz del proyecto.

| Abre | Para |
|---|---|
| `docs/INDICE.md` | Llegar a cualquier feature, nota o documento |
| `docs/tablero.base` | Ver las specs, las notas y los informes en tablas |
| `docs/notas/` | Escribir lo que costó averiguar |

**El ahorro viene de las notas.** Escribe una cuando un agente se equivoque dos
veces en lo mismo: "La pasarela rechaza importes con más de dos decimales". El
siguiente que toque esos archivos la recibe sin buscarla. Puedes pedírselo:
"guárdalo como nota".

```bash
bash scripts/harness context pagos      # lo que recibirá un agente al trabajar en pagos
```

El formato y los enlaces están en [obsidian.md](obsidian.md).

## Mapas: graphify, archify y diagramas

| Quieres | Herramienta | Orden |
|---|---|---|
| Que la IA encuentre código sin leerlo todo | graphify | `bash scripts/project-maps graph` |
| Ver cómo está hecho el código | archify | `bash scripts/project-maps render` |
| Ver qué tecnologías usa | stack-diagram | `bash scripts/project-maps stack` |
| Explicar cómo funciona el sistema a cualquiera | diagram-design (incluida) | `bash scripts/project-maps flow` |

- **graphify** se instala con `uv tool install graphifyy`. Lee solo código, en tu
  máquina y sin modelos. Actualízalo al cerrar cada feature.
- **archify y stack-diagram** son opcionales. Pide al agente "instala archify con la
  skill docs-project-maps": lo fija a una versión revisada.
- **Los diagramas se piden hablando:** "haz un diagrama de cómo funciona una
  reserva". Nadie los dibuja si no los pides, porque cuestan tokens. Quedan en `docs/maps/` como páginas que se abren sin conexión.

`bash scripts/project-maps doctor` dice qué falta y `status`, qué está atrasado.

## Formato del código

Cada archivo que escribe Claude Code se formatea solo. Usa oxfmt en web y el
formateador oficial en los demás lenguajes (ruff, gofmt, rustfmt…).

```bash
bash scripts/format             # formatea el proyecto
bash scripts/format --tools     # qué formateadores hay y cuáles faltan
```

Para que un archivo sin formato bloquee la entrega, pon
`FORMAT_CMD="bash scripts/format --check"` en `init.config.sh`.

## Skills

Son instrucciones que el agente carga solo cuando le hacen falta. No tienes que
llamarlas. Estas se piden más a menudo:

| Di esto | Usa |
|---|---|
| "Quiero hacer una app de…" | `harness-product-design` y `harness-stack-advisor` |
| "¿Qué stack me conviene?" o "quiero migrar de X a Y" | `harness-stack-advisor` |
| "Busca skills para este proyecto" | `harness-stack-skills`: diseño, frontend, backend, datos y seguridad, según tu stack |
| "¿Qué librería de componentes uso?" | `harness-ui-library` |
| "Hazlo lo más simple posible" | `ponytail`: reutiliza lo que hay antes de escribir más |
| "Arregla solo esto" | `harness-cambio-minimo` |
| "Arranca la app y comprueba que funciona" | `harness-app-check`: guarda en `docs/arranque.md` cómo se arranca |
| "Esto falla y no sé por qué" | `systematic-debugging` |
| "Revisa esta pantalla" | `improve-ui`, `fixing-accessibility` |
| "Hay una vulnerabilidad" | `security-vuln-patch` |

Ninguna se instala sin que marques su casilla en `.claude/stack-profile.md`. Cada una
ocupa contexto: `bash scripts/harness skills audit` dice cuánto. El catálogo está en
[.claude/skills/README.md](../.claude/skills/README.md).

Si usas Codex o Antigravity, `bash scripts/harness skills sync-clients` les copia
las skills a `.agents/skills/`. Si cambiaste una copia, la conserva y te avisa.

## Desplegar, cuando toque

Mientras desarrollas no se crean `Dockerfile`, imágenes ni publicaciones, porque
alargan cada vuelta sin aportar nada todavía. Se compila y se prueba en tu máquina.
Una base de datos en local con `docker compose up -d` sí está permitida.

Cuando quieras publicar:

1. Pon `DEPLOY_ENABLED=1` en `init.config.sh`.
2. Dile al agente dónde quieres desplegar. Sigue `shipping-and-launch`: lista
   previa, vigilancia y cómo volver atrás.
3. El despliegue y el `git push` los autorizas tú.

Si tu proyecto ya tenía `Dockerfile`, se conserva y se puede editar.

## Permisos

Claude Code aplica tres capas. Cada una cubre lo que la anterior no ve.

| Capa | Qué hace | Límite |
|---|---|---|
| **Reglas** (`.claude/settings.json`) | Impide leer `.env`, claves y `~/.ssh`. Pregunta antes de `git push`, `git reset --hard`, declarar cuota o pasar a main | Compara el texto de la orden |
| **Guardián** (`.claude/hooks/guard`) | Revisa cada orden completa: secretos por cualquier vía, skills sin revisar, push forzado, commits en main e imágenes durante el desarrollo | Una orden ofuscada puede pasar |
| **Sandbox** | El sistema operativo impide leer `.env` y escribir fuera del proyecto, y limita la red a npm, GitHub, PyPI y OSV | En Linux necesita `bubblewrap` y `socat`. En Windows nativo no existe |

- **En Linux, instala el sandbox:** `sudo apt install bubblewrap socat`. Si falta,
  Claude Code arranca sin él y sin avisar. `./init.sh` sí lo avisa, y `/sandbox`
  dentro de Claude Code muestra su estado.
- **Con otros agentes** protegen los hooks de Git: `bash scripts/harness hooks`.
  Rechazan secretos, skills sin registrar, push forzado, commits en main y el primer
  `Dockerfile`. Si ya tenías hooks propios, los conserva: llama a los de `.githooks/`
  desde los tuyos.
- **Si el sandbox bloquea algo legítimo**, añade el dominio a
  `sandbox.network.allowedDomains` o la ruta a `sandbox.filesystem.allowWrite`. No lo
  desactives.
- **`agent-team` y algunas órdenes de `project-maps` corren fuera del sandbox**
  porque necesitan herdr o Chrome. Cada agente lanzado lleva sus protecciones.
- **Si el agente espera un permiso**, el hook `.claude/hooks/notify` avisa en el escritorio
  a los pocos segundos (`notify-send` en Linux, `osascript` en macOS). Para recibirlo en
  el teléfono, activa Remote Control y, en `/config`, **Push when actions required**.
- **En una empresa**, repite estas reglas en los *managed settings* de Claude Code
  para que nadie pueda quitarlas en su equipo.

Para comprobar el proyecto al abrir cada sesión, añade a `"hooks"` en
`.claude/settings.json`:

```jsonc
"SessionStart": [
  { "hooks": [ { "type": "command", "command": "./init.sh --harness-only" } ] }
]
```

## Si algo falla

| Mensaje o síntoma | Qué hacer |
|---|---|
| "estás en main" | `bash scripts/harness branch`. Tus cambios se conservan |
| "TEST_CMD vacío" o "Verde sin: test" | Rellena `TEST_CMD` en `init.config.sh` |
| La prueba pasa pero dice que falta el informe | Tu comando debe escribir en `$HARNESS_TEST_REPORT`. Ejemplos en [verification.md](verification.md#acreditar-pruebas-obligatorias) |
| "no se construyen imágenes durante el desarrollo" | Es a propósito. Ver [Desplegar](#desplegar-cuando-toque) |
| El equipo no arranca | `bash scripts/harness team doctor` y `team quota` |
| OmniRoute no responde | Arráncalo con la orden de [su apartado](#kilo-code-con-omniroute), o desactívalo con `bash scripts/harness omniroute off` |
| Una spec aprobada vuelve a pedir aprobación | Sus requisitos cambiaron después de aprobarla. Revísala y márcala otra vez |
| Falta poco disco | `bash scripts/harness team inventory` y después `team cleanup`. Solo borra copias ya integradas |
| Aparece un archivo `.harness-new` | La actualización y tú cambiasteis lo mismo. Une los dos y borra ese archivo |
| Tarda demasiado | `bash scripts/harness report` dice en qué se va el tiempo |
