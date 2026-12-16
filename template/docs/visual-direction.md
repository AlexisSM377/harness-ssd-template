---
harness: visual-direction # marca del harness: no la quites (init.sh solo lee este documento si la tiene)
status: pending       # pending | proposed | approved | skipped (el humano decidió no definirla) | not-applicable (sin interfaz)
direction: none       # nombre corto de la dirección elegida («actual» si se documentó la existente)
updated: YYYY-MM-DD
---

# Dirección visual — {{PROJECT_NAME}}

> La identidad visual de este proyecto, elegida por el humano entre 2 o 3
> propuestas. La escribe la skill `harness-product-design` (Fase 2) a partir
> de `docs/product.md`. El `implementer` la sigue en toda feature con interfaz
> y el `reviewer` la verifica (CHECKPOINTS C11).
>
> Si el proyecto ya tiene marca o sistema de diseño (Figma, guía de marca,
> librería de componentes propia), se documenta aquí en vez de inventar otro.

## 1. Concepto

- **En una frase:** <qué debe sentir quien lo usa y de dónde sale la idea: el
  mundo del producto y de sus usuarios, no otra app>
- **Elemento memorable:** <la única cosa en la que se gasta la audacia; el resto, sobrio>

## 2. Direcciones consideradas

| Dirección | Idea | Decisión |
|---|---|---|
| | | elegida / descartada porque… |

## 3. Tokens

- **Archivo de tokens:** <ruta, p. ej. `src/styles/tokens.css` o el `@theme` de Tailwind>.
  Es el único sitio donde se escriben valores; el reviewer lo excluye al
  buscar valores sueltos.
- **Valores por defecto del framework:** desactivados, para que un color o
  tamaño fuera del sistema no exista (en Tailwind v4, `--color-*: initial`
  dentro de `@theme`; en otros, un tema propio completo o una regla de lint).

Los componentes usan solo estos tokens: ningún color, fuente o tamaño suelto.

### Color

| Token | Valor | Uso |
|---|---|---|
| `--color-bg` | | fondo |
| `--color-surface` | | superficies elevadas |
| `--color-text` | | texto principal |
| `--color-text-muted` | | texto secundario |
| `--color-accent` | | acción principal |
| `--color-danger` | | errores y acciones destructivas |

Contraste mínimo (WCAG AA): 4.5:1 para texto normal, 3:1 para texto grande y
bordes de controles. Anota el contraste de cada par texto/fondo.

### Tipografía

| Rol | Familia | Pesos | Tamaños |
|---|---|---|---|
| Titulares | | | |
| Texto | | | |

Origen y licencia de cada fuente (Google Fonts, propia, del sistema):

### Espaciado, forma y profundidad

- **Escala de espaciado:** <p. ej. 4, 8, 12, 16, 24, 32, 48, 64 px>
- **Radios:** <según la jerarquía, no uno igual para todo>
- **Bordes y sombras:**

### Movimiento

- **Duraciones y curvas:**
- **Qué se anima:** <solo lo que responde a una acción o explica un cambio>
- Se respeta `prefers-reduced-motion` (o el ajuste de movimiento reducido del sistema).

### Iconos, imágenes y modo oscuro

- **Iconos:** <una sola familia, con su estilo y grosor; o ninguno>
- **Imágenes e ilustración:** <fotos reales del producto, ilustración propia o
  ninguna; nada de stock genérico>
- **Modo oscuro:** <solo claro / solo oscuro / ambos, con sus propios tokens>

## 4. Layout y responsive

- **Breakpoints:**
- **Ancho máximo de lectura y rejilla:**
- **Alineación:**
- **Navegación:** <sale de las tareas clave de `docs/product.md` §4>

## 5. Componentes base

- **Librería de componentes:** <la elegida en `docs/stack.md` §5.1, o componentes propios>
- **Cómo se adapta a los tokens:** <dónde se define su tema y qué valores por
  defecto se desactivan; ningún componente se queda con el aspecto de fábrica>

| Componente | Variantes | Reglas |
|---|---|---|
| Botón | | |
| Campo de formulario | | |

## 6. Estados que cubre toda pantalla

La lista de referencia: la spec de cada feature elige los que le aplican y
escribe un requisito por cada uno.

- **Vacío:** invita a la primera acción.
- **Cargando:** sin saltos de layout; esqueleto o reserva de espacio.
- **Error:** qué pasó y cómo seguir, junto a donde ocurrió.
- **Éxito:** confirma con el mismo nombre que la acción ("Publicar" → "Publicado").
- **Sin permiso** y **contenido largo** (textos largos, muchos datos, nombres raros).
- **Sin conexión**, si `docs/product.md` §10 lo pide.

## 7. Textos de la interfaz

Siguen la voz de `docs/product.md` §7. Los botones nombran la acción
("Guardar cambios", no "Enviar"). Una acción se llama igual en todo el
flujo. Los errores no se disculpan y dicen cómo seguir. Nada de lorem ipsum,
"Item 1" ni métricas o testimonios inventados.

## 8. Accesibilidad (mínimo obligatorio)

Contraste AA, foco visible, todo usable con teclado, objetivos táctiles de
44×44 px como mínimo, etiquetas visibles en los formularios, `alt` en las
imágenes, `prefers-reduced-motion` y nada que se comunique solo con color.

En móvil, lo equivalente de la plataforma: objetivos de 44 pt (iOS) o 48 dp
(Android), el tamaño de texto que elige el usuario en el sistema y etiquetas
para el lector de pantalla.

## 9. Prohibido en este proyecto

Los patrones genéricos que esta dirección descarta (ver
`.claude/skills/harness-product-design/generic-tells.md`) y los propios del proyecto:

-

## 10. Aprobación

- [ ] Aprobado por humano (fecha: ____-__-__) ← AAAA-MM-DD; gate obligatorio antes de la primera feature con interfaz

Para no definirla, el humano cambia `status` a `skipped`; si el proyecto no
tiene interfaz, a `not-applicable`. En los dos casos marca la casilla con la
fecha y anota aquí el motivo. Ningún agente marca esta casilla.
