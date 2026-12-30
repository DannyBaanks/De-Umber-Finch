# De-Umber Finch · guía

## Lo que viniste a hacer

```
de-umber-finch observar
```

Te dice si tu Claude Desktop trae Umber Finch. No escribe nada, ni siquiera en su propia carpeta. La ventana hace lo mismo con un botón.

## La regla de oro

**Tú decides.** Nada se modifica sin `--confirmo`. Si el programa no reconoce el módulo con certeza, no lo toca.

## Qué hace y qué no

Umber Finch es un módulo cifrado de Claude Desktop que revisaba el equipo por orden del servidor.
Anthropic dice que [cerró la prueba y está quitando el código](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude).

`bloquear` cambia tres archivos dentro de `app.asar`:

1. El **interruptor remoto** pasa a tener un nombre que el servidor no conoce. Para la app queda apagado.
2. `umber-finch.bin` se llena de ceros. El original se guarda en el respaldo.
3. La **dirección de envío** deja de existir.

**El respaldo lleva el módulo original.** Se guarda junto a `app.asar` como `app.asar.de-umber-finch-….json`, no sale de tu PC
y hace falta para `restaurar`. No lo compartas ni lo subas a un repositorio: es un componente de Anthropic.

No abre conexiones, no descifra el módulo, no manda datos falsos y no toca la telemetría normal ni el tráfico de tu chat.

**Por qué no hay modo aislado.** El módulo sale por el mismo proceso y la misma red que el chat. Quitarle la red
se la quita a la app entera. Además, solo arranca con una llave que entrega el servidor.

## Instalar

`sudo ./instalar.sh`, o usa `bin/de-umber-finch` directo. Para compilar, con Zig 0.16.0:

```
zig build --release=safe -Dtarget=x86_64-linux-musl -Dcpu=baseline
```

### El aviso opcional de apt

`sudo ./instalar.sh --avisar` pone `/etc/apt/apt.conf.d/90de-umber-finch`. Cuando apt termina, y solo si los paquetes internos de Claude Desktop cambiaron, corre `observar` como root.

| Encuentra | Qué hace |
|---|---|
| El módulo, rastros desconocidos o un error | Una línea en la terminal y una notificación |
| Nada, o ya lo habías quitado o permitido | Una línea en la terminal |

- **No quita nada** y no hace fallar a apt, aunque el escaneo falle.
- Recuerda lo último que revisó en `/var/lib/de-umber-finch/aviso-apt`, para no repetirse. El escaneo en sí no escribe.
- Solo vigila `/usr/lib/claude-desktop`, el paquete oficial.
- Se quita con `--sin-aviso` o con `desinstalar.sh`. Reinstalar sin opciones lo deja como estaba.

## Comandos

**Idioma.** Sale en español si tu sistema está en español y en inglés en los demás casos. `--idioma es` o `--idioma en` lo cambian. Si un script lee la salida, fija el idioma o usa el código de salida, que es el mismo en los dos.
Las órdenes valen en ambos idiomas, sea cual sea el tuyo:

| Español | Inglés |
|---|---|
| `observar`, `bloquear`, `permitir`, `restaurar` | `scan`, `block`, `allow`, `restore` |
| `forense`, `recibos`, `ayuda` | `forensics`, `receipts`, `help` |
| `--confirmo`, `--registro`, `--casa`, `--idioma` | `--confirm`, `--log`, `--home`, `--lang` |

El archivo de recibos guarda siempre las mismas palabras, en español; solo cambia cómo se muestran.

Las salidas de abajo son reales, del 2026-12-30.

### `observar`

Con Claude Desktop 19.56994.1 abierto.

```
$ de-umber-finch observar
LIMPIO    /usr/lib/claude-desktop/resources/ion-dist.asar
PRESENTE  /usr/lib/claude-desktop/resources/app.asar
          Módulo cifrado: 254789 bytes, sha256 2cc5e41c52ae2337075a7d28574760d62bd96520db93f35fa37d55c605c0d2f1
          Huella vista en Linux 19.56994.1, análisis propio del 2026-12-30.
          Interruptor remoto en 2 sitios; dirección de envío en 1.
          Está instalado. Eso no prueba que se haya ejecutado, ni que no.
          La app está abierta (11 procesos) y usa lo que cargó al arrancar: ciérrala del todo y ábrela.
NOTA      2 carpetas sin permiso de lectura; con sudo se incluyen.
(código 1)
```

Las siguientes son sobre un paquete de muestra diminuto.

### `bloquear RUTA`

Sin confirmar, solo enseña el plan.

