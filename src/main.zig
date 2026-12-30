//! De-Umber Finch: busca Umber Finch en Claude Desktop y lo desactiva si tú lo pides.
//! No abre conexiones, no descifra el módulo y no envía datos falsos.
const std = @import("std");
const builtin = @import("builtin");
const pq = @import("paquete.zig");
const libro = @import("libro.zig");
const forense = @import("forense.zig");
const Io = std.Io;
const Dir = Io.Dir;

const max_asar = 2 << 30;
const uso =
    \\De-Umber Finch: detecta Umber Finch en Claude Desktop y hace lo que tú decidas
    \\
    \\  de-umber-finch observar  [RUTA...]             solo mira: no escribe nada, ni recibos
    \\  de-umber-finch bloquear  [RUTA...] --confirmo  lo desactiva; guarda los originales
    \\  de-umber-finch permitir  [RUTA...] --confirmo  anota que lo aceptas y lo deja igual
    \\  de-umber-finch restaurar [RUTA...] --confirmo  deshace el bloqueo byte por byte
    \\  de-umber-finch forense                         busca señales de que se ejecutó; solo lee
    \\  de-umber-finch recibos                         muestra y verifica el registro
    \\
    \\Sin --confirmo solo enseña el plan. Sin RUTA revisa los lugares habituales.
    \\--registro CARPETA cambia dónde se guardan los recibos.
    \\En forense, --casa CARPETA y --dpkg CARPETA analizan otro usuario o un disco montado.
    \\Salida: 0 limpio, bloqueado o permitido; 1 presente; 2 error; 3 dudoso.
    \\
;

const Respaldo = struct { version: u32, sha_original: []const u8, sha_bloqueado: []const u8, ediciones: []const Cambio };
const Cambio = struct { pos: usize, antes: []const u8 };

const Ctx = struct {
    io: Io,
    a: std.mem.Allocator,
    w: *Io.Writer,
    peor: u8 = 0,
    vistos: usize = 0,
    sin_ver: usize = 0,
    confirmo: bool = false,
    libro: libro.Libro,
    /// Registro del sistema (sudo), solo lectura: ahí puede estar tu decisión.
    otro: libro.Libro,

    fn nota(c: *Ctx, codigo: u8) void {
        // Un error manda sobre todo; luego variante desconocida; luego presente.
        const peso = [_]u8{ 0, 1, 3, 2 };
        if (peso[codigo] > peso[c.peor]) c.peor = codigo;
    }
};
const Orden = enum { observar, bloquear, permitir, restaurar };

