#!/usr/bin/env python3
"""Comprueba que un diagrama de flujo está escrito 100 % en español.

Uso: python3 -I check_flow.py docs/maps/src/<nombre>.flow.html

Lo ejecuta scripts/project-maps flow antes de publicar el diagrama. Revisa todo
el texto que ve o escucha una persona (títulos, nodos, flechas, leyenda, notas
y textos para lectores de pantalla) y falla si encuentra:

  - un documento que no declara lang="es" (también vale es-MX, es-ES…)
  - palabras en inglés
  - palabras sin su tilde o su ñ, también en mayúsculas
  - preguntas o exclamaciones sin signo de apertura
  - huecos de la plantilla sin rellenar ([Título del flujo])

Los nombres propios que contienen palabras en inglés (productos, marcas) se
declaran en el propio diagrama, separados por comas:

  <!-- nombres-propios: Google Calendar, Stripe Checkout -->

Una palabra española correcta que se confunde con un error ("el negocio ultima
el pedido") se admite igual, y también se enseña al humano:

  <!-- palabras-admitidas: ultima -->

No es un corrector ortográfico: detecta lo habitual. Solo usa la biblioteca
estándar, sin red.
"""

from __future__ import annotations

import re
import sys
import unicodedata
from html.parser import HTMLParser

