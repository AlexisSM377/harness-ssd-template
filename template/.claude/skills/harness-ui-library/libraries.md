# Librerías de componentes por framework

Material de apoyo de `harness-ui-library`. Versiones, licencias y fechas
comprobadas en npm el **2026-12-15**. Es un **punto de partida**: vuelve a
verificar antes de proponer (`SKILL.md`, Fase 1, paso 3). Edítalo por proyecto
si tu equipo prefiere otras.

**Tipos**

- **Kit con estilo:** componentes listos con aspecto propio. Rápido, pero hay que adaptarlo a los tokens.
- **Copiada al proyecto:** el código del componente pasa a ser tuyo. Máximo control; las actualizaciones las llevas tú.
- **Primitivas sin estilo:** comportamiento y accesibilidad; el aspecto lo pones tú.
- **Solo CSS:** clases. Sirve con cualquier framework o con HTML del servidor, pero el comportamiento (foco, teclado) queda a tu cargo.

## React (Next.js, Vite, Remix, Astro con React, Electron, Tauri)

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| shadcn/ui | CLI `shadcn` 4.24 · MIT | Copiada al proyecto | Tailwind y aspecto propio | Su aspecto por defecto es muy reconocible: cambia los tokens desde el principio |
| Mantine | `@mantine/core` 9.9 · MIT | Kit con estilo | Paneles y apps con muchos formularios, fechas y componentes, sin Tailwind | La versión 9 pide React 19.2 o superior |
| Material UI | `@mui/material` 9.6 · MIT | Kit con estilo | Equipos que ya lo conocen o quieren Material Design | Aspecto Material muy marcado. Parte de la tabla avanzada (MUI X) es de pago |
| Ant Design | `antd` 6.7 · MIT | Kit con estilo | Herramientas internas con tablas y formularios densos | Difícil de alejar de su estilo |
| Chakra UI | `@chakra-ui/react` 3.38 · MIT | Kit con estilo | Temas por tokens y *recipes* sin Tailwind | Usa Emotion: en Next.js, componentes de cliente |
| HeroUI | `@heroui/react` 3.2 · Apache-2.0 | Kit con estilo | Aspecto cuidado sobre Tailwind 4 | Exige React 19 y Tailwind 4 |
| Base UI | `@base-ui/react` 1.9 · MIT | Primitivas sin estilo | Sistema de diseño propio desde cero | El paquete anterior, `@base-ui-components/react`, está deprecado |
| React Aria | `react-aria-components` 1.23 · Apache-2.0 | Primitivas sin estilo | Accesibilidad e idiomas exigentes | Más trabajo inicial |
| Radix | `radix-ui` 1.8 · MIT | Primitivas sin estilo | Ya lo usas, o usas shadcn/ui sobre Radix | — |

**Con cautela:** `react-bootstrap` (2.10.10, último release en 2025-05, más de
12 meses: señal de alerta). Para Bootstrap en React, valora usar solo su CSS.

## Vue y Nuxt

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| Nuxt UI | `@nuxt/ui` 4.13 · MIT | Kit con estilo | Nuxt o Vue con Tailwind 4; muy adaptable por tokens | Exige Tailwind 4 |
| Vuetify | `vuetify` 4.4 · MIT | Kit con estilo | Material Design y catálogo muy amplio | Aspecto Material marcado |
| shadcn-vue | CLI `shadcn-vue` 2.9 · MIT | Copiada al proyecto | Tailwind y aspecto propio | Las actualizaciones las llevas tú |
| Element Plus | `element-plus` 2.14 · MIT | Kit con estilo | Paneles internos de escritorio | Menos cuidado en móvil |
| Quasar | `quasar` 2.36 · MIT | Kit con estilo | Una sola base para web, móvil y escritorio | Es casi un framework: afecta al build, decídelo con el stack |
| Naive UI | `naive-ui` 2.45 · MIT | Kit con estilo | TypeScript y temas por código, sin Tailwind | Equipo pequeño detrás |
| Reka UI | `reka-ui` 2.12 · MIT | Primitivas sin estilo | Sistema de diseño propio | — |
| PrimeVue | `primevue` 5.0 · **comercial** | Kit con estilo | Catálogo enorme de componentes de datos | **Licencia:** ver abajo |

