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
CSS = b"""
button.grande { min-width: 168px; min-height: 168px; padding: 0; border-radius: 999px; font-size: 20px; font-weight: 700; }
button.bien { background-color: @success_bg_color; color: @success_fg_color; }
"""
PIE = "Quitar vacía el módulo y apaga su interruptor. Se puede deshacer. Tu chat sigue igual."
SEÑALES = {
    "ENVIADO": "Se ejecutó aquí y envió al menos un informe.",
    "PIDIÓ PERMISO": "Pidió permiso al servidor. Eso no prueba que recogiera datos.",
    "SIN SEÑALES": "No hay señales de que se ejecutara aquí.",
    "SIN EXPOSICIÓN CONOCIDA": "Tus versiones de esas fechas no lo traían.",
    "NO CONCLUYENTE": "No pude saber si se ejecutó: faltó leer algo.",
    "SIN DATOS": "No hay datos para saber si se ejecutó.",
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
    return estado, vistos, SEÑALES[m[1]] if m else SEÑALES["NO CONCLUYENTE"], obs + "\n" + foro, "La app está abierta" in obs


class Ventana(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="De-Umber Finch", default_width=380, default_height=500, resizable=False)
        self.estado, self.vistos, self.texto_completo = "inicio", {}, ""
        self.boton = Gtk.Button(halign=Gtk.Align.CENTER); self.boton.add_css_class("grande"); self.boton.connect("clicked", self.clic)
        self.titulo = Gtk.Label(margin_top=12); self.titulo.add_css_class("title-1")
        self.texto = Gtk.Label(wrap=True, justify=Gtk.Justification.CENTER, max_width_chars=36)
        self.deshacer = Gtk.Button(label="Deshacer"); self.deshacer.connect("clicked", lambda _: self.cambiar("restaurar", self.vistos.get("BLOQUEADO", [])))
        self.detalles = Gtk.Button(label="Ver detalles"); self.detalles.connect("clicked", self.ver)
        fila = Gtk.Box(spacing=6, halign=Gtk.Align.CENTER)
        for b in (self.detalles, self.deshacer):
            b.add_css_class("flat"); fila.append(b)
        pie = Gtk.Label(label=PIE, wrap=True, justify=Gtk.Justification.CENTER, max_width_chars=44, vexpand=True, valign=Gtk.Align.END)
        pie.add_css_class("caption"); pie.add_css_class("dim-label")
        caja = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin_top=28, margin_bottom=24, margin_start=28, margin_end=28)
        for w in (self.boton, self.titulo, self.texto, fila, pie): caja.append(w)
        vista = Adw.ToolbarView(content=caja); vista.add_top_bar(Adw.HeaderBar()); self.set_content(vista)
        self.pintar("inicio", "Escanear", "¿Está en tu PC?", "Busca Umber Finch y señales de que se ejecutó. Solo lee.")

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
        self.pintar("ocupado", "Escaneando…", "Un momento", "Reviso Claude Desktop y sus marcas.", activo=False)
        self.fondo(escanear, lambda r: self.resultado(r, nota))

    def resultado(self, r, nota):
        if isinstance(r, Exception):
            self.texto_completo = str(r)
            return self.pintar("error", "Reintentar", "No pude revisar", "Falló el programa. Mira los detalles.")
        estado, self.vistos, señal, self.texto_completo, abierta = r
        reinicia = "\nCierra Claude Desktop del todo y ábrelo." if abierta and estado == "quitado" else ""
        if estado == "presente": self.pintar(estado, "Quitar", "Está instalado", nota or señal, "destructive-action")
        elif estado == "quitado": self.pintar(estado, "Escanear", "Quitado", nota or "Umber Finch quedó apagado en esta versión." + reinicia, "bien")
        elif estado == "limpio": self.pintar(estado, "Escanear", "Limpio", "No encontré Umber Finch.\n" + señal, "bien")
        elif estado == "dudoso": self.pintar(estado, "Escanear", "No estoy seguro", "Hay rastros en una forma que no conozco. No toqué nada.")
        else: self.pintar(estado, "Reintentar", "No pude revisar", "Hay algo que no pude leer. Mira los detalles.")

    def cambiar(self, orden, rutas):
        poner = orden == "bloquear"
        self.pintar("ocupado", "Quitando…" if poner else "Deshaciendo…", "Un momento", "Escribe tu contraseña si el sistema la pide.", activo=False)
        antes = () if all(os.access(os.path.dirname(p), os.W_OK) for p in rutas) else ("pkexec",)

        def listo(r):
            if isinstance(r, Exception): nota = "No cambié nada: " + str(r)
            elif r[0] == 0: nota = None
            elif antes and r[0] in (126, 127): nota = "No cambié nada: no se confirmó la contraseña."
            else:
                m = re.search(r"^ERROR +.*?: (.*)$", r[1], re.M); nota = "No se pudo: " + (m[1] if m else "mira los detalles")
            self.escanear(nota)
        self.fondo(lambda: correr(orden, *rutas, "--confirmo", antes=antes), listo)

    def ver(self, _b):
        t = Gtk.TextView(editable=False, monospace=True, cursor_visible=False, left_margin=12, right_margin=12, top_margin=12, bottom_margin=12)
        t.get_buffer().set_text(self.texto_completo)
        copiar = Gtk.Button(label="Copiar"); copiar.connect("clicked", lambda _: self.get_clipboard().set(self.texto_completo))
        barra = Adw.HeaderBar(); barra.pack_start(copiar)
        vista = Adw.ToolbarView(content=Gtk.ScrolledWindow(child=t, vexpand=True)); vista.add_top_bar(barra)
        Adw.Window(title="Detalles", transient_for=self, modal=True, default_width=760, default_height=520, content=vista).present()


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