# Inglés habitual en diagramas → cómo decirlo en español. No incluye palabras
# que también existen en español (error, control, red, sale, has, active…).
ENGLISH = {
    # Palabras de enlace
    "the": "el / la", "an": "un / una", "and": "y", "or": "o", "of": "de", "to": "a / para",
    "for": "para", "with": "con", "without": "sin", "from": "desde", "by": "por", "on": "en",
    "in": "en", "at": "en", "is": "es", "are": "son", "if": "si", "then": "entonces",
    "else": "si no", "when": "cuando", "where": "dónde", "what": "qué", "who": "quién",
    "how": "cómo", "why": "por qué", "this": "este", "that": "ese", "your": "tu", "you": "tú",
    "it": "eso", "not": "no", "yes": "sí", "all": "todos", "each": "cada", "new": "nuevo",
    "only": "solo", "after": "después", "before": "antes", "does": "¿…?",
    "until": "hasta", "while": "mientras", "because": "porque", "into": "en", "any": "cualquier",
    "some": "algún", "other": "otro", "every": "cada", "more": "más", "here": "aquí",
    "next": "siguiente", "previous": "anterior", "first": "primero", "last": "último",
    "back": "volver", "continue": "continuar", "click": "pulsar / clic", "please": "por favor",
    "thanks": "gracias", "welcome": "bienvenida", "help": "ayuda", "about": "acerca de",
    "have": "tienen", "will": "(futuro)", "can": "puede", "should": "debe",
    # Estructura del diagrama
    "start": "inicio", "end": "fin", "step": "paso", "steps": "pasos", "flow": "flujo",
    "flowchart": "diagrama de flujo", "workflow": "flujo de trabajo", "process": "proceso",
    "diagram": "diagrama", "legend": "leyenda", "title": "título",
    "happy": "camino principal", "path": "camino", "branch": "rama", "input": "entrada",
    "output": "salida", "loop": "repetición", "overview": "vista general", "swimlane": "carriles",
    "stage": "etapa", "phase": "fase", "note": "nota", "notes": "notas", "example": "ejemplo",
    # Personas y cuentas
    "user": "usuario", "users": "usuarios", "customer": "cliente", "customers": "clientes",
    "client": "cliente", "admin": "administración", "manager": "responsable", "owner": "dueño",
    "guest": "invitado", "team": "equipo", "staff": "personal", "account": "cuenta",
    "profile": "perfil", "login": "inicio de sesión", "logout": "cierre de sesión",
    "log": "registro", "sign": "registrarse / iniciar sesión", "signup": "registro",
    "signin": "inicio de sesión", "password": "contraseña", "role": "rol",
    # Acciones y estados
    "request": "petición", "requests": "peticiones", "response": "respuesta", "submit": "enviar",
    "send": "enviar", "sent": "enviado", "receive": "recibir", "received": "recibido",
    "save": "guardar", "saved": "guardado", "store": "guardar / tienda", "create": "crear",
    "created": "creado", "update": "actualizar", "updated": "actualizado", "delete": "eliminar",
    "deleted": "eliminado", "remove": "quitar", "add": "añadir", "edit": "editar",
    "read": "leer", "write": "escribir", "check": "comprobar", "validate": "validar",
    "valid": "válido", "invalid": "no válido", "verify": "verificar", "approve": "aprobar",
    "approved": "aprobado", "reject": "rechazar", "rejected": "rechazado", "accept": "aceptar",
    "accepted": "aceptado", "cancel": "cancelar", "cancelled": "cancelado", "canceled": "cancelado",
    "confirm": "confirmar", "confirmed": "confirmado", "retry": "reintentar", "fail": "fallo",
    "failed": "falló", "failure": "fallo", "success": "correcto", "successful": "correcto",
    "done": "hecho", "ready": "listo", "open": "abierto", "opened": "abierto", "close": "cerrar",
    "closed": "cerrado", "enabled": "activado", "disabled": "desactivado",
    "completed": "completado", "expired": "caducado", "wait": "esperar",
    "search": "buscar", "select": "elegir", "choose": "elegir", "view": "ver", "show": "mostrar",
    "get": "obtener", "fetch": "obtener", "load": "cargar", "upload": "subir",
    "download": "descargar", "run": "ejecutar", "build": "construir", "deploy": "publicar",
    "release": "versión", "review": "revisión", "schedule": "programar", "scheduled": "programado",
    "notify": "avisar", "notification": "aviso", "notifications": "avisos", "alert": "aviso",
    "reminder": "recordatorio", "feedback": "comentarios", "available": "disponible",
    "unavailable": "no disponible", "empty": "vacío", "required": "obligatorio",
    "phone": "teléfono", "number": "número", "address": "dirección", "call": "llamada",
    "wrong": "incorrecto", "timeout": "tiempo agotado", "trigger": "activa", "folder": "carpeta",
    # Negocio
    "buy": "comprar", "sell": "vender", "shop": "tienda", "purchase": "compra",
    "delivery": "entrega", "shipped": "enviado", "slot": "hueco", "slots": "huecos",
    "order": "pedido", "orders": "pedidos", "cart": "carrito", "checkout": "pago",
    "pay": "pagar", "paid": "pagado", "payment": "pago", "payments": "pagos", "invoice": "factura",
    "receipt": "recibo", "refund": "reembolso", "price": "precio", "product": "producto",
    "products": "productos", "stock": "existencias", "book": "reservar", "booked": "reservado",
    "appointment": "cita", "appointments": "citas", "calendar": "calendario", "date": "fecha",
    "time": "hora", "day": "día", "week": "semana", "month": "mes", "report": "informe",
    "reports": "informes", "settings": "ajustes", "home": "inicio", "page": "página",
    "screen": "pantalla", "form": "formulario", "button": "botón", "list": "lista",
    "message": "mensaje", "messages": "mensajes", "file": "archivo", "files": "archivos",
    "name": "nombre", "status": "estado", "state": "estado", "details": "detalles",
    "summary": "resumen", "task": "tarea", "tasks": "tareas", "project": "proyecto",
    # Técnico: para explicar el sistema se dice en español
    "email": "correo", "emails": "correos", "mail": "correo", "server": "servidor",
    "database": "base de datos", "data": "datos", "backend": "servidor", "frontend": "interfaz",
    "dashboard": "panel", "endpoint": "dirección de la API", "webhook": "aviso automático",
    "token": "código de acceso", "cache": "caché", "queue": "cola",
    "worker": "proceso en segundo plano", "job": "tarea", "event": "evento", "events": "eventos",
    "service": "servicio", "services": "servicios", "gateway": "pasarela", "provider": "proveedor",
    "storage": "almacenamiento", "cloud": "nube", "browser": "navegador", "link": "enlace",
    "user's": "del usuario", "key": "clave", "code": "código", "system": "sistema",
    "layer": "capa", "network": "red", "session": "sesión", "access": "acceso",
    "security": "seguridad", "health": "salud", "backup": "copia de seguridad",
}

# Palabras en -ing admitidas en español
ING_OK = {
    "marketing", "ranking", "parking", "camping", "casting", "catering", "coaching",
    "leasing", "renting", "factoring", "streaming", "holding", "lifting",
}