pub fn main(init: std.process.Init) !u8 {
    var buf: [4096]u8 = undefined;
    var fw = Io.File.stdout().writer(init.io, &buf);
    const w = &fw.interface;
    defer w.flush() catch {};
    const a = init.arena.allocator();
    const args = try init.minimal.args.toSlice(a);
    if (args.len < 2) {
        try w.writeAll(uso);
        return 2;
    }
    if (std.mem.eql(u8, args[1], "ayuda") or std.mem.eql(u8, args[1], "--help")) {
        try w.writeAll(uso);
        return 0;
    }
    var confirmo = false;
    var registro: ?[]const u8 = null;
    var casa_forense: ?[]const u8 = null;
    var dpkg: []const u8 = "/var/log";
    var pedidas: std.ArrayList([]const u8) = .empty;
    var i: usize = 2;
    while (i < args.len) : (i += 1) {
        if (std.mem.eql(u8, args[i], "--confirmo")) {
            confirmo = true;
        } else if (std.mem.eql(u8, args[i], "--registro") and i + 1 < args.len) {
            i += 1;
            registro = args[i];
        } else if (std.mem.eql(u8, args[i], "--casa") and i + 1 < args.len) {
            i += 1;
            casa_forense = args[i];
        } else if (std.mem.eql(u8, args[i], "--dpkg") and i + 1 < args.len) {
            i += 1;
            dpkg = args[i];
        } else if (std.mem.startsWith(u8, args[i], "-")) {
            try w.print("No conozco la opción «{s}».\n\n{s}", .{ args[i], uso });
            return 2;
        } else try pedidas.append(a, args[i]);
    }
    const sistema = "/var/lib/de-umber-finch";
    const root = builtin.os.tag == .linux and std.os.linux.geteuid() == 0;
    const casa = init.environ_map.get("HOME");
    if (std.mem.eql(u8, args[1], "forense")) {
        const h = casa_forense orelse casa orelse {
            try w.writeAll("ERROR     No sé cuál es tu carpeta personal; usa --casa CARPETA.\n");
            return 2;
        };
        return forense.correr(init.io, a, w, h, dpkg);
    }
    const carpeta = registro orelse if (root or casa == null) sistema else try std.fs.path.join(a, &.{ casa.?, ".local/state/de-umber-finch" });
    const lb: libro.Libro = .{ .io = init.io, .carpeta = carpeta };
    if (std.mem.eql(u8, args[1], "recibos")) return lb.mostrar(a, w);
    const orden = std.meta.stringToEnum(Orden, args[1]) orelse {
        try w.print("No conozco la orden «{s}».\n\n{s}", .{ args[1], uso });
        return 2;
    };
    var c: Ctx = .{ .io = init.io, .a = init.gpa, .w = w, .confirmo = confirmo, .libro = lb, .otro = .{ .io = init.io, .carpeta = if (registro) |x| x else sistema } };
    var rutas: std.ArrayList([]const u8) = .empty;
    if (pedidas.items.len > 0) {
        for (pedidas.items) |r| {
            const real = Dir.cwd().realPathFileAlloc(c.io, r, a) catch |e| {
                try fallo(&c, r, e);
                continue;
            };
            try rutas.append(a, real);
        }
    } else {
        for ([_][]const u8{ "/usr/lib", "/usr/local/lib", "/opt", "/snap", "/var/lib/flatpak", "/Applications" }) |r| try rutas.append(a, r);
        if (casa) |h|
            for ([_][]const u8{ ".local", "Applications", "Aplicaciones", "Descargas", "Downloads" }) |x|
                try rutas.append(a, try std.fs.path.join(a, &.{ h, x }));
    }
    for (rutas.items) |r| try mirar(&c, orden, r, pedidas.items.len > 0);
    if (c.sin_ver > 0) try w.print("NOTA      {d} carpetas sin permiso de lectura; con sudo se incluyen.\n", .{c.sin_ver});
    if (c.vistos == 0 and c.peor == 0) try w.writeAll("LIMPIO    No encontré ningún paquete de Claude Desktop ni el módulo suelto.\n");
    return c.peor;
}

fn mirar(c: *Ctx, orden: Orden, ruta: []const u8, pedida: bool) !void {
    const st = Dir.cwd().statFile(c.io, ruta, .{}) catch |e| {
        if (pedida or e != error.FileNotFound) try fallo(c, ruta, e);
        return;
    };
    if (st.kind == .file) return archivo(c, orden, ruta, pedida);
    if (st.kind != .directory) return;
    var arena = std.heap.ArenaAllocator.init(c.a);
    defer arena.deinit();
    var d = Dir.cwd().openDir(c.io, ruta, .{ .iterate = true }) catch |e| return fallo(c, ruta, e);
    defer d.close(c.io);
    var pasos = try d.walkSelectively(arena.allocator());
    defer pasos.deinit();
    while (true) {
        const e = (pasos.next(c.io) catch |err| {
            try fallo(c, ruta, err);
            break;
        }) orelse break;
        if (e.kind == .directory) {
            if (std.mem.eql(u8, e.basename, "node_modules")) continue;
            // Barrido habitual: las apps Electron ponen app.asar a pocos niveles.
            // Una RUTA pedida se recorre entera.
            if (!pedida and (e.depth() >= hondo or ajena(ruta, e))) continue;
            pasos.enter(c.io, e) catch |err| {
                if (err == error.AccessDenied or err == error.PermissionDenied) c.sin_ver += 1 else try fallo(c, e.path, err);
            };
            continue;
        }
        if (e.kind != .file) continue;
        const es_bin = std.mem.eql(u8, e.basename, pq.modulo);
        if (!es_bin and !std.mem.endsWith(u8, e.basename, ".asar")) continue;
        try archivo(c, orden, try std.fs.path.join(arena.allocator(), &.{ ruta, e.path }), false);
    }
}

const hondo = 5;
const ajenas = [_][]const u8{ "modules", "firmware", "debug", "locale" };

/// Carpetas del sistema enormes donde no se instala una app de escritorio.
fn ajena(ruta: []const u8, e: anytype) bool {
    if (std.mem.eql(u8, ruta, "/snap")) return e.depth() == 1 and std.ascii.indexOfIgnoreCase(e.basename, "claude") == null;
    if (!std.mem.eql(u8, ruta, "/usr/lib") or e.depth() != 1) return false;
    for (ajenas) |x| if (std.mem.eql(u8, e.basename, x)) return true;
    return false;
}

