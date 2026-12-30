//! Lectura y edición de `app.asar` sin mover un solo byte de sitio.
//! Todas las ediciones conservan la longitud, así que los offsets siguen valiendo.
const std = @import("std");
const tr = @import("idioma.zig").tr;
const Allocator = std.mem.Allocator;
const Sha256 = std.crypto.hash.sha2.Sha256;

pub const interruptor = "4002574122";
pub const interruptor_nulo = "bloqueado_";
pub const destino = "device_check_token";
pub const destino_nulo = "bloqueado_por_user";
pub const modulo = "umber-finch.bin";

comptime {
    std.debug.assert(interruptor.len == interruptor_nulo.len);
    std.debug.assert(destino.len == destino_nulo.len);
}

/// Huellas ya documentadas. Una huella nueva no impide identificar el módulo:
/// la certeza viene de que coincidan a la vez archivo, interruptor, lanzador y destino.
pub fn procedencia(sha: []const u8) []const u8 {
    if (std.mem.eql(u8, sha, "141b6234bb2e3268fba32ae5892e7c3b7ad53dddcb2d2e624c09720002818429")) return tr("publicada por Objective-See (19.39161.x)", "published by Objective-See (19.39161.x)");
    if (std.mem.eql(u8, sha, "2cc5e41c52ae2337075a7d28574760d62bd96520db93f35fa37d55c605c0d2f1")) return tr("vista en Linux 19.56994.1, análisis propio del 2026-12-30", "seen on Linux 19.56994.1, our own analysis of 2026-12-30");
    if (std.mem.eql(u8, sha, "29a709f314e17c185200879cf22bf0c32558bcf9a6d5a5d1b115c93ebf04de01")) return tr("vista en Linux 19.28495.1, análisis propio del 2026-12-30", "seen on Linux 19.28495.1, our own analysis of 2026-12-30");
    if (std.mem.eql(u8, sha, "9f95cf5235891c154b92b2ab55afce0bc15e7ec924621aa1d5cce6fa2f3a3a08")) return tr("vista en Linux 20.3155.1, análisis propio del 2026-12-30", "seen on Linux 20.3155.1, our own analysis of 2026-12-30");
    return tr("no documentada; coincide la estructura, no la huella", "not documented; the structure matches, the fingerprint does not");
}

pub const Entrada = struct { ruta: []const u8, tam: usize, inicio: usize, offset_txt: []const u8 };
pub const Edicion = struct { pos: usize, antes: []const u8, despues: []const u8 };
pub const Estado = enum { limpio, presente, bloqueado, desconocido };

pub const Informe = struct {
    estado: Estado = .limpio,
    modulo_tam: usize = 0,
    modulo_vacio: bool = false,
    modulo_sha: [64]u8 = @splat('-'),
    interruptores: usize = 0,
    destinos: usize = 0,
    nulos: usize = 0,
    menciones: usize = 0,
    lanzadores: usize = 0,
    /// Rastros dentro de la caché precompilada: V8 la ejecuta en vez del JS.
    en_cache: usize = 0,
};