# Sin tilde o sin ñ casi siempre son un error en un diagrama. Fuera las que se
# usan a menudo con otro significado (publico/público, valido/válido, mas/más,
# esta/está, solo). Las raras (ultima, medica, numero como verbos) se admiten con
# "palabras-admitidas".
ACCENTS = {
    "aqui": "aquí", "asi": "así", "ahi": "ahí", "alli": "allí", "tambien": "también",
    "despues": "después", "segun": "según", "ademas": "además", "todavia": "todavía",
    "quiza": "quizá", "atras": "atrás", "dia": "día", "dias": "días", "menu": "menú",
    "pagina": "página", "paginas": "páginas", "telefono": "teléfono", "codigo": "código",
    "codigos": "códigos", "numero": "número", "numeros": "números", "metodo": "método",
    "metodos": "métodos", "credito": "crédito", "debito": "débito", "busqueda": "búsqueda",
    "categoria": "categoría", "categorias": "categorías", "envio": "envío", "envios": "envíos",
    "envia": "envía", "envian": "envían", "articulo": "artículo", "articulos": "artículos",
    "vehiculo": "vehículo", "analisis": "análisis",
    "automatico": "automático", "automatica": "automática", "automaticamente": "automáticamente",
    "electronico": "electrónico", "electronica": "electrónica", "tecnico": "técnico",
    "tecnica": "técnica", "unico": "único", "unica": "única", "ultimo": "último",
    "ultima": "última", "proximo": "próximo", "proxima": "próxima", "rapido": "rápido",
    "rapida": "rápida", "facil": "fácil", "dificil": "difícil", "util": "útil",
    "movil": "móvil", "moviles": "móviles", "minimo": "mínimo", "minima": "mínima",
    "maximo": "máximo", "maxima": "máxima", "titulo": "título", "historico": "histórico",
    "periodico": "periódico", "garantia": "garantía", "energia": "energía", "boton": "botón",
    "razon": "razón", "ningun": "ningún", "algun": "algún", "almacen": "almacén",
    "medico": "médico", "medica": "médica", "clinica": "clínica",
    "contrasena": "contraseña", "diseno": "diseño", "tamano": "tamaño", "ano": "año",
    "anos": "años", "dueno": "dueño", "duena": "dueña", "pequeno": "pequeño",
    "compania": "compañía", "espanol": "español", "senal": "señal", "manana": "mañana",
}

# Locuciones y etiquetas correctas en español
CORRECT = re.compile(r"\b(in situ|date de (?:alta|baja))\b|\[(?:opcional|obligatorio)\]", re.I)

# Detrás de "¿" siempre llevan tilde, también tras una preposición
QUESTION = re.compile(r"¿\s*(?:(?:a|de|en|con|por|para|desde|hasta|sobre)\s+)?(que|como|cuando|donde|quien|quienes|cual|cuales|cuanto|cuanta|cuantos|cuantas)\b", re.I)

WORD = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)?")
ALLOWED = re.compile(r"^\s*(nombres-propios|palabras-admitidas)\s*:(.*)$", re.I | re.S)
# "SI, HAY HORA", "Si · Libre": la respuesta a una decisión, no un condicional
ANSWER = re.compile(r"\W*si\s*[,;:·–—].*", re.I)
READABLE_ATTRS = {"aria-label", "aria-description", "alt", "title", "placeholder"}


