//! Español o inglés. Los recibos guardados no cambian de idioma: solo cambia lo que se muestra.
const std = @import("std");

/// Se fija una vez al arrancar, antes de escribir nada.
pub var espanol = false;

pub fn tr(es: []const u8, en: []const u8) []const u8 {
    return if (espanol) es else en;
}

/// Los dos formatos usan los mismos argumentos, en el mismo orden.
pub fn print(w: *std.Io.Writer, comptime es: []const u8, comptime en: []const u8, args: anytype) !void {
    if (espanol) try w.print(es, args) else try w.print(en, args);
}

/// Misma regla que los instaladores: la primera variable con valor decide; sin español, inglés.
pub fn delSistema(env: anytype) bool {
    for ([_][]const u8{ "LC_ALL", "LC_MESSAGES", "LANG" }) |k| {
        const v = env.get(k) orelse continue;
        if (v.len > 0) return std.mem.startsWith(u8, v, "es");
    }
    return false;
}