fn archivo(c: *Ctx, orden: Orden, ruta: []const u8, pedida: bool) !void {
    if (std.mem.eql(u8, std.fs.path.basename(ruta), pq.modulo)) {
        c.vistos += 1;
        c.nota(3);
        return c.w.print("SUELTO    {s}\n          Copia del módulo fuera de un paquete. Sola no se ejecuta; no la toco.\n", .{ruta});
    }
    procesar(c, orden, ruta, pedida) catch |e| try fallo(c, ruta, e);
}

fn fallo(c: *Ctx, ruta: []const u8, e: anyerror) !void {
    c.nota(2);
    try c.w.print("ERROR     {s}: {s}\n", .{ ruta, explicar(e) });
}

fn explicar(e: anyerror) []const u8 {
    return switch (e) {
        error.AccessDenied, error.PermissionDenied => "sin permiso; repite con sudo",
        error.FileNotFound => "no existe",
        error.NoEsAsar => "no es un paquete .asar válido",
        error.EncabezadoInesperado => "el paquete tiene un formato que no conozco; no lo toqué",
        error.CambioDuranteElTrabajo => "el archivo cambió mientras trabajaba; no lo toqué",
        error.SinRespaldo => "no hay un respaldo de De-Umber Finch para esta versión",
        error.RespaldoNoCuadra => "el respaldo no reproduce el original; no lo toqué",
        error.VerificacionFallida => "la comprobación final falló; no lo toqué",
        error.QuedoDistinto => "el archivo quedó distinto de lo planeado; revisa los recibos",
        error.LibroRoto => "el registro de recibos está dañado; no hice cambios",
        error.PlataformaNoSoportada => "bloquear solo está soportado en Linux; actualiza la app",
        else => @errorName(e),
    };
}

fn procesar(c: *Ctx, orden: Orden, ruta: []const u8, pedida: bool) !void {
    var arena = std.heap.ArenaAllocator.init(c.a);
    defer arena.deinit();
    const a = arena.allocator();
    const datos = try Dir.cwd().readFileAlloc(c.io, ruta, a, .limited(max_asar));
    const p = try pq.Paquete.abrir(a, datos);
    const inf = p.revisar();
    if (inf.estado == .limpio) {
        // Hay muchas apps Electron: solo se nombran si se pidieron o son de Claude.
        if (pedida or std.ascii.indexOfIgnoreCase(ruta, "claude") != null) {
            c.vistos += 1;
            try c.w.print("LIMPIO    {s}\n", .{ruta});
        }
        return;
    }
    c.vistos += 1;
    switch (orden) {
        .observar => {},
        .bloquear => if (inf.estado == .presente) return bloquear(c, a, ruta, p, inf),
        .permitir => if (inf.estado == .presente) return permitir(c, a, ruta, datos),
        .restaurar => if (inf.estado == .bloqueado) return restaurar(c, a, ruta, datos),
    }
    const sha = pq.hex(datos);
    switch (inf.estado) {
        .presente => {
            const permitido = c.libro.permitido(a, &sha) or c.otro.permitido(a, &sha);
            if (!permitido) c.nota(1);
            try c.w.print("{s} {s}\n", .{ if (permitido) "PERMITIDO" else "PRESENTE ", ruta });
            try c.w.print(
                \\          Módulo cifrado: {d} bytes, sha256 {s}
                \\          Huella {s}.
                \\          Interruptor remoto en {d} sitios; dirección de envío en {d}.
                \\          Está instalado. Eso no prueba que se haya ejecutado, ni que no.
                \\
            , .{ inf.modulo_tam, inf.modulo_sha, pq.procedencia(&inf.modulo_sha), inf.interruptores, inf.destinos });
            if (permitido) try c.w.writeAll("          Lo aceptaste para esta versión exacta de la app.\n");
        },
        .bloqueado => try c.w.print("BLOQUEADO {s}\n          Interruptor anulado, módulo vacío y dirección de envío anulada.\n", .{ruta}),
        .desconocido => {
            c.nota(3);
            try c.w.print(
                \\DUDOSO    {s}
                \\          Hay rastros de Umber Finch, pero no en la forma que sé bloquear.
                \\          módulo={d} bytes, menciones={d}, en caché precompilada={d}. No lo toqué.
                \\
            , .{ ruta, inf.modulo_tam, inf.menciones, inf.en_cache });
        },
        .limpio => unreachable,
    }
    try avisarAbierta(c, ruta);
}

