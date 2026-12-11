---
harness: product      # marca del harness: no la quites (init.sh solo lee este documento si la tiene)
status: pending       # pending | proposed | approved | skipped (el humano decidió no definirlo)
updated: YYYY-MM-DD
---

# Producto — {{PROJECT_NAME}}

> Qué hace único a este proyecto. Lo escribe la skill `harness-product-design`
> entrevistando al humano, y el humano lo aprueba. Lo leen `spec_author` (cada
> feature usa estos usuarios, este vocabulario y estas reglas) y el
> `implementer` (nombres en el código, textos de la interfaz, errores).
>
> Sin este documento las features salen genéricas: "gestionar items" en vez
> de lo que necesita *esta* gente para *este* problema.

## 1. Para quién

- **Usuario principal:** <persona concreta: rol, contexto, en qué momento lo usa y desde qué dispositivo>
- **Otros usuarios:** <administración, clientes de tus clientes…>
- **Idioma, nivel técnico y necesidades de accesibilidad:**

## 2. Problema y alternativa actual

- **Qué problema resuelve:**
- **Cómo lo resuelven hoy** (la alternativa real, aunque sea una hoja de cálculo o un chat):
- **Por qué eso no basta:**

## 3. Qué lo hace distinto

Una a tres cosas que este producto hace y las alternativas no. Cada feature
debería reforzar al menos una.

1.

## 4. Tareas clave

Los 3 a 5 flujos que más importan. La navegación y las prioridades salen de aquí.

| # | El usuario quiere… | Para… | Sabe que lo logró cuando… |
|---|---|---|---|
| T1 | | | |

## 5. Vocabulario del dominio

Los nombres de entidades, tablas, endpoints, pantallas y textos usan estos
términos, no sinónimos genéricos (`Item`, `Data`, `Record`).

| Término | Significa | No confundir con |
|---|---|---|
| | | |

## 6. Reglas del negocio

Lo que el sistema respeta siempre: límites, estados posibles, quién puede
hacer qué, cálculos. Van al `domain` de `docs/architecture.md`.

-

## 7. Voz y tono

- **Cómo habla el producto:** <p. ej. directo y cercano, tutea, sin jerga técnica>
- **Palabras que sí / que no:**
- **Ejemplo de error en esta voz:** <qué pasó y cómo seguir, sin disculpas>
- **Ejemplo de estado vacío en esta voz:** <invita a la primera acción>

## 8. Superficies

- [ ] Web
- [ ] Móvil
- [ ] Escritorio
- [ ] API para terceros
- [ ] CLI
- [ ] Solo servicios internos (sin interfaz)

Si hay interfaz, la dirección visual va en `docs/visual-direction.md`.

## 9. Fuera de alcance

Lo que este producto **no** hará (al menos por ahora). `spec_author` rechaza
requisitos que lo contradigan.

-

## 10. Restricciones

Plazos, presupuesto, datos personales, regulación, uso sin conexión,
dispositivos lentos, integraciones obligatorias.

-

## 11. Aprobación

- [ ] Aprobado por humano (fecha: ____-__-__) ← AAAA-MM-DD; gate obligatorio antes de la primera spec

Para no definirlo, el humano cambia `status` a `skipped`, marca la casilla
con la fecha y anota aquí el motivo. Ningún agente marca esta casilla.

Lo que el humano no sabía queda marcado **(supuesto)** hasta que alguien lo
confirme; `spec_author` marca los requisitos que se apoyan en uno.
