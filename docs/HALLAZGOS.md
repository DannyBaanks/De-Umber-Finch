# Umber Finch: qué se puede demostrar

[In English](FINDINGS.md)

Análisis del 2026-12-30 sobre los paquetes oficiales de Claude Desktop para Linux amd64. El lanzador analizado es el de 19.56994.1.
Comparado con el [comunicado de Anthropic](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude), leído el 2026-12-30.
Este documento dice qué se recoge. A propósito no explica cómo falsificarlo.

## Cuatro cosas distintas

| Nivel | Qué quiere decir | Cómo se sabe | Qué no prueba |
|---|---|---|---|
| **Módulo presente** | El archivo está en tu app | `observar` | Que se ejecutara |
| **Capacidad disponible** | El código puede recoger un dato si el servidor lo pide | `pruebas/sintetico.cjs` | Que lo recogiera en tu equipo |
| **Permiso pedido** | La app preguntó al servidor si podía revisar el equipo | `forense`: `PIDIÓ PERMISO` | Que recogiera o enviara datos |
| **Ejecución demostrada** | El servidor aceptó un informe | `forense`: `ENVIADO` | Qué datos llevaba |

Las tablas de abajo hablan de **capacidad**. Lo único que habla de tu equipo es `forense`.

## Demostrado: lo que el lanzador puede recoger

`pruebas/sintetico.cjs` ejecuta el lanzador real de 19.56994.1 contra un servidor falso que pide todo.

| Dato | En el comunicado | Por dónde va |
|---|---|---|
| Procesador, núcleos, memoria, gráfica y su controlador | Sí, como «Hardware» | Legible en el informe |
| Idioma, país, zona horaria | Sí | Legible en el informe |
| Pantallas: cantidad, resolución, frecuencia, escala | **No** | Legible en el informe |
| Batería, minutos encendido, inactividad, sesión bloqueada | **No** | Legible en el informe |
| Tamaño del disco de la carpeta personal | **No** (menciona el modelo) | Legible en el informe |
| Si la app corre como root | **No** | Legible en el informe |
| Conteo de teclas, clics, movimientos y rueda durante 5 s en la ventana de Claude | **No** | Entregado al módulo cifrado |
| Proxy en uso | Sí | Entregado al módulo cifrado |
| Herramientas de desarrollador abiertas; qué almacén de claves usa | **No** | Entregado al módulo cifrado |
| Ruta de datos de la app, que suele incluir el nombre de usuario del sistema | **No** | Entregado al módulo cifrado |
| Identificador aleatorio persistente guardado en el llavero | **No** de forma explícita | Entregado al módulo cifrado |

- **Legible en el informe:** si el servidor lo pide y la app llega al último paso, ese dato sale. Viaja por HTTPS, como el resto de la app.
- **Entregado al módulo cifrado:** no se sabe si sale. Es probable, pero no está demostrado.
- El conteo no incluye qué tecla se pulsó: una tecla canario no apareció ni en los envíos ni en lo entregado al módulo.
- La lista del comunicado va precedida de «incluyó». Son **omisiones**, no una mentira demostrada.
- Anthropic afirma que no leyó chats, documentos ni nada escrito. Lo del conteo es compatible con eso: cuenta pulsaciones, no texto.

## Lo que Anthropic reconoce

- Que el código era **más amplio de lo que la prueba necesitaba** y podría haber dado acceso a datos que, según dice, no recogió. Coincide con lo que se observa en el binario nativo.
- Que causó confusión sobre qué datos se recogían y por qué, y que buscará ser más transparente.
- Que las apps de iOS y Android traían código de una prueba parecida. Dice que está apagado y que lo quitará. Aquí no se revisó.
- Que las versiones corregidas son 20.3155.2 (canal estable) y 19.39161.8 (canal escalonado). Nuestra tabla llega a lo mismo por su cuenta.

Lo que no se puede comprobar desde fuera: que los identificadores se convirtieran en huellas antes de enviarse, a cuántas cuentas llegó y que los datos se hayan borrado.
- El servidor elige qué datos pide. Esto prueba capacidad, no lo que se envió de una persona concreta.