class Reader(HTMLParser):
    """Reúne el texto visible con su línea, la lengua y los nombres propios."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.texts: list[tuple[int, str]] = []
        self.allowed: list[str] = []
        self.words: list[str] = []
        self.lang: str | None = None
        self.has_svg = False
        self._skip = 0

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style"):
            self._skip += 1
        if tag == "html":
            self.lang = dict(attrs).get("lang") or ""
        if tag == "svg":
            self.has_svg = True
        hidden = dict(attrs).get("type") in ("hidden", "checkbox", "radio")
        for name, value in attrs:
            if value and (name in READABLE_ATTRS or (tag, name) == ("input", "value") and not hidden):
                self.add(value)

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)
        if tag in ("script", "style"):
            self._skip -= 1

    def handle_endtag(self, tag):
        if tag in ("script", "style") and self._skip:
            self._skip -= 1

    def handle_data(self, data):
        if not self._skip:
            self.add(data)

    def handle_comment(self, data):
        match = ALLOWED.match(data)
        if match:
            names = [n.strip() for n in match.group(2).split(",") if n.strip()]
            if match.group(1).lower() == "nombres-propios":
                self.allowed += names
            else:
                self.words += names

    def add(self, text: str) -> None:
        line = self.getpos()[0]
        for offset, part in enumerate(text.split("\n")):
            part = " ".join(unicodedata.normalize("NFC", part).split())
            if part:
                self.texts.append((line + offset, part))


def without_names(text: str, names: list[str]) -> str:
    # Los más largos primero: "Google Calendar" antes que "Google"
    for name in sorted(names, key=len, reverse=True):
        name = unicodedata.normalize("NFC", name)
        text = re.sub(rf"(?<!\w){re.escape(name)}(?!\w)", " ", text, flags=re.I)
    return text


def word_problem(word: str) -> str | None:
    low = word.lower().replace("’", "'")
    if low in ENGLISH:
        return f'"{word}" está en inglés: {ENGLISH[low]}'
    if low in ACCENTS:
        return f'"{word}" se escribe "{ACCENTS[low]}"'
    if re.search(r"'(s|t|re|ll|ve|d)$", low):
        return f'"{word}" está en inglés'
    if re.fullmatch(r"[a-zñ]+[csxnglmv]ion", low):
        return f'a "{word}" le falta la tilde: "{low[:-2]}ón"'
    if re.fullmatch(r"[a-z]{2,}tions?", low):
        return f'"{word}" está en inglés o le falta la tilde (-tión)'
    if re.fullmatch(r"[a-z]{3,}ing", low) and low not in ING_OK:
        return f'"{word}" parece inglés'
    return None


def check(source: str) -> tuple[list[str], Reader]:
    reader = Reader()
    reader.feed(source)
    reader.close()
    problems: list[str] = []

    if not re.fullmatch(r"es(-[A-Za-z0-9]+)*", reader.lang or ""):
        found = f'lang="{reader.lang}"' if reader.lang else "sin lang"
        problems.append(f'el documento debe empezar con <html lang="es"> (ahora: {found})')
    if not reader.has_svg:
        problems.append("no hay ningún <svg>: el diagrama va dentro del HTML")

    opened = {"¿": 0, "¡": 0}
    closed = {"?": [], "!": []}
    admitted = {w.lower() for w in reader.words}
    for index, (line, text) in enumerate(reader.texts):
        text = CORRECT.sub(" ", text)
        for hole in re.findall(r"\[[^\]]+\]", text):
            problems.append(f"línea {line}: hueco de la plantilla sin rellenar: {hole}")
        text = re.sub(r"\[[^\]]+\]", " ", text)
        text = without_names(text, reader.allowed)
        for mark in opened:
            opened[mark] += text.count(mark)
        for mark in closed:
            closed[mark] += [line] * text.count(mark)
        # La salida de una decisión: el "si" condicional nunca va solo, salvo que
        # la frase siga en la línea siguiente ("Si" / "no hay hora")
        following = reader.texts[index + 1][1] if index + 1 < len(reader.texts) else ""
        alone = re.fullmatch(r"\W*si\W*", text, re.I) and not following[:1].islower()
        if (alone or ANSWER.fullmatch(text)) and "si" not in admitted:
            problems.append(f'línea {line}: la respuesta afirmativa se escribe "sí", con tilde  →  {text.strip()}')
        for asked in QUESTION.findall(text):
            problems.append(f'línea {line}: "{asked}" lleva tilde en una pregunta  →  {text.strip()[:70]}')
        seen = set()
        for word in WORD.findall(text):
            problem = word_problem(word)
            if problem and word.lower() not in seen and word.lower() not in admitted:
                seen.add(word.lower())
                problems.append(f"línea {line}: {problem}  →  {text.strip()[:70]}")

    # Una pregunta puede ocupar varias líneas de <text>: se cuenta en conjunto
    for start, end in (("¿", "?"), ("¡", "!")):
        if len(closed[end]) > opened[start]:
            lines = ", ".join(str(n) for n in sorted(set(closed[end])))
            problems.append(f'falta abrir con "{start}" alguna frase que termina en "{end}" (líneas {lines})')
    return problems, reader


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0 if "-h" in sys.argv or "--help" in sys.argv else 2
    try:
        with open(sys.argv[1], encoding="utf-8") as handle:
            problems, reader = check(handle.read())
    except (OSError, UnicodeDecodeError) as error:
        print(f"no se pudo leer {sys.argv[1]} como UTF-8: {error}")
        return 2
    for problem in problems:
        print(f"- {problem}")
    if reader.allowed:
        print(f"Nombres propios admitidos sin traducir: {', '.join(reader.allowed)}")
    if reader.words:
        print(f"Palabras admitidas tal cual: {', '.join(reader.words)}")
    return 1 if problems else 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        # La consola puede no ser UTF-8 (locale C): no romper por una tilde
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    sys.exit(main())