## Angular

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| Angular Material | `@angular/material` 22.3 · MIT | Kit con estilo | Opción oficial; sigue las versiones de Angular. Su CDK da primitivas sin estilo | Aspecto Material; se adapta con sus tokens |
| NG-ZORRO | `ng-zorro-antd` 22.2 · MIT | Kit con estilo | Herramientas internas con estilo Ant Design | Difícil de alejar de su estilo |
| spartan/ui | `@spartan-ng/brain` 1.11 · MIT | Copiada al proyecto, sobre primitivas | Tailwind 4 y aspecto propio (estilo shadcn) | Comunidad más pequeña |
| ng-bootstrap | `@ng-bootstrap/ng-bootstrap` 21.0 · MIT | Kit con estilo | Proyectos que ya usan Bootstrap 5 | Comprueba qué versión admite tu Angular |
| PrimeNG | `primeng` 22.1 · **comercial** | Kit con estilo | Catálogo enorme de componentes de datos | **Licencia:** ver abajo |

## Svelte y SvelteKit

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| shadcn-svelte | CLI `shadcn-svelte` 1.8 · MIT | Copiada al proyecto | Svelte 5, Tailwind y aspecto propio | Las actualizaciones las llevas tú |
| Skeleton | `@skeletonlabs/skeleton` 5.0 · MIT | Kit con estilo | Temas por tokens sobre Tailwind 4 | — |
| Flowbite Svelte | `flowbite-svelte` 1.33 · MIT | Kit con estilo | Páginas y paneles rápidos con Tailwind 4 | Último release en 2026-04: comprueba su ritmo |
| Bits UI | `bits-ui` 2.24 · MIT | Primitivas sin estilo | Sistema de diseño propio en Svelte 5 | — |

**Descartada:** `@melt-ui/svelte` (último release en 2025-03).

## Cualquier framework y HTML del servidor (Astro, Solid, Django, Rails, Laravel, Phoenix)

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| daisyUI | `daisyui` 5.8 · MIT | Solo CSS | Ya hay Tailwind 4 y quieres componentes por clases y temas | Sin JavaScript: foco y teclado de menús y diálogos quedan a tu cargo |
| Bootstrap | `bootstrap` 5.3 · MIT | Solo CSS, con JS opcional | Sin Tailwind, páginas clásicas o equipo que ya lo conoce | La 6 está en alfa: no la uses todavía. Su aspecto por defecto es muy reconocible |
| Flowbite | `flowbite` 5.0 · MIT | Solo CSS, con JS | Tailwind con algo de comportamiento incluido | Comprueba qué bloques son de pago |

## Móvil (React Native, Expo)

| Librería | Paquete · versión · licencia | Tipo | Encaja cuando | Ojo con |
|---|---|---|---|---|
| React Native Paper | `react-native-paper` 5.15 · MIT | Kit con estilo | Material Design en Android e iOS | En iOS se nota Material |
| gluestack-ui | `@gluestack-ui/core` 5.0 · MIT | Copiada al proyecto | Clases de Tailwind en móvil | El paquete `@gluestack-ui/themed` es de la generación anterior |
| Tamagui | `tamagui` 3.3 · MIT | Kit con estilo | Compartir componentes entre web y móvil | Configuración inicial más larga |
| HeroUI Native | `heroui-native` 1.1 · Apache-2.0 | Kit con estilo | Aspecto cuidado, React Native 0.81 o superior | Versión 1 reciente |

**Flutter** ya trae Material y Cupertino: no propongas otra salvo que el producto lo pida.

## Licencia de PrimeVue y PrimeNG

Desde PrimeVue 5 y PrimeNG 22 (las versiones 21.1 de PrimeNG ya la llevan) **no
son de código abierto**. Piden una clave de licencia. Según el `LICENSE.md` de
los paquetes, la licencia gratuita es para quien cumpla **todo** esto: menos de
1 M USD de ingresos anuales, menos de 5 desarrolladores, menos de 10 empleados
y menos de 3 M USD de inversión; también para particulares, estudiantes y
entidades sin ánimo de lucro. Se renueva cada año. El resto paga por
desarrollador. PrimeVue 4 (4.5.5) es la última rama MIT.

