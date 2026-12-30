//! Orden `forense`: junta las señales locales de que Umber Finch se ejecutó. Solo lee.
//! Separa lo probado, lo posible y lo que ningún análisis local puede decir.
//! No imprime identificadores de cuenta, claves ni líneas de los registros.
const std = @import("std");
const idioma = @import("idioma.zig");
const tr = idioma.tr;
const Io = std.Io;
const Dir = Io.Dir;
const Allocator = std.mem.Allocator;

/// Fechas de la prueba según el comunicado de Anthropic.
const prueba_desde = "2026-12-15";
const prueba_hasta = "2026-12-27";
const interruptor = "\"4002574122\":";

/// Paquetes oficiales .deb amd64 revisados el 2026-12-30. Ver docs/versiones.tsv.
const Trae = enum { si, no, sin_analizar };
const revisadas = [_]struct { v: []const u8, trae: Trae }{
    .{ .v = "18.35363.2", .trae = .no },
    .{ .v = "18.57950.1", .trae = .no },
    .{ .v = "18.57950.2", .trae = .no },
    .{ .v = "19.9903.0", .trae = .no },
    .{ .v = "19.9903.1", .trae = .no },
    .{ .v = "19.28495.1", .trae = .si },
    .{ .v = "19.39161.1", .trae = .si },
    .{ .v = "19.39161.4", .trae = .si },
    .{ .v = "19.39161.7", .trae = .si },
    .{ .v = "19.39161.8", .trae = .no },
    .{ .v = "19.56994.1", .trae = .si },
    .{ .v = "20.3155.1", .trae = .si },
    .{ .v = "20.3155.2", .trae = .no },
    .{ .v = "20.10192.0", .trae = .no },
    .{ .v = "20.10192.1", .trae = .no },
};

fn trae(v: []const u8) Trae {
    for (revisadas) |r| if (std.mem.eql(u8, r.v, v)) return r.trae;
    return .sin_analizar;
}

const Paso = struct { fecha: []const u8, antes: []const u8, despues: []const u8 };
const Marca = enum { no, vacia, si, ilegible };

const F = struct {
    io: Io,
    a: Allocator,
    w: *Io.Writer,
    casa: []const u8,
    /// Fuentes que existen y no se pudieron leer: impiden concluir «sin señales».
    ciegas: usize = 0,
    perfiles: usize = 0,
    inicio: Marca = .no,
    envio: Marca = .no,
    en_registro: usize = 0,

    fn leer(f: *F, ruta: []const u8) !?[]u8 {
        return Dir.cwd().readFileAlloc(f.io, ruta, f.a, .limited(256 << 20)) catch |e| {
            if (e == error.FileNotFound) return null;
            try f.ciega(ruta, e);
            return null;
        };
    }

    fn ciega(f: *F, ruta: []const u8, e: anyerror) !void {
        f.ciegas += 1;
        try idioma.print(f.w, "  NO PUDE LEER {s}: {s}\n", "  COULDN'T READ {s}: {s}\n", .{ f.corta(ruta), @errorName(e) });
    }

    /// Cambia tu carpeta personal por «~» para poder compartir el resultado.
    fn corta(f: *F, ruta: []const u8) []const u8 {
        if (!std.mem.startsWith(u8, ruta, f.casa)) return ruta;
        return std.fmt.allocPrint(f.a, "~{s}", .{ruta[f.casa.len..]}) catch "~";
    }
};

