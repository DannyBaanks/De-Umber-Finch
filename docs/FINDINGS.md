# Umber Finch: what can be shown

[En español](HALLAZGOS.md)

Analysis from 2026-12-30 of the official Claude Desktop packages for Linux amd64. The launcher analyzed is the one in 19.56994.1.
Compared with [Anthropic’s statement](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude), read on 2026-12-30. Only the words in quotation marks are Anthropic’s; the rest is our summary.
This document says what is collected. It deliberately doesn’t explain how to fake it.

## Four different things

| Level | What it means | How to tell | What it doesn’t prove |
|---|---|---|---|
| **Module present** | The file is in your app | `scan` | That it ran |
| **Capability available** | The code can collect a piece of data if the server asks for it | `pruebas/sintetico.cjs` | That it collected it on your computer |
| **Permission requested** | The app asked the server if it could check the computer | `forensics`: `ASKED PERMISSION` | That it collected or sent data |
| **Execution shown** | The server accepted a report | `forensics`: `SENT` | What data it contained |

The tables below are about **capability**. Only `forensics` says anything about your computer.

## Shown: what the launcher can collect

`pruebas/sintetico.cjs` runs the real launcher from 19.56994.1 against a fake server that asks for everything.

| Data | In the statement | Where it goes |
|---|---|---|
| Processor, cores, memory, graphics card and its driver | Yes, as hardware | Readable in the report |
| Language, country, time zone | Yes | Readable in the report |
| Screens: number, resolution, refresh rate, scale | **No** | Readable in the report |
| Battery, minutes since startup, idle time, locked session | **No** | Readable in the report |
| Size of the disk that holds the home folder | **No** (it mentions the model) | Readable in the report |
| Whether the app runs as root | **No** | Readable in the report |
| Count of key presses, clicks, mouse movements and scrolling for 5 s in the Claude window | **No** | Handed to the encrypted module |
| Proxy in use | Yes | Handed to the encrypted module |
| Whether developer tools are open; which key store it uses | **No** | Handed to the encrypted module |
| Path of the app’s data, which usually includes the system username | **No** | Handed to the encrypted module |
| Persistent random identifier stored in the keyring | **Not** explicitly | Handed to the encrypted module |

- **Readable in the report:** if the server asks for it and the app reaches the last step, that data leaves the computer. It travels over HTTPS, like the rest of the app’s traffic.
- **Handed to the encrypted module:** we don’t know if it leaves. It’s likely, but not shown.
- The count doesn’t include which key was pressed: a canary key didn’t appear in what was sent or in what was handed to the module.
- The statement introduces its list with “included”. These are **omissions**, not a proven lie.
- Anthropic says it didn’t read chats, documents or anything people typed. The count is compatible with that: it counts key presses, not text.

## What Anthropic acknowledges

- That the code was “broader than the test required, and could have allowed for access to data that we did not collect.” This matches what we see in the native binary.
- That it caused confusion about what data was being collected and why, and that it will try to be more transparent.
- That the iOS and Android apps contained code from a similar test. It says that code is off and will be removed. We didn’t check it.
- That the fixed versions are 20.3155.2 (stable channel) and 19.39161.8 (staged channel). Our table reaches the same result independently.

What can’t be checked from outside: that identifiers were hashed before being sent, how many accounts it reached, and that the data has been deleted.

The server chooses what data to ask for. This shows capability, not what was sent about any particular person.

## Shown: how it’s built

- `umber-finch.bin` is WebAssembly encrypted with AES-256-GCM. The server provides the key.
- Its answer is encrypted too, and the owner of the computer can’t read it. The rest of the report is readable text inside the HTTPS connection.
- The module queries the system through `umberFinchAsk`, in the native binary. That function rejected (`refused`) made-up questions.

## Seen in the machine code, without running it

From `umberFinchAsk` you can reach a general-purpose operation runner: read files, list folders, follow links,
read environment variables, list network interfaces, open sockets, and load a library to call one of its functions.
That’s a broad capability. We found no list of allowed paths, but our reading was partial and doesn’t prove there isn’t one.

## Not shown

- What questions the encrypted module asks. Serial numbers, the TPM, the VPN, the antivirus and checks for specific tools can’t be confirmed or ruled out.
- That it read chats, documents or typed text. **There is no evidence of that.**
- That the server can add new questions beyond the ones in the module.

## Signs that it ran on a computer

- `~/.config/Claude/umber-finch.json`: the app writes it just before asking the server for permission, when it opens or you sign in. At that point it has collected nothing. With `--sin-permiso`, the fake server says no: this mark stays, a single message goes out, no check of the computer is made and the module isn’t opened. That message does carry the account and, if there is one, the device identifier the app already uses. The statement describes the same thing: the app creates the file when it asks for permission, before collecting anything.
- `umber-finch-3.json`: written only if the server accepted the final report and the persistent identifier was created. If it exists, something was sent. Checked with `pruebas/sintetico.cjs`, with and without `--rechazar`.
- `de-umber-finch forensics` checks these marks, the version history and the logs.
- If they’re missing, that’s a strong sign that it didn’t run through those paths. The `grant` path doesn’t leave the first mark, and files can be deleted.