```
$ de-umber-finch bloquear RUTA
PLAN      /tmp/muestra/Claude/resources/app.asar
          1. Anular el interruptor remoto en 1 sitios.
          2. Vaciar umber-finch.bin (2 bytes) y guardar el original.
          3. Anular la dirección de envío en 1 sitio(s).
          4. Recalcular las sumas internas del paquete.
          Esto modifica un archivo de la app: antes 55ef3ca6d327fef5cbbe790b28c2c7c25eed890ca6e2fe5125593fd8381bfa3f
                                          después 7c0d9e9b18181845e93f9fc04a1bf7534154e65073a714decaae4a98f5a7b3db
          No cambié nada. Repite con --confirmo para aplicarlo.
(código 1)
```

### `permitir RUTA --confirmo`

Para aceptar la telemetría a sabiendas.

```
$ de-umber-finch permitir RUTA --confirmo
PERMITIDO /tmp/muestra/Claude/resources/app.asar
          No cambié la app. Si se actualiza, te volveré a preguntar.
(código 0)
```

### `bloquear RUTA --confirmo`

Lo desactiva. Sobre la app instalada necesita `sudo`.

```
$ de-umber-finch bloquear RUTA --confirmo
PLAN      /tmp/muestra/Claude/resources/app.asar
          1. Anular el interruptor remoto en 1 sitios.
          2. Vaciar umber-finch.bin (2 bytes) y guardar el original.
          3. Anular la dirección de envío en 1 sitio(s).
          4. Recalcular las sumas internas del paquete.
          Esto modifica un archivo de la app: antes 55ef3ca6d327fef5cbbe790b28c2c7c25eed890ca6e2fe5125593fd8381bfa3f
                                          después 7c0d9e9b18181845e93f9fc04a1bf7534154e65073a714decaae4a98f5a7b3db
BLOQUEADO /tmp/muestra/Claude/resources/app.asar
          7 ediciones. Originales guardados en /tmp/muestra/Claude/resources/app.asar.de-umber-finch-7c0d9e9b18181845.json
(código 0)
```

### `restaurar RUTA --confirmo`

Deja el archivo idéntico al original.

```
$ de-umber-finch restaurar RUTA --confirmo
RESTAURADO /tmp/muestra/Claude/resources/app.asar
          Idéntico al original (sha256 55ef3ca6d327fef5cbbe790b28c2c7c25eed890ca6e2fe5125593fd8381bfa3f). Umber Finch vuelve a estar instalado.
(código 0)
```

### `forense`

Busca señales de que se ejecutó en tu equipo. Solo lee. Cambia tu carpeta por `~` y no muestra cuentas ni claves, para que puedas compartir el resultado.

```
$ de-umber-finch forense
1. Versiones instaladas durante la prueba (15 al 27 de diciembre de 2026)
  2026-12-12 08:43:10 -> 2026-12-23 12:08:40  19.9903.1: sin rastros conocidos
  2026-12-23 12:08:40 -> 2026-12-30 12:30:18  19.56994.1: TRAE el módulo
2. Marcas de ejecución
  ~/.config/Claude
    Marca de permiso pedido (umber-finch.json): no existe
    Marca de informe aceptado (umber-finch-3.json): no existe
    Registros del 2026-09-23 al 2026-12-30: 0 mención(es)
    Interruptor remoto en la última copia guardada: apagado
3. Conclusión
  SIN SEÑALES   No hay marcas de que se ejecutara. Es buena señal, no una garantía.
(código 0; salida recortada)
```

| Dice | Código | Significa |
|---|---|---|
| `ENVIADO` | 1 | El servidor aceptó al menos un informe |
| `PIDIÓ PERMISO` | 1 | La app preguntó al servidor, o lo intentó. No prueba que recogiera ni enviara datos |
| `SIN SEÑALES` | 0 | No hay marcas. Buena señal, no garantía |
| `SIN EXPOSICIÓN CONOCIDA` | 0 | Ninguna versión registrada en esas fechas trae rastros |
| `NO CONCLUYENTE` | 3 | Hay algo que no pudo leer |
| `SIN DATOS` | 3 | No hay rastro de Claude Desktop |

Para otro usuario o un disco montado: `--casa CARPETA --dpkg CARPETA`. El historial de versiones solo existe en Debian y Ubuntu.
En macOS y Windows busca las marcas en las carpetas habituales, pero está `NO PROBADO`.

### `recibos`

Cada cambio, con sus huellas de antes y después. Mirar no deja recibo.