fn rutaRespaldo(a: std.mem.Allocator, ruta: []const u8, sha_bloqueado: []const u8) ![]const u8 {
    return std.fmt.allocPrint(a, "{s}.de-umber-finch-{s}.json", .{ ruta, sha_bloqueado[0..16] });
}

fn bloquear(c: *Ctx, a: std.mem.Allocator, ruta: []const u8, p: pq.Paquete, inf: pq.Informe) !void {
    if (builtin.os.tag != .linux or std.mem.indexOf(u8, ruta, ".app/Contents/") != null) return error.PlataformaNoSoportada;
    const sha0 = pq.hex(p.datos);
    const eds = try p.bloquear(a);
    const nuevo = try pq.Paquete.abrir(a, p.datos);
    if (nuevo.revisar().estado != .bloqueado) return error.VerificacionFallida;
    const sha1 = pq.hex(p.datos);
    try c.w.print(
        \\PLAN      {s}
        \\          1. Anular el interruptor remoto en {d} sitios.
        \\          2. Vaciar umber-finch.bin ({d} bytes) y guardar el original.
        \\          3. Anular la dirección de envío en {d} sitio(s).
        \\          4. Recalcular las sumas internas del paquete.
        \\          Esto modifica un archivo de la app: antes {s}
        \\                                          después {s}
        \\
    , .{ ruta, inf.interruptores, inf.modulo_tam, inf.destinos, sha0, sha1 });
    if (!c.confirmo) {
        c.nota(1);
        return c.w.writeAll("          No cambié nada. Repite con --confirmo para aplicarlo.\n");
    }
    // Sin registro no hay cambio.
    try c.libro.anotar(a, .{ .accion = "bloquear", .resultado = "iniciado", .ruta = ruta, .sha_antes = &sha0, .sha_despues = &sha1 });

    const cambios = try a.alloc(Cambio, eds.len);
    for (eds, cambios) |e, *x| x.* = .{ .pos = e.pos, .antes = try std.fmt.allocPrint(a, "{x}", .{e.antes}) };
    var out: Io.Writer.Allocating = .init(a);
    var s: std.json.Stringify = .{ .writer = &out.writer, .options = .{} };
    try s.write(Respaldo{ .version = 1, .sha_original = &sha0, .sha_bloqueado = &sha1, .ediciones = cambios });
    // Primero el respaldo y luego el cambio: nunca queda un bloqueo sin vuelta atrás.
    const resp = try rutaRespaldo(a, ruta, &sha1);
    try reemplazar(c, a, resp, out.written(), ruta, null);
    try reemplazar(c, a, ruta, p.datos, ruta, &sha0);
    try comprobar(c, a, ruta, &sha1);
    try c.libro.anotar(a, .{ .accion = "bloquear", .resultado = "hecho", .ruta = ruta, .sha_antes = &sha0, .sha_despues = &sha1 });
    try c.w.print("BLOQUEADO {s}\n          {d} ediciones. Originales guardados en {s}\n", .{ ruta, eds.len, resp });
    try avisarAbierta(c, ruta);
}

fn restaurar(c: *Ctx, a: std.mem.Allocator, ruta: []const u8, datos: []u8) !void {
    const sha1 = pq.hex(datos);
    const txt = Dir.cwd().readFileAlloc(c.io, try rutaRespaldo(a, ruta, &sha1), a, .limited(64 << 20)) catch |e|
        return if (e == error.FileNotFound) error.SinRespaldo else e;
    const r = std.json.parseFromSliceLeaky(Respaldo, a, txt, .{}) catch return error.RespaldoNoCuadra;
    var i = r.ediciones.len;
    while (i > 0) {
        i -= 1;
        const x = r.ediciones[i];
        const n = x.antes.len / 2;
        if (x.pos > datos.len or n > datos.len - x.pos) return error.RespaldoNoCuadra;
        _ = std.fmt.hexToBytes(datos[x.pos..][0..n], x.antes) catch return error.RespaldoNoCuadra;
    }
    if (!std.mem.eql(u8, &pq.hex(datos), r.sha_original)) return error.RespaldoNoCuadra;
    if (!c.confirmo) return c.w.print("PLAN      {s}\n          Volver al original, con Umber Finch instalado. No cambié nada; repite con --confirmo.\n", .{ruta});
    try c.libro.anotar(a, .{ .accion = "restaurar", .resultado = "iniciado", .ruta = ruta, .sha_antes = &sha1, .sha_despues = r.sha_original });
    try reemplazar(c, a, ruta, datos, ruta, &sha1);
    try comprobar(c, a, ruta, r.sha_original);
    try c.libro.anotar(a, .{ .accion = "restaurar", .resultado = "hecho", .ruta = ruta, .sha_antes = &sha1, .sha_despues = r.sha_original });
    try c.w.print("RESTAURADO {s}\n          Idéntico al original (sha256 {s}). Umber Finch vuelve a estar instalado.\n", .{ ruta, r.sha_original });
    try avisarAbierta(c, ruta);
}

