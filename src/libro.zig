//! Registro de recibos: una línea JSON por acción, encadenada con el SHA-256 de la anterior.
//! La cadena delata ediciones o cortes por en medio. No protege de quien reescriba todo el archivo
//! ni delata que se borren las últimas líneas.
const std = @import("std");
const idioma = @import("idioma.zig");
const hex = @import("paquete.zig").hex;
const Dir = std.Io.Dir;
const Allocator = std.mem.Allocator;

pub const Hecho = struct { accion: []const u8, resultado: []const u8, ruta: []const u8, sha_antes: []const u8, sha_despues: []const u8 };
const Recibo = struct { n: usize, unix: i64, accion: []const u8, resultado: []const u8, ruta: []const u8, sha_antes: []const u8, sha_despues: []const u8, previo: []const u8 };

/// El archivo guarda siempre las mismas palabras, para que la cadena no dependa del idioma.
fn palabra(p: []const u8) []const u8 {
    if (idioma.espanol) return p;
    const en = std.StaticStringMap([]const u8).initComptime(.{ .{ "bloquear", "block" }, .{ "permitir", "allow" }, .{ "restaurar", "restore" }, .{ "iniciado", "started" }, .{ "hecho", "done" } });
    return en.get(p) orelse p;
}
const genesis: [64]u8 = @splat('0');

pub const Libro = struct {
    io: std.Io,
    carpeta: []const u8,

    fn archivo(l: Libro, a: Allocator) ![]const u8 {
        return std.fs.path.join(a, &.{ l.carpeta, "recibos.jsonl" });
    }

    fn leer(l: Libro, a: Allocator) ![]const u8 {
        return Dir.cwd().readFileAlloc(l.io, try l.archivo(a), a, .limited(64 << 20)) catch |e| if (e == error.FileNotFound) "" else e;
    }

    const Cadena = struct { recibos: []Recibo, ultimo: [64]u8 };

    fn verificar(a: Allocator, txt: []const u8) !Cadena {
        var lista: std.ArrayList(Recibo) = .empty;
        var ultimo = genesis;
        if (txt.len > 0 and txt[txt.len - 1] != '\n') return error.LibroRoto;
        var it = std.mem.tokenizeScalar(u8, txt, '\n');
        while (it.next()) |linea| {
            const r = std.json.parseFromSliceLeaky(Recibo, a, linea, .{}) catch return error.LibroRoto;
            if (r.n != lista.items.len + 1 or !std.mem.eql(u8, r.previo, &ultimo)) return error.LibroRoto;
            ultimo = hex(linea);
            try lista.append(a, r);
        }
        return .{ .recibos = lista.items, .ultimo = ultimo };
    }

    pub fn anotar(l: Libro, a: Allocator, h: Hecho) !void {
        try Dir.cwd().createDirPath(l.io, l.carpeta);
        const f = try Dir.cwd().createFile(l.io, try l.archivo(a), .{ .read = true, .truncate = false, .lock = .exclusive });
        defer f.close(l.io);
        const cadena = try verificar(a, try l.leer(a));
        var out: std.Io.Writer.Allocating = .init(a);
        var s: std.json.Stringify = .{ .writer = &out.writer, .options = .{} };
        try s.write(Recibo{
            .n = cadena.recibos.len + 1,
            .unix = @intCast(@divFloor(std.Io.Clock.now(.real, l.io).nanoseconds, std.time.ns_per_s)),
            .accion = h.accion,
            .resultado = h.resultado,
            .ruta = h.ruta,
            .sha_antes = h.sha_antes,
            .sha_despues = h.sha_despues,
            .previo = &cadena.ultimo,
        });
        try out.writer.writeByte('\n');
        try f.writePositionalAll(l.io, out.written(), try f.length(l.io));
        try f.sync(l.io);
    }

    /// La última decisión sobre esta versión exacta fue permitir. Un registro roto no cuenta.
    pub fn permitido(l: Libro, a: Allocator, sha: []const u8) bool {
        const cadena = verificar(a, l.leer(a) catch return false) catch return false;
        var si = false;
        for (cadena.recibos) |r| {
            if (!std.mem.eql(u8, r.sha_antes, sha)) continue;
            if (std.mem.eql(u8, r.accion, "permitir")) si = true;
            if (std.mem.eql(u8, r.accion, "bloquear")) si = false;
        }
        return si;
    }

    pub fn mostrar(l: Libro, a: Allocator, w: *std.Io.Writer) !u8 {
        const txt = l.leer(a) catch |e| {
            try w.print("ERROR     {s}: {s}\n", .{ l.carpeta, @errorName(e) });
            return 2;
        };
        const c = verificar(a, txt) catch {
            try idioma.print(w, "ROTO      {s}: la cadena de recibos no cuadra; alguien o algo la modificó.\n", "BROKEN    {s}: the receipt chain doesn't add up; someone or something modified it.\n", .{l.carpeta});
            return 2;
        };
        for (c.recibos) |r| {
            try w.print("{d:>4}  @{d}  {s}: {s}\n      {s}\n      {s} -> {s}\n", .{ r.n, r.unix, palabra(r.accion), palabra(r.resultado), r.ruta, r.sha_antes[0..@min(16, r.sha_antes.len)], r.sha_despues[0..@min(16, r.sha_despues.len)] });
        }
        try idioma.print(w, "CADENA OK {d} recibos en {s}. Último: {s}\n", "CHAIN OK  {d} receipts in {s}. Last: {s}\n", .{ c.recibos.len, l.carpeta, c.ultimo });
        return 0;
    }
};
