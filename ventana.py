#!/usr/bin/python3
# SPDX-License-Identifier: Apache-2.0
"""La ventana: un botón. Primero escanea; si lo encuentra, el mismo botón lo quita. Todo lo hace el programa de Zig."""
import os, re, subprocess, sys, threading
import gi
gi.require_version("Gtk", "4.0"); gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, GLib, Gtk

AQUI = os.path.dirname(os.path.realpath(__file__))
BIN = os.environ.get("DUF_BIN") or next((p for p in (f"{AQUI}/de-umber-finch", f"{AQUI}/bin/de-umber-finch") if os.path.exists(p)), "de-umber-finch")
RUTAS = os.environ.get("DUF_RUTAS", "").split(":") if os.environ.get("DUF_RUTAS") else []
FORENSE = os.environ.get("DUF_FORENSE", "").split()
# Español si el sistema está en español; inglés para los demás.
ESPAÑOL = GLib.get_language_names()[0].startswith("es")


def T(es, en): return es if ESPAÑOL else en


CLAVE = "" if ESPAÑOL else """The report below is in Spanish. What the words mean:
  LIMPIO     no known traces of Umber Finch
  PRESENTE   Umber Finch is installed; this does not mean it ran
  BLOQUEADO  removed by this tool
  PERMITIDO  installed, and you accepted it for this version
  DUDOSO     traces in a form this tool does not recognize
  ERROR      something could not be read
  SIN SEÑALES    no sign that it ran      ENVIADO         the server accepted a report
  PIDIÓ PERMISO  it asked the server for permission; that does not show it collected data

"""
CSS = b"""
button.grande { min-width: 168px; min-height: 168px; padding: 0; border-radius: 999px; font-size: 20px; font-weight: 700; }
button.bien { background-color: @success_bg_color; color: @success_fg_color; }
"""
PIE = T("Quitar vacía el módulo y apaga su interruptor. Se puede deshacer. Tu chat sigue igual.", "Remove empties the module and turns off its switch. You can undo it. Your chat stays the same.")
SEÑALES = {
    "ENVIADO": T("Se ejecutó aquí y envió al menos un informe.", "It ran here and sent at least one report."),
    "PIDIÓ PERMISO": T("Pidió permiso al servidor. Eso no prueba que recogiera datos.", "It asked the server for permission. That doesn’t show it collected data."),
    "SIN SEÑALES": T("No hay señales de que se ejecutara aquí.", "There’s no sign that it ran here."),
    "SIN EXPOSICIÓN CONOCIDA": T("Tus versiones de esas fechas no lo traían.", "The versions you had on those dates didn’t include it."),
    "NO CONCLUYENTE": T("No pude saber si se ejecutó: faltó leer algo.", "I can’t tell if it ran: something couldn’t be read."),
    "SIN DATOS": T("No hay datos para saber si se ejecutó.", "There’s no data to tell if it ran."),
}


def correr(*args, antes=()):
    r = subprocess.run([*antes, BIN, *args], capture_output=True, text=True, timeout=600)
    return r.returncode, r.stdout + r.stderr


def escanear():
    """Devuelve (estado, rutas por estado, señal, texto completo)."""
    rc, obs = correr("observar", *RUTAS)
    vistos = {}
    for m in re.finditer(r"^(PRESENTE|PERMITIDO|BLOQUEADO|DUDOSO|SUELTO|ERROR|LIMPIO) +(.*)$", obs, re.M):
        vistos.setdefault(m[1], []).append(m[2])
    _, foro = correr("forense", *FORENSE)
    m = re.search(r"^  (%s)  " % "|".join(SEÑALES), foro, re.M)
    if vistos.get("PRESENTE") or vistos.get("PERMITIDO"): estado = "presente"
    elif vistos.get("DUDOSO") or vistos.get("SUELTO"): estado = "dudoso"
    elif vistos.get("ERROR") or rc not in (0, 1, 3): estado = "error"
    elif vistos.get("BLOQUEADO"): estado = "quitado"
    elif vistos.get("LIMPIO"): estado = "limpio"
    else: estado = "error"
    return estado, vistos, SEÑALES[m[1]] if m else SEÑALES["NO CONCLUYENTE"], CLAVE + obs + "\n" + foro, "La app está abierta" in obs


