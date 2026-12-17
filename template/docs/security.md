---
tags: [harness, security]
---

# Seguridad — {{PROJECT_NAME}}

> Lo usan el `reviewer` (checkpoint C8 de [[../CHECKPOINTS|CHECKPOINTS]]) y la
> skill `security-vuln-patch`. Mantenlo corto y verdadero.

## Exposición

Igual que `exposure` en `.claude/stack-profile.md`: `public` (internet,
indexable) o `internal` (uso propio o red privada). Cambia qué controles son
obligatorios abajo.

Exposición actual: `unknown`

## Entradas externas

Todo lo que entra desde fuera del proceso y hay que validar en el borde
(capa infrastructure/presentación, ver [[architecture]]).

| Entrada | Tipo (endpoint, formulario, webhook, archivo, CLI, cola) | Validación | Autorización |
|---|---|---|---|

## Controles mínimos

| Control | `internal` | `public` |
|---|---|---|
| Validación de entrada en el borde, con test de rechazo | obligatorio | obligatorio |
| Autorización por operación, con test de acceso denegado | obligatorio | obligatorio |
| Secretos solo en variables de entorno, nunca en el repo | obligatorio | obligatorio |
| Auditoría de dependencias (`AUDIT_CMD` en `init.config.sh`) | recomendado | obligatorio |
| Hooks de git del harness activos (`bash scripts/harness hooks`): secretos y push forzado con cualquier agente | recomendado | obligatorio |
| Errores sin trazas ni detalles internos hacia el cliente | recomendado | obligatorio |
| Cabeceras HTTP de seguridad, HTTPS y límites de peticiones | opcional | obligatorio |

## Riesgos aceptados

Solo los acepta un humano, siempre con fecha de revisión. `./init.sh` avisa
cuando una fecha vence y bloquea la entrega hasta revisarla. Formato de la
fecha: `revisar: AAAA-MM-DD`.

En la primera columna pon **todos** los IDs con los que el auditor muestra el
aviso (`GHSA-…`, `CVE-…`, `PYSEC-…`, `RUSTSEC-…`, `GO-…`). `scripts/audit-deps`
solo deja pasar un fallo si todos los IDs de la salida están en una fila con la
revisión vigente; si falta alguno, lo lista.

| Aviso (CVE/GHSA) o área | Paquete o módulo | Motivo | Mitigación aplicada | Aprobado por | Revisión |
|---|---|---|---|---|---|