pub fn correr(io: Io, a: Allocator, w: *Io.Writer, casa: []const u8, registros: []const u8) !u8 {
    var f: F = .{ .io = io, .a = a, .w = w, .casa = std.mem.trimEnd(u8, casa, "/") };
    try w.writeAll(tr("FORENSE DE UMBER FINCH · solo lee; no cambia nada ni usa la red\n\n1. Versiones instaladas durante la prueba (15 al 27 de diciembre de 2026)\n", "UMBER FINCH FORENSICS · read-only; changes nothing and doesn't use the network\n\n1. Versions installed during the test (December 15 to 27, 2026)\n"));
    const exp = try versiones(&f, registros);
    try w.writeAll(tr("\n2. Marcas de ejecución\n", "\n2. Signs that it ran\n"));
    try perfiles(&f);
    try w.writeAll(tr("\n3. Conclusión\n", "\n3. Conclusion\n"));
    const codigo = try concluir(&f, exp);
    try w.writeAll(tr(
        \\
        \\4. Lo que esto no puede decirte
        \\  - Qué datos se enviaron. La app no guarda copia del informe, una parte va cifrada y el servidor elige qué pide.
        \\  - Si alguien borró las marcas, o si corrió por la vía «grant», que no deja la de permiso.
        \\  - Lo que pasó en otros usuarios de este equipo, o en el teléfono.
        \\  Qué podía recoger, comparado con lo que Anthropic declaró: HALLAZGOS.md
        \\
    ,
        \\
        \\4. What this can't tell you
        \\  - What data was sent. The app keeps no copy of the report, part of it is encrypted, and the server chooses what to ask for.
        \\  - Whether someone deleted the marks, or whether it ran through the "grant" path, which leaves no permission mark.
        \\  - What happened for other users of this computer, or on your phone.
        \\  What it could collect, compared with what Anthropic declared: HALLAZGOS.md (in Spanish)
        \\
    ));
    return codigo;
}

const Exposicion = struct { con: usize = 0, sin: usize = 0, dudosas: usize = 0, historial: bool = false };

fn versiones(f: *F, carpeta: []const u8) !Exposicion {
    var pasos: std.ArrayList(Paso) = .empty;
    var exp: Exposicion = .{};
    var d = Dir.cwd().openDir(f.io, carpeta, .{ .iterate = true }) catch |e| {
        if (e != error.FileNotFound) try f.ciega(carpeta, e);
        try f.w.writeAll(tr("  Sin historial de dpkg.\n", "  No dpkg history.\n"));
        return exp;
    };
    defer d.close(f.io);
    var it = d.iterate();
    while (try it.next(f.io)) |e| {
        if (!std.mem.startsWith(u8, e.name, "dpkg.log")) continue;
        const ruta = try std.fs.path.join(f.a, &.{ carpeta, e.name });
        const crudo = (try f.leer(ruta)) orelse continue;
        const txt = if (std.mem.endsWith(u8, e.name, ".gz")) descomprimir(f.a, crudo) catch |x| {
            try f.ciega(ruta, x);
            continue;
        } else crudo;
        try extraerPasos(f.a, txt, &pasos);
    }
    if (pasos.items.len == 0) {
        try f.w.writeAll(tr("  dpkg no tiene historial de Claude Desktop. Puede haberse instalado de otra forma.\n", "  dpkg has no history of Claude Desktop. It may have been installed another way.\n"));
        return exp;
    }
    std.mem.sort(Paso, pasos.items, {}, struct {
        fn menor(_: void, x: Paso, y: Paso) bool {
            return std.mem.lessThan(u8, x.fecha, y.fecha);
        }
    }.menor);
    exp.historial = true;
    const p = pasos.items;
    try tramo(f, &exp, tr("(antes)", "(before)"), p[0].fecha, p[0].antes);
    for (p, 0..) |x, i| try tramo(f, &exp, x.fecha, if (i + 1 < p.len) p[i + 1].fecha else tr("hoy", "today"), x.despues);
    if (exp.con + exp.sin + exp.dudosas == 0) try f.w.writeAll(tr("  No tenías Claude Desktop instalado por dpkg en esas fechas.\n", "  You didn't have Claude Desktop installed through dpkg on those dates.\n"));
    return exp;
}

fn extraerPasos(a: Allocator, txt: []const u8, pasos: *std.ArrayList(Paso)) !void {
    var lineas = std.mem.tokenizeScalar(u8, txt, '\n');
    while (lineas.next()) |l| {
        var c = std.mem.tokenizeScalar(u8, l, ' ');
        const dia = c.next() orelse continue;
        const hora = c.next() orelse continue;
        const accion = c.next() orelse continue;
        const paquete = c.next() orelse continue;
        if (!std.mem.eql(u8, paquete, "claude-desktop") and !std.mem.startsWith(u8, paquete, "claude-desktop:")) continue;
        const pone = std.mem.eql(u8, accion, "install") or std.mem.eql(u8, accion, "upgrade");
        if (!pone and !std.mem.eql(u8, accion, "remove") and !std.mem.eql(u8, accion, "purge")) continue;
        const antes = c.next() orelse continue;
        const despues = c.next() orelse continue;
        if (dia.len != 10) continue;
        try pasos.append(a, .{ .fecha = try std.fmt.allocPrint(a, "{s} {s}", .{ dia, hora }), .antes = antes, .despues = if (pone) despues else "<none>" });
    }
}

