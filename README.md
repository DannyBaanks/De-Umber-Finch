# De-Umber Finch

[In English](#in-english)

Un botón para Linux. **Escanear:** te dice si tu Claude Desktop trae Umber Finch y si hay señales de que se ejecutó. **Quitar:** lo apaga y lo vacía. Se puede deshacer.

![La ventana de De-Umber Finch: escanear, quitar y quitado](docs/capturas/ventana.png)

> **Qué es Umber Finch.** Un módulo cifrado que Claude Desktop traía para detectar fraude. Anthropic [reconoció la prueba](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude): corrió del 15 al 27 de diciembre de 2026 en menos del 10 % de las cuentas personales. Dice que ya la apagó y que está borrando los datos. **Tener el archivo no significa que se haya ejecutado.**

## Instalar

Necesitas Ubuntu 24.04 en una PC de 64 bits (x86_64). No baja ni compila nada.

```
git clone https://github.com/DannyBaanks/De-Umber-Finch
cd De-Umber-Finch
sudo ./instalar.sh
```

Ábrelo desde tus aplicaciones. Para quitarlo: `sudo ./desinstalar.sh`. La ventana, el reporte y la terminal salen en español o en inglés, según tu sistema.

**¿Quieres que te avise?** Una actualización de Claude Desktop puede traerlo de vuelta. Con `sudo ./instalar.sh --avisar`, apt lo revisa cuando Claude Desktop cambie y te muestra una notificación si lo encuentra. Es opcional y solo avisa: quitarlo lo decides tú. Para apagarlo: `sudo ./instalar.sh --sin-aviso`.

¿Sin instalar? `bin/de-umber-finch forense` funciona solo, en cualquier Linux x86_64.

## Lo más simple: actualiza

Las versiones nuevas de Claude Desktop ya no lo traen. Usa **Quitar** si no puedes o no quieres actualizar.

| Claude Desktop para Linux | Umber Finch |
|---|---|
| 18.35363.2 a 19.9903.1 | Sin rastros |
| 19.28495.1, 19.39161.1, 19.39161.4, 19.39161.7, 19.56994.1, 20.3155.1 | **Presente** |
| 19.39161.8, 20.3155.2, 20.10192.0, 20.10192.1 | Sin rastros |

**Un número mayor no significa que esté limpia:** 19.56994.1 lo trae y 19.39161.8 no. Por eso la herramienta revisa el contenido, no el número.
Huellas SHA-256, fechas y origen de cada paquete: [docs/versiones.tsv](docs/versiones.tsv).

## Qué te dice

| Resultado | Qué significa |
|---|---|
| **Envió un informe** | Hay una marca que solo se escribe cuando el servidor lo acepta |
| **Pidió permiso** | La app le preguntó al servidor si podía revisar tu equipo. Eso pasa antes de recoger nada, así que no prueba que recogiera datos |
| **Sin señales** | No hay marcas. Es buena señal, no una garantía |

**Ver detalles** muestra todo, con tu carpeta personal cambiada por `~` y sin datos de tu cuenta, para que puedas compartirlo.

## Qué no hace

- **No dice qué datos salieron de tu PC.** La app no guarda copia del informe, y una parte iba cifrada. Lo que el código *podía* recoger, comparado con lo que Anthropic declaró, está en [docs/HALLAZGOS.md](docs/HALLAZGOS.md).
- **No descifra el módulo ni manda datos falsos.** No sirve para evadir controles antifraude.
- **No usa la red** y no toca tu chat ni la telemetría normal de la app.
- **No reconoce un módulo con otro nombre.** «Limpio» quiere decir que no están los rastros conocidos.
- **No aguanta una actualización.** Si la app se actualiza, vuelve a escanear o usa el [aviso opcional](#instalar).
- **No quita nada en macOS ni Windows.** Rompería la firma de la app. [Límites por sistema](docs/HALLAZGOS.md#límites-por-sistema).

## Cómo confiar en esto

- El código está completo aquí. `bin/de-umber-finch` se compila igual, byte por byte, con Zig 0.16.0:

  ```
  zig build --release=safe -Dtarget=x86_64-linux-musl -Dcpu=baseline
  sha256sum zig-out/bin/de-umber-finch bin/de-umber-finch
  ```

- Escanear no escribe nada y no usa la red. Compruébalo en tu PC: `bash pruebas/prueba_solo_lectura.sh /tmp/prueba`.
- Quitar cambia tres archivos internos de `app.asar` y guarda los originales. Antes de escribir comprueba que el resultado sea el esperado, y anota un recibo.
- `dpkg --verify claude-desktop` marcará `app.asar` como modificado. Es verdad: lo modificaste tú.
- También publicamos [los errores que hemos corregido](docs/HALLAZGOS.md#errores-nuestros).
- Comandos, pruebas y detalles: [docs/GUIA.md](docs/GUIA.md).

## In English

One button for Linux. **Scan** tells you if your Claude Desktop includes Umber Finch, a fraud detection module that Anthropic [tested and says it has turned off](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude). It also looks for signs that it ran. **Remove** turns it off, and you can undo it.

![The De-Umber Finch window: scan, remove and removed](docs/capturas/window-en.png)

```
git clone https://github.com/DannyBaanks/De-Umber-Finch
cd De-Umber-Finch
sudo ./instalar.sh
```

You need Ubuntu 24.04 on a 64-bit PC (x86_64). To uninstall: `sudo ./desinstalar.sh`.

- **Try updating first.** Recent versions of Claude Desktop no longer include it.
- **Optional alerts:** `sudo ./instalar.sh --avisar` scans Claude Desktop whenever apt changes it, and notifies you if it finds the module. It never removes anything by itself. `--sin-aviso` turns alerts off.
- **Having the file doesn’t mean it ran.** “It asked the server for permission” doesn’t mean it collected anything either.
- **It can’t tell you what data left your PC.** What the code *could* collect, compared with what Anthropic declared, is in the [findings](docs/FINDINGS.md), along with [our own mistakes](docs/FINDINGS.md#our-mistakes). The tool doesn’t use the network, decrypt the module or send fake data.

Everything the tool shows is in English unless your system is in Spanish: the window, the detailed report and the command line. The [guide](docs/GUIA.md) is in Spanish for now.

From a terminal, without installing:

```
bin/de-umber-finch scan        # is it installed?
bin/de-umber-finch forensics   # are there signs that it ran?
bin/de-umber-finch help        # block, allow, restore, receipts
```

## Licencia

[Apache 2.0](LICENSE). Este repositorio no contiene código de Claude Desktop ni el módulo: solo huellas, métodos y resultados. Claude es una marca de Anthropic; este proyecto no tiene relación con esa empresa.
