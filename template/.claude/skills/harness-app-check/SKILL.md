---
name: harness-app-check
description: "Arranca la aplicación del proyecto y comprueba en ella lo que cambió, y deja escrito en docs/arranque.md cómo se hace. Úsala al entregar o revisar una feature con comportamiento visible (pantalla, API, CLI o proceso)."
---

# Comprobar la aplicación en marcha

Unas pruebas en verde no demuestran que la aplicación arranque. El modo de arrancarla
se averigua una vez y se guarda en `docs/arranque.md`: el siguiente agente no lo repite.

No se aplica a una librería sin ejecutable ni a cambios solo de documentación, pruebas
o configuración interna. Dilo en el informe con su motivo.

## Si `docs/arranque.md` no existe (implementer)

1. Busca cómo arranca en el README, los scripts del gestor de paquetes, `docs/stack.md`
   y `.env.example`. **Nunca abras `.env`.**
2. Arráncala y haz una comprobación corta que falle si la aplicación está rota: una
   petición con su respuesta, una pantalla con un texto concreto o una orden con su salida.
3. Escribe el archivo solo con lo que ejecutaste, en 40 líneas como mucho:

```markdown
# Arranque

Comprobado: <AAAA-MM-DD>

- **Antes**: <servicios locales, datos de prueba y nombres de variables, sin valores>
- **Arrancar**: `<orden>`, con el puerto en `<variable u opción>`
- **Lista cuando**: <mensaje o respuesta que lo indica, y cuánto tarda>
- **Comprobación básica**: `<orden>` → <resultado esperado>
- **Parar**: <cómo>
- **Problemas conocidos**: <solo los que viste>
```

La persona lo revisa con el resto de la feature: sus órdenes las ejecutarán otros agentes.
Si no consigues arrancarla, no inventes el archivo: di en el informe qué falta.

## Al entregar y al revisar

1. Lee `docs/arranque.md`. Comprueba que sus órdenes son locales antes de ejecutarlas.
2. Arranca la versión que se entrega, haz la comprobación básica y después **lo que cambia
   la feature**: el caso normal y al menos una entrada incorrecta.
3. Para el proceso que arrancaste, y solo ese.
4. Anota en el informe las órdenes y lo que viste. "Funciona" no es evidencia.

Si el arranque cambió, el implementer actualiza `docs/arranque.md` en el mismo cierre.

## Límites

- Solo en local, con datos de prueba. Nunca contra producción ni servicios de pago.
- Sin claves, tokens ni valores de variables en `docs/arranque.md` ni en el informe.
- Un puerto libre. En equipo, 3000 + `HARNESS_WORKER`. No cierres procesos ajenos.
- Pon un tiempo límite a la espera del arranque.
- No arranques el servidor con `harness run`: retendría la plaza de esta copia y
  `harness check` quedaría en pausa.