No las recomiendes sin que el humano confirme que cumple las condiciones.

---

## Skills de librerías

Revisión **preliminar** del 2026-12-15: auditorías de skills.sh, licencia, último
cambio, versión que cubre y búsqueda de patrones de riesgo en todos sus archivos.
**No sustituye** la lectura completa que exige `harness-stack-skills` (paso 7):
hazla antes de proponer cualquiera.

### Proponibles

| Librería | Skill (nombre a instalar) | Repositorio · ruta · revisión · licencia | Puntuación | Señales | Notas |
|---|---|---|---|---|---|
| Nuxt UI | `nuxt-ui` | [nuxt/ui](https://github.com/nuxt/ui) · `skills/nuxt-ui` · `5ae19904d6bc81ff0eb1edbc516cdd8e161c1074` · MIT | 94 = O30 A20 I16 E8 M10 Aj10 | 21.1K inst · 7.1K★ · pass/pass/pass · 2026-12 | Solo Markdown. Cubre la 4. Recomienda su MCP, pero pide no configurarlo sin el humano |
| Chakra UI | `chakra-ui-builder` | [chakra-ui/chakra-ui](https://github.com/chakra-ui/chakra-ui) · `skills/chakra-ui-builder` · `293136e2a890547e88bb65cf7b3edac71842dd07` · MIT | 88 = O30 A20 I12 E10 M6 Aj10 | 5.9K inst · 40.8K★ · pass/pass/pass · 2026-04 | Solo Markdown. Cubre la 3. Usa `npx @chakra-ui/cli`: añádelo como dependencia de desarrollo |
| Material UI | `material-ui-theming` | [mui/material-ui](https://github.com/mui/material-ui) · `skills/material-ui-theming` · `fc88275f4206dc30bae7555552dfec4376e4398f` · MIT | 86 = O30 A20 I6 E10 M10 Aj10 | 849 inst · 99.5K★ · pass/pass/pass · 2026-11 | Solo Markdown. Cubre la 9. La más útil para llevar los tokens del proyecto al tema |
| Material UI | `material-ui-styling` | [mui/material-ui](https://github.com/mui/material-ui) · `skills/material-ui-styling` · `fc88275f4206dc30bae7555552dfec4376e4398f` · MIT | 82 = O30 A20 I6 E10 M6 Aj10 | 920 inst · 99.5K★ · pass/pass/pass · 2026-06 | Cuándo usar `sx`, `styled` o el tema. Complementa a la anterior; el mismo repositorio tiene `material-ui-nextjs` y `material-ui-tailwind` |
| daisyUI | `daisyui` | [saadeghi/daisyui](https://github.com/saadeghi/daisyui) · `skills/daisyui` · `6b542047b900ec4c5a864c8397afc7486883b8be` · MIT | 84 = O30 A8 I16 E10 M10 Aj10 | 15.4K inst · 43.2K★ · pass/pass/**warn** (Snyk) · 2026-11 | Solo Markdown. Cubre la 5. Lee el informe de Snyk. Su descripción pide usarse en todo HTML o JSX. Trae `SKILL.md` internos (`install/`, `usage/`…): son guías suyas, no skills mal anidadas |
| Mantine 9 | `mantine-form` | [mantinedev/skills](https://github.com/mantinedev/skills) · `skills/mantine-form` · `607846dbc328b6ddc85106d8aad3c080f9f57a1d` · MIT | 82 = O30 A20 I12 E0 M10 Aj10 | 3.2K inst · 70★ · pass/pass/pass · 2026-10 | **Usa esta revisión, no la última:** desde 2026-12-04 el repositorio documenta Mantine 10, aún en alfa. Las auditorías son de la versión actual: lee entera la fijada |
| Tamagui | `tamagui` | [tamagui/tamagui](https://github.com/tamagui/tamagui) · `skills/tamagui` · `1d5e750ec5a17c97843613d86c916bad44ec900e` · MIT | 82 = O30 A20 I6 E10 M6 Aj10 | 640 inst · 14.3K★ · pass/pass/pass · 2026-09 | Solo Markdown. Cubre la 3. Usa `npx tamagui`: añade el CLI como dependencia de desarrollo |

### Rechazadas (usa la alternativa)

| Skill | Motivo | Alternativa para la IA |
|---|---|---|
| `shadcn-ui/ui` (`shadcn`) | Auditoría `fail` en Socket y `warn` en Snyk. Ejecuta `npx shadcn@latest` (sin versión fijada) solo con cargarse | MCP oficial del CLI `shadcn`, o [llms.txt](https://ui.shadcn.com/llms.txt) |
| `unovue/shadcn-vue` (`shadcn-vue`) | Auditoría `fail` en Gen Agent Trust Hub. También ejecuta `npx …@latest` al cargarse | [llms.txt](https://www.shadcn-vue.com/llms.txt) |
| `huntabyte/shadcn-svelte` (`shadcn-svelte`) | Auditorías en `pass`, pero se concede permiso (`allowed-tools`) para ejecutar `shadcn-svelte@latest` sin preguntar y sin versión fijada | [llms.txt](https://shadcn-svelte.com/llms.txt) |
| `heroui-inc/heroui` (`heroui-react`, `heroui-native`, `heroui-theming`) | Auditoría `fail` en Gen Agent Trust Hub | MCP oficial `@heroui/react-mcp`, o [llms.txt](https://heroui.com/llms.txt) |
| `ant-design/ant-design-cli` (`antd`) y `ant-design/antd-skill` | Piden instalar y actualizar un CLI global sin versión fijada (`npm install -g`) | `@ant-design/cli` como dependencia de desarrollo, o [llms.txt](https://ant.design/llms.txt) |
| `onmax/nuxt-skills` (`reka-ui`) | Auditoría `fail` en Gen Agent Trust Hub | [llms.txt](https://reka-ui.com/llms.txt) |
| `gluestack/agent-skills` (`gluestack-ui-v5`) | Trabaja con `gluestack-ui@latest` y `@alpha`; 1 estrella en su repositorio | [llms.txt](https://gluestack.io/llms.txt) |
| `twbs/bootstrap` (`bootstrap-component`, `bootstrap-vite`…) | Son para Bootstrap 6, que está en alfa | Documentación de la [5.3](https://getbootstrap.com/docs/5.3/). Su `llms.txt` ya describe la 6 |
| `primefaces/primeui-plugins` | Sin licencia declarada en el repositorio | Documentación web |
| `emilkowalski/skills` (`pick-ui-library`) | Auditorías en `pass`, pero solapa con esta skill: solo React, una única opción sin comparar y la instala directamente | Esta skill |

### Sin skill oficial

| Librería | Para la IA |
|---|---|
| Mantine (componentes y tema) | MCP oficial `@mantine/mcp-server` o [llms.txt](https://mantine.dev/llms.txt). `mantine-ui` y `mantine-theming` son para la 10 |
| Vuetify | MCP oficial `@vuetify/mcp` o [llms.txt](https://vuetifyjs.com/llms.txt). La skill `vuetify0` es de otra librería (`@vuetify/v0`, primitivas) |
| Base UI · React Aria | [llms.txt](https://base-ui.com/llms.txt) · [llms.txt](https://react-aria.adobe.com/llms.txt) |
| Element Plus · Quasar · Naive UI | [llms.txt](https://element-plus.org/llms.txt) · [llms.txt](https://quasar.dev/llms.txt) · [llms.txt](https://www.naiveui.com/llms.txt) |
| Angular Material · NG-ZORRO | Documentación en [material.angular.dev](https://material.angular.dev) · [llms.txt](https://ng.ant.design/llms.txt) |
| Skeleton · Bits UI | [llms.txt](https://www.skeleton.dev/llms.txt) · [llms.txt](https://bits-ui.com/llms.txt) |
| React Native Paper · Flowbite · Radix | Documentación web |

Para una librería que no esté aquí, busca con
`npx skills find <librería>` y `<sitio-oficial>/llms.txt`. Un `llms.txt` que
devuelve HTML no existe: es la página de la web.