## Demostrado: cómo está construido

- `umber-finch.bin` es WebAssembly cifrado con AES-256-GCM. La llave la entrega el servidor.
- Su respuesta también va cifrada, y el dueño del equipo no puede leerla. El resto del informe es texto legible dentro de la conexión HTTPS.
- El módulo pregunta al sistema mediante `umberFinchAsk`, en el binario nativo. Esa función rechazó (`refused`) preguntas inventadas.

## Observado en el código máquina, sin ejecutarlo

Desde `umberFinchAsk` se alcanza un ejecutor de operaciones generales: leer archivos, listar carpetas, seguir enlaces,
leer variables de entorno, listar interfaces de red, abrir sockets y cargar una biblioteca para llamar a una función suya.
Es una capacidad amplia. No se halló una lista de rutas permitidas, pero la lectura fue parcial y no prueba que no exista.

## No demostrado

- Qué preguntas hace el módulo cifrado. Los números de serie, el TPM, la VPN, el antivirus y las «herramientas específicas» no se pueden confirmar ni desmentir.
- Que haya leído chats, documentos o texto escrito. **No hay ninguna prueba de eso.**
- Que el servidor pueda añadir preguntas nuevas fuera de las que trae el módulo.

## Señales de ejecución en un equipo

- `~/.config/Claude/umber-finch.json`: la app lo escribe justo antes de pedir permiso al servidor, al abrirse o iniciar sesión. En ese momento no ha recogido nada. Con `--sin-permiso`, el servidor falso dice que no: queda esta marca, sale un solo mensaje, no se hace ninguna comprobación del equipo y el módulo no se abre. Ese mensaje sí lleva la cuenta y, si existe, el identificador de dispositivo que ya usa la app. El comunicado describe lo mismo: la app crea el archivo al pedir permiso, antes de recoger nada.
- `umber-finch-3.json`: se escribe solo si el servidor aceptó el informe final y se creó el identificador persistente. Si existe, hubo envío. Comprobado con `pruebas/sintetico.cjs`, con y sin `--rechazar`.
- `de-umber-finch forense` revisa estas marcas, el historial de versiones y los registros.
- Si faltan, es una señal fuerte de que no corrió por esas vías. La vía `grant` no deja la primera marca, y los archivos se pueden borrar.

## Errores nuestros

| Qué decíamos | Qué era | Corregido |
|---|---|---|
| Escanear «solo lee» | `observar` anotaba un recibo en su propia carpeta. No tocaba Claude, pero sí escribía | 2026-12-30, antes de publicar. Ahora hay una prueba que lo vigila |
| `umber-finch.json` significa que Umber Finch «arrancó», como ejecución demostrada | Solo significa que la app pidió permiso. Podía alarmar a alguien a quien nunca le recogieron nada | 2026-12-30, después de publicar |
| El comunicado omitía datos, sin contar lo que sí admitía | Faltaba decir que reconoce que el código era demasiado amplio, y que hubo código parecido en los teléfonos | 2026-12-30, después de publicar |
| El informe entero «iba cifrado» | Solo la parte del módulo. Lo demás es legible: pantallas, batería, inactividad y disco salen si el servidor los pide | 2026-12-30, después de publicar |

Los tres últimos se podían ver en el lanzador que ya habíamos leído o en el comunicado que ya citábamos. ¿Ves otro? Abre un *issue*.

## Lo que no se hizo

No se descifró el módulo, no se pidió la llave al servidor y no se parchó el candado de `umberFinchAsk`.
Este repositorio no incluye código de Anthropic.

## Versiones revisadas

15 paquetes oficiales `.deb` amd64, bajados el 2026-12-30 del repositorio apt de Anthropic (`downloads.claude.ai`).
6 traen el módulo. El SHA-256 de cada paquete coincide con el del índice de apt.