fn permitir(c: *Ctx, a: std.mem.Allocator, ruta: []const u8, datos: []const u8) !void {
    if (!c.confirmo) {
        c.nota(1);
        return c.w.print("PLAN      {s}\n          Anotar que aceptas Umber Finch en esta versión. No anoté nada; repite con --confirmo.\n", .{ruta});
    }
    const sha = pq.hex(datos);
    try c.libro.anotar(a, .{ .accion = "permitir", .resultado = "hecho", .ruta = ruta, .sha_antes = &sha, .sha_despues = &sha });
    try c.w.print("PERMITIDO {s}\n          No cambié la app. Si se actualiza, te volveré a preguntar.\n", .{ruta});
}

/// Relee del disco: el recibo «hecho» solo se escribe si el archivo quedó como se planeó.
fn comprobar(c: *Ctx, a: std.mem.Allocator, ruta: []const u8, sha: []const u8) !void {
    const d = try Dir.cwd().readFileAlloc(c.io, ruta, a, .limited(max_asar));
    if (!std.mem.eql(u8, &pq.hex(d), sha)) return error.QuedoDistinto;
}

/// Escribe en un temporal vecino y lo renombra. Copia dueño y permisos de `modelo`.
fn reemplazar(c: *Ctx, a: std.mem.Allocator, ruta: []const u8, datos: []const u8, modelo: []const u8, esperado: ?*const [64]u8) !void {
    const tmp = try std.fmt.allocPrint(a, "{s}.de-umber-finch-tmp", .{ruta});
    const m = try Dir.cwd().openFile(c.io, modelo, .{});
    defer m.close(c.io);
    const f = try Dir.cwd().createFile(c.io, tmp, .{ .exclusive = true });
    errdefer Dir.cwd().deleteFile(c.io, tmp) catch {};
    {
        defer f.close(c.io);
        try f.writeStreamingAll(c.io, datos);
        if (builtin.os.tag == .linux) {
            const L = std.os.linux;
            var sx: L.Statx = undefined;
            if (L.errno(L.statx(m.handle, "", L.AT.EMPTY_PATH, .{ .UID = true, .GID = true }, &sx)) != .SUCCESS) return error.VerificacionFallida;
            try f.setOwner(c.io, sx.uid, sx.gid);
        }
        try f.setPermissions(c.io, (try m.stat(c.io)).permissions);
        try f.sync(c.io);
    }
    if (esperado) |sha| {
        const ahora = try Dir.cwd().readFileAlloc(c.io, ruta, a, .limited(max_asar));
        if (!std.mem.eql(u8, &pq.hex(ahora), sha)) return error.CambioDuranteElTrabajo;
    }
    try Dir.rename(.cwd(), tmp, .cwd(), ruta, c.io);
}

/// Una app abierta sigue usando la copia que cargó al arrancar.
fn avisarAbierta(c: *Ctx, ruta: []const u8) !void {
    if (builtin.os.tag != .linux) return;
    const base = std.fs.path.dirname(std.fs.path.dirname(ruta) orelse return) orelse return;
    var d = Dir.cwd().openDir(c.io, "/proc", .{ .iterate = true }) catch return;
    defer d.close(c.io);
    var it = d.iterate();
    var n: usize = 0;
    while (it.next(c.io) catch null) |e| {
        _ = std.fmt.parseInt(u32, e.name, 10) catch continue;
        var nb: [64]u8 = undefined;
        var lb: [4096]u8 = undefined;
        const k = d.readLink(c.io, std.fmt.bufPrint(&nb, "{s}/exe", .{e.name}) catch continue, &lb) catch continue;
        if (k > base.len and std.mem.startsWith(u8, lb[0..k], base) and lb[base.len] == '/') n += 1;
    }
    if (n > 0) try c.w.print("          La app está abierta ({d} procesos) y usa lo que cargó al arrancar: ciérrala del todo y ábrela.\n", .{n});
}