fn tramo(f: *F, exp: *Exposicion, desde: []const u8, hasta: []const u8, v: []const u8) !void {
    if (std.mem.eql(u8, v, "<none>")) return;
    if (desde[0] != '(' and std.mem.order(u8, desde[0..10], prueba_hasta) == .gt) return;
    if (std.ascii.isDigit(hasta[0]) and std.mem.order(u8, hasta[0..10], prueba_desde) == .lt) return;
    const texto = switch (trae(v)) {
        .si => blk: {
            exp.con += 1;
            break :blk tr("TRAE el módulo", "INCLUDES the module");
        },
        .no => blk: {
            exp.sin += 1;
            break :blk tr("sin rastros conocidos", "no known traces");
        },
        .sin_analizar => blk: {
            exp.dudosas += 1;
            break :blk tr("versión que no he analizado", "version I haven't analyzed");
        },
    };
    try f.w.print("  {s} -> {s}  {s}: {s}\n", .{ desde, hasta, v, texto });
}

fn descomprimir(a: Allocator, datos: []const u8) ![]u8 {
    var r: Io.Reader = .fixed(datos);
    const ventana = try a.alloc(u8, std.compress.flate.max_window_len);
    var d: std.compress.flate.Decompress = .init(&r, .gzip, ventana);
    return d.reader.allocRemaining(a, .limited(256 << 20));
}

fn perfiles(f: *F) !void {
    for ([_][]const u8{ ".config", "Library/Application Support", "AppData/Roaming" }) |sub| {
        const base = try std.fs.path.join(f.a, &.{ f.casa, sub });
        var d = Dir.cwd().openDir(f.io, base, .{ .iterate = true }) catch |e| {
            if (e != error.FileNotFound) try f.ciega(base, e);
            continue;
        };
        defer d.close(f.io);
        var it = d.iterate();
        while (try it.next(f.io)) |e| {
            if (e.kind != .directory or !std.mem.startsWith(u8, e.name, "Claude")) continue;
            try perfil(f, try std.fs.path.join(f.a, &.{ base, e.name }));
        }
    }
    if (f.perfiles == 0) try f.w.writeAll(tr("  No encontré datos de Claude Desktop en tu carpeta personal.\n", "  I found no Claude Desktop data in your home folder.\n"));
}

fn perfil(f: *F, ruta: []const u8) !void {
    f.perfiles += 1;
    try f.w.print("  {s}\n", .{f.corta(ruta)});
    f.inicio = peor(f.inicio, try marca(f, ruta, "umber-finch.json", tr("permiso pedido", "permission requested")));
    f.envio = peor(f.envio, try marca(f, ruta, "umber-finch-3.json", tr("informe aceptado", "report accepted")));
    try registro(f, try std.fs.path.join(f.a, &.{ ruta, "logs" }));
    try estadoInterruptor(f, try std.fs.path.join(f.a, &.{ ruta, "fcache" }));
}

fn peor(x: Marca, y: Marca) Marca {
    const peso = std.enums.directEnumArray(Marca, u8, 0, .{ .no = 0, .vacia = 1, .ilegible = 2, .si = 3 });
    return if (peso[@intFromEnum(y)] > peso[@intFromEnum(x)]) y else x;
}

