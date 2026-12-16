---
name: harness-ui-library
description: Find and compare the best UI component libraries (Material UI, shadcn/ui, Mantine, Vuetify, Nuxt UI, Angular Material, Bootstrap, daisyUI…) for the frontend framework this project chose, let the human pick one, several or none, record the choice in docs/stack.md §5.1, and then get an agent skill (or official AI docs) for each chosen library. Stops for human approval and never installs. Use once the frontend framework is decided, when init.sh says the UI has no component library decided, before adding or replacing a component library, or when asked which component library to use.
---

# harness-ui-library

Ejecuta el `leader`. Propone librerías de componentes para el framework de
frontend que eligió el humano, **él elige** (una, varias o ninguna) y después
busca la skill de cada una para que los agentes la usen bien.

**No instala nada:** la librería entra al código con una feature normal
(spec → gate → TDD) y su skill, por el gate de `harness-stack-skills`.

Archivo de apoyo: `libraries.md`, candidatas por framework, señales de alerta
y qué skill o documentación para IA tiene cada una.

## Cuándo se ejecuta

| Disparador | Qué hacer |
|---|---|
| `harness-stack-advisor` propone un stack con interfaz | Fase 1 para el framework recomendado, en la misma propuesta de `docs/stack.md` |
| El humano eligió otro framework distinto del recomendado | Fase 1 de nuevo: las candidatas dependen del framework |
| `./init.sh` avisa "sin librería de componentes decidida" | Fase 1 |
| El humano marcó su elección en `docs/stack.md` §5.1 | Fase 2 |
| Añadir o cambiar de librería | Fase 1. Cambiar una que ya se usa es una migración: `harness-stack-advisor`, Modo C |

Sin framework decidido no hay nada que comparar: primero `harness-stack-advisor`.
Si el proyecto no tiene interfaz, no se ejecuta.

## Reglas

1. **Elige el humano.** Recomienda una opción y di por qué, pero enseña las demás.
   "Ninguna" (componentes propios) es una respuesta válida.
2. **La librería no decide el aspecto.** Lo decide `docs/visual-direction.md`.
   Una librería que no se puede adaptar a tokens propios puntúa bajo.
3. **Verifica, no recuerdes.** `libraries.md` es un punto de partida con fecha:
   versión, licencia y mantenimiento se comprueban en el momento. Una librería
   puede cambiar de licencia entre dos versiones mayores.
4. **Lo que ya está, se respeta.** Si `bash scripts/detect-stack --report`
   muestra una librería (categoría `ui`), conservarla es la primera opción.

---

## Fase 1 — Comparar y proponer

### 1. Reunir el contexto

- **Framework y versión:** `docs/stack.md` §5 y `bash scripts/detect-stack --report`.
- **Qué necesita el producto:** `docs/product.md` §4 (tareas clave) y §8
  (superficies). Tradúcelo a componentes: tablas con muchos datos, calendarios,
  formularios largos, gráficas, editor de texto, navegación móvil.
- **Aspecto:** `docs/visual-direction.md`, si ya está aprobado.

Pregunta **solo lo que falte**, en una tanda de como máximo 4 preguntas con tu
recomendación:

- ¿Aspecto propio, o sirve un estilo ya hecho (Material, Ant Design, Bootstrap)?
- ¿Tailwind, o CSS sin Tailwind?
- ¿Qué componentes complejos hacen falta seguro?
- ¿Alguna restricción de licencia? (si alguna candidata no es de código abierto)

### 2. Reunir candidatas

1. Toma las de `libraries.md` para ese framework. Descarta las que no encajan
   con las respuestas.