```
$ de-umber-finch recibos
   1  @1798654559  permitir: hecho
      /tmp/muestra/Claude/resources/app.asar
      55ef3ca6d327fef5 -> 55ef3ca6d327fef5
   2  @1798654560  bloquear: iniciado
      /tmp/muestra/Claude/resources/app.asar
      55ef3ca6d327fef5 -> 7c0d9e9b18181845
   3  @1798654562  bloquear: hecho
      /tmp/muestra/Claude/resources/app.asar
      55ef3ca6d327fef5 -> 7c0d9e9b18181845
   4  @1798654562  restaurar: iniciado
      /tmp/muestra/Claude/resources/app.asar
      7c0d9e9b18181845 -> 55ef3ca6d327fef5
   5  @1798654564  restaurar: hecho
      /tmp/muestra/Claude/resources/app.asar
      7c0d9e9b18181845 -> 55ef3ca6d327fef5
CADENA OK 5 recibos en /tmp/muestra/reg. Último: c848cfa495ac93b43ef44facdc8321fb55342814dce6a86bb16ae19f33f8447c
(código 0)
```

## Cómo leer la salida

| Dice | Código | Significa | Qué hacer |
|---|---|---|---|
| `LIMPIO` | 0 | No hay rastros conocidos | Nada |
| `BLOQUEADO` | 0 | Está desactivado | Nada |
| `PERMITIDO` | 0 | Lo aceptaste para esa versión exacta | Nada |
| `PRESENTE` | 1 | Está instalado; no dice si corrió | Actualizar, bloquear o permitir |
| `PLAN` | 1 | Lo que haría; no cambió nada | Repetir con `--confirmo` |
| `ERROR` | 2 | No pudo leer o escribir | Leer el motivo; suele faltar `sudo` |
| `DUDOSO` | 3 | Hay rastros en una forma desconocida | No lo toca; pedir análisis |
| `SUELTO` | 3 | Copia del módulo fuera de la app | No se ejecuta sola |

## Trampas

- **Cierra la app del todo después de bloquear.** Si sigue abierta, usa lo que cargó al arrancar.
- **Una actualización quita el bloqueo**, porque reemplaza el archivo. Vuelve a correr `observar`.
- **`dpkg --verify claude-desktop` marcará `app.asar` como modificado.** Es verdad: lo modificaste tú.
- **Con `sudo` los recibos van a `/var/lib/de-umber-finch`**; sin `sudo`, a `~/.local/state/de-umber-finch`.
- **La caché precompilada (`.jsc`) manda sobre el JS.** Si el interruptor aparece ahí, cambiar el JS no sirve; sale `DUDOSO`.
- **Solo Linux para bloquear.** En macOS y Windows rompería la firma de la app; ahí usa `observar` y actualiza.
- **El barrido habitual baja 5 niveles.** Si instalaste la app en un lugar raro, pasa la RUTA.

## Versiones revisadas

Ver [HALLAZGOS.md](HALLAZGOS.md#versiones-revisadas).

## Límites

- Busca Umber Finch por nombre y estructura. Un módulo con otros nombres no lo vería: `LIMPIO` no es garantía.
- `forense` encuentra marcas de ejecución si existen. Que falten no prueba que nunca corrió.
- Los recibos delatan cambios por en medio. No protegen de quien reescriba todo el registro ni avisan si borran el final.

## Pruebas

Cada una recibe una carpeta temporal vacía. Ninguna modifica tu Claude Desktop instalado.

```
bash pruebas/prueba_forense.sh  CARPETA             # orden forense, datos sintéticos
bash pruebas/prueba_idioma.sh   CARPETA             # español e inglés: mismos resultados, sin mezclar idiomas
bash pruebas/prueba_solo_lectura.sh CARPETA         # escanear no escribe ni usa la red, en tu instalación real
bash pruebas/prueba_sin_ajenos.sh                   # el repositorio no lleva componentes de Anthropic
bash pruebas/revisar_version.sh VERSION CARPETA     # repite el análisis de un paquete oficial
bash pruebas/prueba_ventana.sh  CARPETA             # la ventana real, con clics, en una pantalla virtual
bash pruebas/prueba_aviso.sh CARPETA                # el aviso, con apt real en una jaula y un paquete de mentira
bash pruebas/prueba_instalar.sh CARPETA             # instala y desinstala dentro de una jaula
bash pruebas/prueba.sh APP_ASAR CARPETA             # bloqueo y restauración sobre una copia de tu app.asar
node pruebas/sintetico.cjs LANZADOR.js [--rechazar | --sin-permiso] # el lanzador real contra un servidor falso
```

`pruebas/juez.py` revisa los paquetes sin usar nada del código Zig. El lanzador no se incluye: es código de Anthropic. Se extrae de tu propia copia
de 19.56994.1 con `python3 -I pruebas/juez.py extraer APP_ASAR exports.sendUmberFinch LANZADOR.js`.

**`NO PROBADO`:** la ventana de contraseña del sistema con una contraseña real. Las pruebas usan un `pkexec` falso que cancela.
Tampoco la notificación del aviso en un escritorio real: la prueba anota a quién se la mandaría y con qué texto. `IDIOMA=en_US.UTF-8` prueba la ventana en inglés.