fn marca(f: *F, carpeta: []const u8, nombre: []const u8, que: []const u8) !Marca {
    const antes = f.ciegas;
    const txt = (try f.leer(try std.fs.path.join(f.a, &.{ carpeta, nombre }))) orelse {
        if (f.ciegas > antes) return .ilegible;
        try idioma.print(f.w, "    Marca de {s} ({s}): no existe\n", "    Mark for {s} ({s}): does not exist\n", .{ que, nombre });
        return .no;
    };
    const v = std.json.parseFromSliceLeaky(std.json.Value, f.a, txt, .{}) catch null;
    if (v == null or v.? != .object) {
        try idioma.print(f.w, "    Marca de {s} ({s}): EXISTE, pero no entiendo su contenido\n", "    Mark for {s} ({s}): EXISTS, but I can't understand its contents\n", .{ que, nombre });
        return .ilegible;
    }
    const n = v.?.object.count();
    try idioma.print(f.w, "    Marca de {s} ({s}): {s}, {d} entrada(s)\n", "    Mark for {s} ({s}): {s}, {d} item(s)\n", .{ que, nombre, if (n == 0) tr("existe vacía", "exists, empty") else tr("EXISTE", "EXISTS"), n });
    // Los valores de la marca de permiso son horas en milisegundos. Las claves son huellas de cuenta: no se imprimen.
    for (v.?.object.values()) |x| if (x == .integer) try fecha(f, x.integer);
    return if (n == 0) .vacia else .si;
}

fn fecha(f: *F, ms: i64) !void {
    if (ms < 0 or ms > 253402300799000) return;
    const s: std.time.epoch.EpochSeconds = .{ .secs = @intCast(@divFloor(ms, 1000)) };
    const y = s.getEpochDay().calculateYearDay();
    const m = y.calculateMonthDay();
    const h = s.getDaySeconds();
    try f.w.print("      {d}-{d:0>2}-{d:0>2} {d:0>2}:{d:0>2} UTC\n", .{ y.year, m.month.numeric(), m.day_index + 1, h.getHoursIntoDay(), h.getMinutesIntoHour() });
}

/// La app solo anota los fallos: «[umber-finch] not sent». Que no haya líneas prueba poco.
fn registro(f: *F, carpeta: []const u8) !void {
    var d = Dir.cwd().openDir(f.io, carpeta, .{ .iterate = true }) catch |e| {
        if (e != error.FileNotFound) try f.ciega(carpeta, e);
        return f.w.writeAll(tr("    Registros: no hay\n", "    Logs: none\n"));
    };
    defer d.close(f.io);
    var desde: []const u8 = "";
    var hasta: []const u8 = "";
    var n: usize = 0;
    var it = d.iterate();
    while (try it.next(f.io)) |e| {
        if (!std.mem.startsWith(u8, e.name, "main") or !std.mem.endsWith(u8, e.name, ".log")) continue;
        const txt = (try f.leer(try std.fs.path.join(f.a, &.{ carpeta, e.name }))) orelse continue;
        var lineas = std.mem.tokenizeScalar(u8, txt, '\n');
        while (lineas.next()) |l| {
            if (l.len < 19 or l[4] != '-' or l[13] != ':') continue;
            const t = l[0..19];
            if (desde.len == 0 or std.mem.lessThan(u8, t, desde)) desde = t;
            if (std.mem.lessThan(u8, hasta, t)) hasta = t;
            if (std.mem.indexOf(u8, l, "[umber-finch]") == null) continue;
            n += 1;
            if (n <= 10) try idioma.print(f.w, "    Registro: intento fallido el {s}\n", "    Log: failed attempt on {s}\n", .{t});
        }
    }
    f.en_registro += n;
    if (desde.len == 0) return f.w.writeAll(tr("    Registros: sin líneas con fecha\n", "    Logs: no dated lines\n"));
    try idioma.print(f.w, "    Registros del {s} al {s}: {d} mención(es)\n", "    Logs from {s} to {s}: {d} mention(s)\n", .{ desde[0..10], hasta[0..10], n });
}

