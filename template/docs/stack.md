---
status: pending      # pending | proposed | approved | kept | migrating
mode: unknown        # idea (desde cero) | existing (proyecto con base) | migration (migrar a un stack elegido)
fingerprint: none    # bash scripts/detect-stack --fingerprint, al aprobar
ui_library: pending  # pending | none (componentes propios) | nombres separados por comas: mantine, shadcn… (§5.1)
updated: AAAA-MM-DD
tags: [harness, stack]
---

# Decisión de stack — {{PROJECT_NAME}}

> Lo mantiene la skill `harness-stack-advisor`. Ninguna feature pasa a
> `in_progress` mientras el estado sea `pending` o `proposed`.
>
> ¿Quieres conservar tu stack actual tal cual? Elige "conservar" en §7, marca la
> aprobación y deja `status: kept`. El harness lo respeta y solo propondrá
> mejoras de higiene.
>
> ¿Quieres migrar a un stack concreto? Pídeselo al leader ("migrar de X a Y"):
> la skill prepara aquí el plan (equivalencias, fases, tests de paridad,
> rollback). Tras aprobarlo, el estado pasa a `migrating` hasta terminar.

## 1. Contexto

- Idea (qué hace el producto y para quién):
- Exposición (`public` indexable o `internal`):
- Escala esperada a 6 y 24 meses (usuarios, datos, picos):
- Equipo (personas, lenguajes que domina):
- Restricciones (hosting, presupuesto, datos personales, pagos, tiempo real, offline, móvil):
- Supuestos (lo que se asumió porque no se sabía):
- Migración (solo `mode: migration`): de → a (con versiones), motivo, qué queda
  fuera, tiempo sin servicio tolerado, plazo, ¿pueden convivir lo viejo y lo nuevo?

## 2. Stack actual

Solo en proyectos existentes: salida de `bash scripts/detect-stack --report` y
versiones reales.

## 3. Diagnóstico

Solo en proyectos existentes.

| Área | Estado actual | Problema o riesgo | Recomendación | Impacto | Esfuerzo | Tipo (conservar / mejorar / migrar) |
|---|---|---|---|---|---|---|

## 4. Opciones evaluadas

Notas de 0 a 5; criterios y pesos en `.claude/skills/harness-stack-advisor/criteria.md`.

| Criterio (peso) | Opción A | Opción B | Opción C |
|---|---|---|---|
| Estabilidad (20) | | | |
| Mantenimiento y ecosistema (15) | | | |
| Instalación sin fricción (15) | | | |
| Escalabilidad (15) | | | |
| Rendimiento y optimización (15) | | | |
| Adecuación (10) | | | |
| Seguridad (10) | | | |
| **Total (sobre 100)** | | | |

## 5. Decisión propuesta

| Capa | Elección | Versión (verificada al proponer) | Por qué |
|---|---|---|---|
| Lenguaje y runtime | | | |
| Gestor de paquetes | pnpm (JS/TS) | | |
| Framework | | | |
| Librería de componentes (si hay interfaz) | Ver §5.1 | | |
| Base de datos | | | |
| Acceso a datos / ORM | | | |
| Tests (unitarios / e2e) | | | |
| Lint y formato | Formato: oxfmt en JS/TS y web; en otros lenguajes, su formateador oficial (skill `harness-code-format`) | | |
| Despliegue | Local por ahora | — | Se decide cuando quieras publicar (`DEPLOY_ENABLED=1`) |
| CI | GitHub Actions (`.github/workflows/harness.yml`) | | |

### 5.1 Librería de componentes

Solo si el proyecto tiene interfaz. La propone la skill `harness-ui-library`
según el framework de arriba; **eliges tú**: marca una, varias o "Ninguna".
Después se busca una skill (o la documentación para IA) de cada elegida.

| Elegir | Librería · versión · licencia | Tipo | Puntuación | A favor | En contra | Apoyo para la IA |
|---|---|---|---|---|---|---|
| [ ] | Ninguna: componentes propios | — | — | | | — |

- Si eliges varias, para qué se usa cada una:
- [ ] Librería elegida por humano (fecha: ____-__-__) ← AAAA-MM-DD

## 6. Plan

Features que se añadirán a `feature_list.json` como `pending` tras la aprobación.

| Orden | Feature | Qué incluye | Esfuerzo | Riesgo |
|---|---|---|---|---|

### Solo en migraciones (`mode: migration`)

Guía: `.claude/skills/harness-stack-advisor/migration.md`.

#### 6.1 Equivalencias

| Pieza actual | Pieza destino | Equivalencia (directa / adaptar / reescribir / sin equivalente) | Módulos afectados | Guía o codemod oficial |
|---|---|---|---|---|

#### 6.2 Estrategia

- Estrategia (incremental / estrangulamiento / big bang / datos: expandir y contraer):
- Por qué:

#### 6.3 Red de seguridad y línea base

| Flujo crítico | Test de paridad (interfaz que no cambia) |
|---|---|

| Métrica | Línea base (se mide en `migracion-preparacion`) | Al terminar |
|---|---|---|

#### 6.4 Fases

Usa la tabla de §6 con las features `migracion-*` en el orden de la guía.

#### 6.5 Rollback

| Fase | Cómo se vuelve atrás |
|---|---|

#### 6.6 Criterios de terminado

- [ ] Sin piezas del stack viejo (dependencias, configuración, imágenes, CI)
- [ ] `bash scripts/stack-check` sin avisos
- [ ] Tests de paridad en verde (se quedan como regresión)
- [ ] Métricas iguales o mejores que la línea base (o diferencia aceptada)
- [ ] Skills temporales y del stack viejo desinstaladas; mapas regenerados

## 7. Aprobación

- Opción elegida: <!-- A / B / C / conservar el stack actual / migración según §6 -->
- [ ] Aprobado por humano (fecha: ____-__-__) ← AAAA-MM-DD; gate obligatorio antes de implementar