pub const Paquete = struct {
    datos: []u8,
    encabezado: []u8,
    entradas: []Entrada,

    pub fn abrir(a: Allocator, datos: []u8) !Paquete {
        if (datos.len < 16) return error.NoEsAsar;
        const n1 = std.mem.readInt(u32, datos[0..4], .little);
        const largo = std.mem.readInt(u32, datos[4..8], .little);
        const json_len = std.mem.readInt(u32, datos[12..16], .little);
        const base = @as(usize, 8) + largo;
        if (n1 != 4 or base > datos.len or @as(usize, 16) + json_len > base) return error.NoEsAsar;
        const enc = datos[16..][0..json_len];
        const raiz = std.json.parseFromSliceLeaky(std.json.Value, a, enc, .{ .allocate = .alloc_always }) catch return error.NoEsAsar;
        var lista: std.ArrayList(Entrada) = .empty;
        try recorrer(a, &lista, raiz, "", base, datos.len, 0);
        return .{ .datos = datos, .encabezado = enc, .entradas = lista.items };
    }

    fn recorrer(a: Allocator, lista: *std.ArrayList(Entrada), nodo: std.json.Value, prefijo: []const u8, base: usize, fin: usize, nivel: usize) !void {
        if (nivel > 64 or nodo != .object) return error.NoEsAsar;
        const hijos = nodo.object.get("files") orelse return;
        if (hijos != .object) return error.NoEsAsar;
        var it = hijos.object.iterator();
        while (it.next()) |par| {
            const v = par.value_ptr.*;
            if (v != .object) return error.NoEsAsar;
            const ruta = try std.fmt.allocPrint(a, "{s}{s}", .{ prefijo, par.key_ptr.* });
            if (v.object.get("files") != null) {
                try recorrer(a, lista, v, try std.fmt.allocPrint(a, "{s}/", .{ruta}), base, fin, nivel + 1);
                continue;
            }
            const off = v.object.get("offset") orelse continue;
            const tam = v.object.get("size") orelse continue;
            if (off != .string or tam != .integer or tam.integer < 0) return error.NoEsAsar;
            const o = std.fmt.parseInt(usize, off.string, 10) catch return error.NoEsAsar;
            const t: usize = @intCast(tam.integer);
            const ini = std.math.add(usize, base, o) catch return error.NoEsAsar;
            if ((std.math.add(usize, ini, t) catch return error.NoEsAsar) > fin) return error.NoEsAsar;
            try lista.append(a, .{ .ruta = ruta, .tam = t, .inicio = ini, .offset_txt = off.string });
        }
    }

    pub fn contenido(p: Paquete, e: Entrada) []u8 {
        return p.datos[e.inicio..][0..e.tam];
    }

    pub fn revisar(p: Paquete) Informe {
        var r: Informe = .{};
        for (p.entradas) |e| {
            const c = p.contenido(e);
            if (esModulo(e)) {
                r.modulo_tam = e.tam;
                r.modulo_vacio = std.mem.allEqual(u8, c, 0);
                r.modulo_sha = hex(c);
            } else if (esJs(e)) {
                r.interruptores += contar(c, comillas(interruptor));
                r.nulos += contar(c, comillas(interruptor_nulo));
                const m = contar(c, "umber-finch") + contar(c, "mberFinch");
                r.menciones += m;
                r.lanzadores += contar(c, "sendUmberFinch");
                if (m > 0) r.destinos += contar(c, destino);
            } else if (std.mem.endsWith(u8, e.ruta, ".jsc")) {
                // El nombre del servicio puede estar en la caché sin que la función
                // que lo dispara lo esté; solo el interruptor y el envío importan.
                r.en_cache += contar(c, interruptor) + contar(c, "sendUmberFinch");
            }
        }
        const hay_bin = r.modulo_tam > 0 and !r.modulo_vacio;
        r.estado = if (r.en_cache > 0)
            .desconocido
        else if (hay_bin and r.interruptores > 0 and r.lanzadores > 0 and r.destinos > 0)
            .presente
        else if (r.nulos > 0 and r.interruptores == 0 and !hay_bin and r.destinos == 0)
            .bloqueado
        else if (r.interruptores > 0 or r.menciones > 0 or r.modulo_tam > 0)
            .desconocido
        else
            .limpio;
        return r;
    }

    /// Planea y aplica el bloqueo en memoria. Devuelve lo necesario para deshacerlo.
    pub fn bloquear(p: Paquete, a: Allocator) ![]Edicion {
        var eds: std.ArrayList(Edicion) = .empty;
        for (p.entradas) |e| {
            const c = p.contenido(e);
            const antes_n = eds.items.len;
            if (esModulo(e)) {
                try editar(p, a, &eds, e.inicio, try a.alloc(u8, e.tam), true);
            } else if (esJs(e)) {
                const propio = contar(c, "umber-finch") + contar(c, "mberFinch") > 0;
                try sustituir(p, a, &eds, e, comillas(interruptor), comillas(interruptor_nulo));
                if (propio) try sustituir(p, a, &eds, e, destino, destino_nulo);
            }
            if (eds.items.len != antes_n) try p.rehacerHash(a, &eds, e);
        }
        return eds.items;
    }

    fn sustituir(p: Paquete, a: Allocator, eds: *std.ArrayList(Edicion), e: Entrada, de: []const u8, a_: []const u8) !void {
        const c = p.contenido(e);
        var i: usize = 0;
        while (std.mem.indexOfPos(u8, c, i, de)) |k| : (i = k + de.len)
            try editar(p, a, eds, e.inicio + k, @constCast(a_), false);
    }

    fn editar(p: Paquete, a: Allocator, eds: *std.ArrayList(Edicion), pos: usize, nuevo: []u8, ceros: bool) !void {
        if (ceros) @memset(nuevo, 0);
        const zona = p.datos[pos..][0..nuevo.len];
        try eds.append(a, .{ .pos = pos, .antes = try a.dupe(u8, zona), .despues = nuevo });
        @memcpy(zona, nuevo);
    }

    /// Actualiza en el encabezado los SHA-256 de una entrada, misma longitud.
    fn rehacerHash(p: Paquete, a: Allocator, eds: *std.ArrayList(Edicion), e: Entrada) !void {
        const enc = p.encabezado;
        const enc_pos = @intFromPtr(enc.ptr) - @intFromPtr(p.datos.ptr);
        const clave = try std.fmt.allocPrint(a, "\"size\":{d},\"offset\":\"{s}\"", .{ e.tam, e.offset_txt });
        const ini = std.mem.indexOf(u8, enc, clave) orelse return error.EncabezadoInesperado;
        if (std.mem.indexOfPos(u8, enc, ini + 1, clave) != null) return error.EncabezadoInesperado;
        const desde = ini + clave.len;
        const resto = enc[desde..];
        // Sin bloque de integridad no hay nada que recalcular.
        if (!std.mem.startsWith(u8, resto, ",\"integrity\":")) {
            if (std.mem.startsWith(u8, resto, "}")) return;
            return error.EncabezadoInesperado;
        }
        const zona = resto[0 .. std.mem.indexOf(u8, resto, "]}") orelse return error.EncabezadoInesperado];
        if (std.mem.indexOf(u8, zona, "\"algorithm\":\"SHA256\"") == null) return error.EncabezadoInesperado;
        const bloque = try numeroTras(zona, "\"blockSize\":");
        if (bloque == 0) return error.EncabezadoInesperado;
        const c = p.contenido(e);
        const h = (std.mem.indexOf(u8, zona, "\"hash\":\"") orelse return error.EncabezadoInesperado) + 8;
        try ponerHash(p, a, eds, enc_pos + desde + h, c);
        const marca = "\"blocks\":[";
        var k = (std.mem.indexOf(u8, zona, marca) orelse return error.EncabezadoInesperado) + marca.len;
        var o: usize = 0;
        while (o < c.len) : (o += bloque) {
            if (k + 66 > zona.len or zona[k] != '"' or zona[k + 65] != '"') return error.EncabezadoInesperado;
            try ponerHash(p, a, eds, enc_pos + desde + k + 1, c[o..@min(c.len, o + bloque)]);
            k += 67;
        }
        if (k != zona.len + 1) return error.EncabezadoInesperado;
    }

    fn ponerHash(p: Paquete, a: Allocator, eds: *std.ArrayList(Edicion), pos: usize, c: []const u8) !void {
        for (p.datos[pos..][0..64]) |ch| if (!std.ascii.isHex(ch)) return error.EncabezadoInesperado;
        try editar(p, a, eds, pos, try a.dupe(u8, &hex(c)), false);
    }
};

fn numeroTras(z: []const u8, marca: []const u8) !usize {
    const i = (std.mem.indexOf(u8, z, marca) orelse return error.EncabezadoInesperado) + marca.len;
    var f = i;
    while (f < z.len and std.ascii.isDigit(z[f])) f += 1;
    return std.fmt.parseInt(usize, z[i..f], 10) catch error.EncabezadoInesperado;
}
fn comillas(comptime s: []const u8) []const u8 {
    return "\"" ++ s ++ "\"";
}
fn esModulo(e: Entrada) bool {
    return std.mem.eql(u8, std.fs.path.basenamePosix(e.ruta), modulo);
}
fn esJs(e: Entrada) bool {
    return std.mem.endsWith(u8, e.ruta, ".js") or std.mem.endsWith(u8, e.ruta, ".cjs") or std.mem.endsWith(u8, e.ruta, ".mjs");
}
fn contar(c: []const u8, s: []const u8) usize {
    return std.mem.count(u8, c, s);
}
pub fn hex(c: []const u8) [64]u8 {
    var d: [32]u8 = undefined;
    Sha256.hash(c, &d, .{});
    return std.fmt.bytesToHex(d, .lower);
}