class Ventana(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="De-Umber Finch", default_width=380, default_height=500, resizable=False)
        self.estado, self.vistos, self.texto_completo = "inicio", {}, ""
        self.boton = Gtk.Button(halign=Gtk.Align.CENTER); self.boton.add_css_class("grande"); self.boton.connect("clicked", self.clic)
        self.titulo = Gtk.Label(margin_top=12); self.titulo.add_css_class("title-1")
        self.texto = Gtk.Label(wrap=True, justify=Gtk.Justification.CENTER, width_chars=36, max_width_chars=36)
        self.deshacer = Gtk.Button(label=T("Deshacer", "Undo")); self.deshacer.connect("clicked", lambda _: self.cambiar("restaurar", self.vistos.get("BLOQUEADO", [])))
        self.detalles = Gtk.Button(label=T("Ver detalles", "View details")); self.detalles.connect("clicked", self.ver)
        fila = Gtk.Box(spacing=6, halign=Gtk.Align.CENTER)
        for b in (self.detalles, self.deshacer):
            b.add_css_class("flat"); fila.append(b)
        pie = Gtk.Label(label=PIE, wrap=True, justify=Gtk.Justification.CENTER, width_chars=44, max_width_chars=44, vexpand=True, valign=Gtk.Align.END)
        pie.add_css_class("caption"); pie.add_css_class("dim-label")
        caja = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin_top=28, margin_bottom=24, margin_start=28, margin_end=28)
        for w in (self.boton, self.titulo, self.texto, fila, pie): caja.append(w)
        vista = Adw.ToolbarView(content=caja); vista.add_top_bar(Adw.HeaderBar()); self.set_content(vista)
        self.pintar("inicio", T("Escanear", "Scan"), T("¿Está en tu PC?", "Is it on your PC?"), T("Busca Umber Finch y señales de que se ejecutó. Solo lee.", "Looks for Umber Finch and signs that it ran. It changes nothing."))

    def pintar(self, estado, boton, titulo, texto, clase="suggested-action", activo=True):
        self.estado = estado
        for c in ("suggested-action", "destructive-action", "bien"): self.boton.remove_css_class(c)
        self.boton.add_css_class(clase); self.boton.set_label(boton); self.boton.set_sensitive(activo)
        self.titulo.set_label(titulo); self.texto.set_label(texto)
        self.detalles.set_visible(bool(self.texto_completo) and activo)
        self.deshacer.set_visible(estado == "quitado" and activo)

    def clic(self, _b):
        if self.estado == "presente": self.cambiar("bloquear", self.vistos.get("PRESENTE", []) + self.vistos.get("PERMITIDO", []))
        else: self.escanear()

    def fondo(self, trabajo, listo):
        def hilo():
            try: r = trabajo()
            except (OSError, subprocess.SubprocessError) as e: r = e
            GLib.idle_add(lambda: listo(r) and False)
        threading.Thread(target=hilo, daemon=True).start()

    def escanear(self, nota=None):
        self.pintar("ocupado", T("Escaneando…", "Scanning…"), T("Un momento", "One moment"), T("Reviso Claude Desktop y sus marcas.", "Checking Claude Desktop and its files."), activo=False)
        self.fondo(escanear, lambda r: self.resultado(r, nota))

    def resultado(self, r, nota):
        if isinstance(r, Exception):
            self.texto_completo = str(r)
            return self.pintar("error", T("Reintentar", "Try again"), T("No pude revisar", "Couldn’t check"), T("Falló el programa. Mira los detalles.", "The program failed. See the details."))
        estado, self.vistos, señal, self.texto_completo, abierta = r
        reinicia = T("\nCierra Claude Desktop del todo y ábrelo.", "\nQuit Claude Desktop completely and reopen it.") if abierta and estado == "quitado" else ""
        if estado == "presente": self.pintar(estado, T("Quitar", "Remove"), T("Está instalado", "It’s installed"), nota or señal, "destructive-action")
        elif estado == "quitado": self.pintar(estado, T("Escanear", "Scan"), T("Quitado", "Removed"), nota or T("Umber Finch quedó apagado en esta versión.", "Umber Finch is turned off in this version.") + reinicia, "bien")
        elif estado == "limpio": self.pintar(estado, T("Escanear", "Scan"), T("Limpio", "Clean"), T("No encontré Umber Finch.\n", "No Umber Finch found.\n") + señal, "bien")
        elif estado == "dudoso": self.pintar(estado, T("Escanear", "Scan"), T("No estoy seguro", "Not sure"), T("Hay rastros en una forma que no conozco. No toqué nada.", "There are traces in a form I don’t recognize. I changed nothing."))
        else: self.pintar(estado, T("Reintentar", "Try again"), T("No pude revisar", "Couldn’t check"), T("Hay algo que no pude leer. Mira los detalles.", "Something couldn’t be read. See the details."))

    def cambiar(self, orden, rutas):
        poner = orden == "bloquear"
        self.pintar("ocupado", T("Quitando…", "Removing…") if poner else T("Deshaciendo…", "Undoing…"), T("Un momento", "One moment"), T("Escribe tu contraseña si el sistema la pide.", "Enter your password if the system asks for it."), activo=False)
        antes = () if all(os.access(os.path.dirname(p), os.W_OK) for p in rutas) else ("pkexec",)

        def listo(r):
            if isinstance(r, Exception): nota = T("No cambié nada: ", "Nothing changed: ") + str(r)
            elif r[0] == 0: nota = None
            elif antes and r[0] in (126, 127): nota = T("No cambié nada: no se confirmó la contraseña.", "Nothing changed: the password wasn’t confirmed.")
            else:
                m = re.search(r"^ERROR +.*?: (.*)$", r[1], re.M); nota = T("No se pudo: ", "It didn’t work. See the details.") + ((m[1] if m else "mira los detalles") if ESPAÑOL else "")
            self.escanear(nota)
        self.fondo(lambda: correr(orden, *rutas, "--confirmo", antes=antes), listo)

    def ver(self, _b):
        t = Gtk.TextView(editable=False, monospace=True, cursor_visible=False, left_margin=12, right_margin=12, top_margin=12, bottom_margin=12)
        t.get_buffer().set_text(self.texto_completo)
        copiar = Gtk.Button(label=T("Copiar", "Copy")); copiar.connect("clicked", lambda _: self.get_clipboard().set(self.texto_completo))
        barra = Adw.HeaderBar(); barra.pack_start(copiar)
        vista = Adw.ToolbarView(content=Gtk.ScrolledWindow(child=t, vexpand=True)); vista.add_top_bar(barra)
        Adw.Window(title=T("Detalles", "Details"), transient_for=self, modal=True, default_width=760, default_height=520, content=vista).present()


def main():
    app = Adw.Application(application_id="deumberfinch.Ventana")

    def ir(app):
        p = Gtk.CssProvider(); p.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), p, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        (app.get_active_window() or Ventana(app)).present()
    app.connect("activate", ir)
    return app.run(sys.argv[:1])


if __name__ == "__main__":
    sys.exit(main())