## Our mistakes

| What we said | What was true | Corrected |
|---|---|---|
| Scanning is “read-only” | `scan` recorded a receipt in its own folder. It didn’t touch Claude, but it did write | 2026-12-30, before publishing. A test now guards against it |
| `umber-finch.json` means Umber Finch “started”, as shown execution | It only means the app asked for permission. It could alarm someone whose data was never collected | 2026-12-30, after publishing |
| The statement left data out, without mentioning what it did admit | We should have said that it acknowledges the code was too broad, and that similar code was in the phone apps | 2026-12-30, after publishing |
| The whole report “was encrypted” | Only the module’s part. The rest is readable: screens, battery, idle time and disk size leave if the server asks for them | 2026-12-30, after publishing |

The last three were visible in the launcher we had already read or in the statement we were already citing. See another one? Open an issue.

## What we didn’t do

We didn’t decrypt the module, ask the server for the key or patch the lock on `umberFinchAsk`.
This repository contains no Anthropic code.

## Versions checked

15 official amd64 `.deb` packages, downloaded on 2026-12-30 from Anthropic’s apt repository (`downloads.claude.ai`).
6 include the module. The SHA-256 of each package matches the one in the apt index.

| Claude Desktop | Published (UTC) | Umber Finch | Module |
|---|---|---|---|
| 18.35363.2 | 2026-12-04 23:30 | No traces | — |
| 18.57950.1 | 2026-12-09 18:52 | No traces | — |
| 18.57950.2 | 2026-12-10 01:25 | No traces | — |
| 19.9903.0 | 2026-12-10 21:21 | No traces | — |
| 19.9903.1 | 2026-12-11 07:23 | No traces | — |
| 19.28495.1 | 2026-12-15 22:21 | **Present** | 52777 bytes, `29a709f3…` |
| 19.39161.1 | 2026-12-18 00:22 | **Present** | 191337 bytes, `141b6234…` |
| 19.39161.4 | 2026-12-19 00:07 | **Present** | 191337 bytes, `141b6234…` |
| 19.39161.7 | 2026-12-21 19:34 | **Present** | 191337 bytes, `141b6234…` |
| 19.39161.8 | 2026-12-28 03:31 | No traces | — |
| 19.56994.1 | 2026-12-22 23:18 | **Present** | 254789 bytes, `2cc5e41c…` |
| 20.3155.1 | 2026-12-24 23:17 | **Present** | 255597 bytes, `9f95cf52…` |
| 20.3155.2 | 2026-12-28 04:48 | No traces | — |
| 20.10192.0 | 2026-12-30 00:42 | No traces | — |
| 20.10192.1 | 2026-12-30 06:02 | No traces | — |

- The date is the one the download server gives (`Last-Modified`).
- The module changed 3 times during the test.
- The versions with the module were published from December 15 to 24. The first two without it, 19.39161.8 and 20.3155.2, came out on the 28th at 03:31 and 04:48 UTC: the night of the 27th in the Americas. This fits the dates in the statement.
- On all 6 we tested blocking, validating the internal checksums and restoring the exact original.

[versiones.tsv](versiones.tsv) has the full data: package and module fingerprints, traces, size and source address.
`rastros_app` counts, in this order, `umber-finch`, `umberFinch`, `device_check_token` and `4002574122` in `app.asar`; `rastros_nativo` counts the mentions in the native binary.

### Repeat the analysis

```
bash pruebas/revisar_version.sh 19.56994.1 FOLDER
```

It downloads the official package, checks its fingerprint and prints the same row of the table, in Spanish. It uses two separate methods: the tool, and a byte count with `grep`. It installs nothing.
Anthropic may withdraw old packages; in that case, the fingerprints remain so you can compare a copy of your own.

## Limits by system

| System | Detect | Signs that it ran | Remove |
|---|---|---|---|
| Linux x86_64, official `.deb` package | Tested on all 15 versions | Tested with synthetic data and on one real computer | Tested on copies of the 6 that include it |
| Linux ARM64 | `NOT TESTED`: packages exist, we didn’t check them | `NOT TESTED` | The published program doesn’t run there |
| Flatpak, Snap, AppImage and third-party packages | `NOT TESTED` | No version history; it looks for the marks in the usual folder | `NOT TESTED` |
| macOS, Windows | `NOT TESTED` | `NOT TESTED` | No: it would break the app’s signature. Update instead |
| iOS, Android | Not checked; Anthropic says they had similar code | Not checked | Doesn’t apply. Update instead |

A version number outside the table appears as “version I haven't analyzed”. `scan` works the same, because it looks at the contents.

## What is published and what isn’t

The module, the packages and the backups are Anthropic components and **aren’t here**. `pruebas/prueba_sin_ajenos.sh` fails if one slips in.
The fingerprints, the method and your own copy are enough to reproduce the analysis.