/// Estado guardado del interruptor remoto. Es una foto de la última descarga, no un historial.
fn estadoInterruptor(f: *F, ruta: []const u8) !void {
    const b = (try f.leer(ruta)) orelse return;
    const i = std.mem.indexOf(u8, b, "\x1f\x8b\x08") orelse return f.w.writeAll(tr("    Interruptor remoto: formato desconocido\n", "    Remote switch: unknown format\n"));
    const txt = descomprimir(f.a, b[i..]) catch return f.w.writeAll(tr("    Interruptor remoto: no pude descomprimirlo\n", "    Remote switch: I couldn't decompress it\n"));
    const p = std.mem.indexOf(u8, txt, interruptor) orelse return f.w.writeAll(tr("    Interruptor remoto: no aparece en la última copia guardada\n", "    Remote switch: not in the last saved copy\n"));
    const resto = txt[p + interruptor.len ..];
    const fin = std.mem.indexOfScalar(u8, resto, '}') orelse resto.len;
    const si = std.mem.indexOf(u8, resto[0..fin], "\"on\":true") != null;
    try idioma.print(f.w, "    Interruptor remoto en la última copia guardada: {s}\n", "    Remote switch in the last saved copy: {s}\n", .{if (si) tr("ENCENDIDO", "ON") else tr("apagado", "off")});
    const clave = "{\"timestamp\":";
    if (std.mem.startsWith(u8, txt, clave)) {
        const c = std.mem.indexOfScalar(u8, txt[0..@min(txt.len, 40)], ',') orelse return;
        try fecha(f, std.fmt.parseInt(i64, txt[clave.len..c], 10) catch return);
    }
}

fn concluir(f: *F, exp: Exposicion) !u8 {
    const w = f.w;
    if (f.envio == .si) {
        try w.writeAll(tr("  ENVIADO       Probado: se ejecutó y el servidor aceptó al menos un informe de este equipo.\n", "  SENT          Proven: it ran, and the server accepted at least one report from this computer.\n"));
        return 1;
    }
    if (f.inicio == .si or f.en_registro > 0) {
        // La marca se escribe antes de preguntar al servidor; la recogida viene después y solo si acepta.
        try w.writeAll(tr("  PIDIÓ PERMISO  La app le preguntó al servidor si podía hacer la revisión, o lo intentó.\n                 Eso pasa antes de recoger nada: no prueba que recogiera ni enviara datos.\n", "  ASKED PERMISSION  The app asked the server if it could run the check, or tried to.\n                    That happens before collecting anything: it doesn't prove it collected or sent data.\n"));
        if (f.en_registro > 0) try w.writeAll(tr("                 Los registros anotan intentos fallidos, pero no dicen en qué paso fallaron.\n", "                    The logs record failed attempts, but don't say at which step they failed.\n"));
        return 1;
    }
    if (f.inicio == .ilegible or f.envio == .ilegible or f.ciegas > 0) {
        try w.writeAll(tr("  NO CONCLUYENTE  Hay fuentes que no pude leer o entender. No lo tomes como «sin señales».\n", "  INCONCLUSIVE  There are sources I couldn't read or understand. Don't take this as \"no signs\".\n"));
        return 3;
    }
    if (f.perfiles == 0 and !exp.historial) {
        try w.writeAll(tr("  SIN DATOS     No hay rastro de Claude Desktop aquí. No puedo concluir nada.\n", "  NO DATA       There's no trace of Claude Desktop here. I can't conclude anything.\n"));
        return 3;
    }
    if (exp.historial and exp.con + exp.dudosas == 0) {
        try w.writeAll(tr("  SIN EXPOSICIÓN CONOCIDA  Ninguna versión que dpkg registró en esas fechas trae rastros del módulo.\n", "  NO KNOWN EXPOSURE  None of the versions dpkg recorded on those dates has traces of the module.\n"));
        return 0;
    }
    try w.writeAll(tr("  SIN SEÑALES   No hay marcas de que se ejecutara. Es buena señal, no una garantía.\n", "  NO SIGNS      There are no marks showing that it ran. That's a good sign, not a guarantee.\n"));
    if (exp.con > 0) try w.writeAll(tr("                Sí tuviste instalada una versión que lo trae.\n", "                You did have a version installed that includes it.\n"));
    if (exp.dudosas > 0) try w.writeAll(tr("                Tuviste versiones que no he analizado.\n", "                You had versions I haven't analyzed.\n"));
    if (!exp.historial) try w.writeAll(tr("                No sé qué versiones tuviste en esas fechas.\n", "                I don't know which versions you had on those dates.\n"));
    return 0;
}