2. Haz una búsqueda (`best <framework> component library <año>`) por si hay una
   nueva que merezca entrar. Con React, mira también el directorio de UI Skills
   ([ui-skills.com/components](https://www.ui-skills.com/components)): librerías,
   primitivas, movimiento y piezas sueltas, con para qué sirve cada una. Para
   otros frameworks trae muy poco. Entra solo la que supere el paso 3.
3. Si no hay red, propón solo las de `libraries.md`, marca las señales como
   "sin verificar" y no las des por buenas.

### 3. Verificar cada una

```bash
pnpm view <paquete> version license deprecated peerDependencies time.modified
```

**Descarta** la que cumpla una de estas, y dilo en la propuesta:

- No admite la versión del framework del proyecto (`peerDependencies`).
- Está deprecada, en beta o rc, o sin releases en más de 12 meses.
- No funciona con pnpm.

**No la descartes, pero avisa** si su licencia no es de código abierto o exige
clave: di quién puede usarla gratis y quién paga. Nunca la recomiendes sin que
el humano confirme que cumple las condiciones.

### 4. Puntuar (sobre 100)

| Criterio | Puntos | Qué mira |
|---|---|---|
| Encaje con el framework | 20 | Soporte oficial de la versión usada; SSR o Server Components si el proyecto los usa |
| Accesibilidad | 20 | Teclado, foco y ARIA resueltos y documentados (`docs/visual-direction.md` §8) |
| Adaptación al diseño propio | 20 | Tema por tokens o variables CSS; desactivar sus valores por defecto sin pelearse con ella |
| Cobertura | 15 | Trae los componentes del paso 1 sin sumar otra librería |
| Mantenimiento y licencia | 15 | Releases recientes, organización detrás, licencia abierta |
| Apoyo para la IA | 10 | 10 con skill que pasa la revisión · 7 con MCP o `llms.txt` oficial · 3 solo con documentación web |

Puntúa con evidencia. Lo que no puedas comprobar vale 0 y se anota.

### 5. Proponer

Deja **entre 3 y 4** opciones, que difieran de verdad (un kit con estilo, una que
se copia al proyecto, unas primitivas sin estilo…), más "ninguna". Escríbelas en
`docs/stack.md` §5.1 y enséñalas en el chat con este formato:

```
Para <framework> <versión>, según lo que necesita el producto (<componentes clave>):

1. <Librería> — 88/100 · recomendada
   Encaja porque…  ·  Pega: …  ·  Para la IA: skill oficial `<nombre>`
2. …
0. Ninguna — componentes propios. Solo si la interfaz es muy pequeña.

¿Cuál prefieres? Puedes elegir una, varias o ninguna.
```

**Si `docs/stack.md` no tiene §5.1** (proyecto anterior a esta decisión:
`--upgrade` no toca ese archivo porque es tuyo), añádelo antes de proponer:
`ui_library: pending` en el frontmatter y, después de §5, esto con tus filas:

```markdown
### 5.1 Librería de componentes

| Elegir | Librería · versión · licencia | Tipo | Puntuación | A favor | En contra | Apoyo para la IA |
|---|---|---|---|---|---|---|
| [ ] | Ninguna: componentes propios | — | — | | | — |

- Si eliges varias, para qué se usa cada una:
- [ ] Librería elegida por humano (fecha: ____-__-__) ← AAAA-MM-DD
```

**Si elige varias**, comprueba que se complementan:

| Combinación | Qué decir |
|---|---|
| Una base + piezas sueltas (avisos, gráficas, tabla de datos) | Bien: es lo normal |
| Primitivas sin estilo + Tailwind | Bien |
| Dos kits con estilo (p. ej. Material UI y Ant Design) | Avisa: dos sistemas visuales, más peso y componentes repetidos, en contra de C9. Pregunta qué falta en la primera y ofrece una pieza suelta. Si el humano insiste, anota el motivo y para qué se usa cada una |
| Cada una en una app distinta de un monorepo | Bien: anota qué app usa cuál |

### 6. Parar

Ejecuta `./init.sh --harness-only` y **para**. Informa:
`"librerías propuestas → docs/stack.md §5.1"`. El humano marca la casilla de las
que quiere (o "Ninguna") y la línea "Librería elegida por humano" con la fecha.
Ningún agente marca esas casillas, aunque el humano haya dicho su elección en el
chat: en ese caso, recuérdale qué filas debe marcar.

---

## Fase 2 — Tras la elección

1. **Registrar.** En `docs/stack.md`: `ui_library:` en el frontmatter con los
   nombres que da `detect-stack` separados por comas (`mantine`, `shadcn`…) o
   `none`, y la fila "Librería de componentes" de §5 con la versión exacta.
2. **Conseguir la skill de cada librería.** Ejecuta `harness-stack-skills`
   Fase 1 con cada elegida como tecnología, evidencia
   `declarado: docs/stack.md §5.1`. Parte de `libraries.md` §Skills de
   librerías. Pasa por la misma revisión, puntuación y casilla que cualquier
   otra. **Una por librería** salvo motivo claro.
3. **Si ninguna skill pasa la revisión**, no instales una dudosa. En este orden:
   1. El servidor MCP oficial de la librería, en la sección de MCP del perfil
      (también necesita aprobación).
   2. Su `llms.txt` oficial.
   3. Su documentación web, en la versión que usa el proyecto.
4. **Dejar las reglas de uso** en `docs/conventions.md`, para todos los agentes:
   - Librería y versión, y qué skill, MCP o `llms.txt` consultar **antes** de
     escribir un componente.
   - Se usa el componente de la librería antes de crear uno propio.
   - Los valores salen de los tokens de `docs/visual-direction.md`, aplicados en
     el tema de la librería, no componente a componente.
   - Con dos librerías, para qué se usa cada una.
5. **Llevarla al código.** Añade su instalación (`pnpm add`, versión exacta, y
   el CLI de la librería como dependencia de desarrollo si lo tiene) a la
   feature que toque y que aún esté `pending`: `sistema-de-diseno` si existe o
   se va a crear (allí se conecta el tema con los tokens), o
   `bootstrap-proyecto`. Si las dos están cerradas, crea
   `libreria-<nombre>` como `pending` y sincroniza `STATUS.md`.
6. Al cerrar esa feature, vuelve a escribir el `fingerprint` de `docs/stack.md`
   y del perfil de skills: la librería ya aparece en los manifiestos.
7. Ejecuta `./init.sh --harness-only`.

## Cómo lo usan los demás agentes

- **implementer:** consulta la skill o documentación indicada en
  `docs/conventions.md` y usa la API de la versión instalada, no la que recuerda.
- **reviewer:** en C9, que no haya una segunda librería sin elegir en §5.1; en
  C11, que los componentes usen el tema con los tokens del proyecto y no el
  aspecto por defecto de la librería.