| Claude Desktop | Publicada (UTC) | Umber Finch | Módulo |
|---|---|---|---|
| 18.35363.2 | 2026-12-04 23:30 | Sin rastros | — |
| 18.57950.1 | 2026-12-09 18:52 | Sin rastros | — |
| 18.57950.2 | 2026-12-10 01:25 | Sin rastros | — |
| 19.9903.0 | 2026-12-10 21:21 | Sin rastros | — |
| 19.9903.1 | 2026-12-11 07:23 | Sin rastros | — |
| 19.28495.1 | 2026-12-15 22:21 | **Presente** | 52777 bytes, `29a709f3…` |
| 19.39161.1 | 2026-12-18 00:22 | **Presente** | 191337 bytes, `141b6234…` |
| 19.39161.4 | 2026-12-19 00:07 | **Presente** | 191337 bytes, `141b6234…` |
| 19.39161.7 | 2026-12-21 19:34 | **Presente** | 191337 bytes, `141b6234…` |
| 19.39161.8 | 2026-12-28 03:31 | Sin rastros | — |
| 19.56994.1 | 2026-12-22 23:18 | **Presente** | 254789 bytes, `2cc5e41c…` |
| 20.3155.1 | 2026-12-24 23:17 | **Presente** | 255597 bytes, `9f95cf52…` |
| 20.3155.2 | 2026-12-28 04:48 | Sin rastros | — |
| 20.10192.0 | 2026-12-30 00:42 | Sin rastros | — |
| 20.10192.1 | 2026-12-30 06:02 | Sin rastros | — |

- La fecha es la que declara el servidor de descargas (`Last-Modified`).
- El módulo cambió 3 veces durante la prueba.
- Las versiones con el módulo se publicaron del 15 al 24 de diciembre. Las dos primeras sin él, 19.39161.8 y 20.3155.2, salieron el 28 a las 03:31 y 04:48 UTC: la noche del 27 en América. Encaja con las fechas del comunicado.
- En las 6 se probó bloquear, validar las sumas internas y restaurar el original exacto.

[versiones.tsv](versiones.tsv) tiene los datos completos: huellas del paquete y del módulo, rastros, tamaño y dirección de origen.
`rastros_app` cuenta, en este orden, `umber-finch`, `umberFinch`, `device_check_token` y `4002574122` en `app.asar`; `rastros_nativo`, las menciones en el binario nativo.

### Repetir el análisis

```
bash pruebas/revisar_version.sh 19.56994.1 CARPETA
```

Baja el paquete oficial, comprueba su huella e imprime la misma fila de la tabla. Usa dos métodos separados: la herramienta y un conteo de bytes con `grep`. No instala nada.
Anthropic puede retirar paquetes viejos; en ese caso quedan las huellas para comparar una copia tuya.

## Límites por sistema

| Sistema | Detectar | Señales de ejecución | Quitar |
|---|---|---|---|
| Linux x86_64, paquete `.deb` oficial | Probado en las 15 versiones | Probado con datos sintéticos y en un equipo real | Probado sobre copias de las 6 que lo traen |
| Linux ARM64 | `NO PROBADO`: hay paquetes, no se revisaron | `NO PROBADO` | El programa publicado no corre ahí |
| Flatpak, Snap, AppImage y empaquetados de terceros | `NO PROBADO` | Falta el historial de versiones; busca las marcas en la carpeta habitual | `NO PROBADO` |
| macOS, Windows | `NO PROBADO` | `NO PROBADO` | No: rompería la firma de la app. Actualiza |
| iOS, Android | No se revisó; Anthropic dice que había código parecido | No se revisó | No aplica. Actualiza |

Un número de versión fuera de la tabla sale como «versión que no he analizado». `observar` funciona igual, porque mira el contenido.

## Qué se publica y qué no

El módulo, los paquetes y los respaldos son componentes de Anthropic y **no están aquí**. `pruebas/prueba_sin_ajenos.sh` falla si alguno se cuela.
Para reproducir el análisis bastan las huellas, el método y tu propia copia.
