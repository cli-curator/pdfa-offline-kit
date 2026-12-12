# Supported and unsupported environments

Two gates decide whether this kit runs: the **operating system**, and whether the **AI platform running it** can actually execute commands.

One-sentence conclusion: **it runs only on ordinary x86_64 Linux, driven by an AI that can execute shell commands and reach the files.** Miss either gate and nothing installs.

---

## 1. Operating system / architecture

### Supported

| Item | Requirement |
|---|---|
| Architecture | `x86_64` (amd64) |
| OS | Ubuntu 20.04+ / Debian 11+ / RHEL 8+ / CentOS Stream / Fedora / openSUSE, or any same-generation glibc distribution |
| C library | **glibc ≥ 2.28** |
| Base tools | `sh`, `unzip`, `tar`, `sha256sum`, `curl` or `wget` |
| Privileges | root for `/opt`; none for a home-directory install |
| Disk | 315 MB of bundles, ~730 MB installed |

### Not supported

| Environment | Where it breaks | Workaround |
|---|---|---|
| **Android / Termux** | Android uses bionic libc, not glibc. These are x86_64 + glibc dynamically linked binaries → `Exec format error` or `GLIBC_x.xx not found` | None. Upload the PDF from the phone, compute on a desktop |
| **Alpine / musl** | musl is not ABI-compatible with glibc binaries | Switch to a Debian/Ubuntu image, or install `gcompat` in Alpine and accept the risk |
| **distroless / scratch / slim containers** | No shell, no `unzip`/`tar`, no glibc toolchain — `install.sh` cannot execute at all | Use a full image such as `ubuntu:22.04` |
| **ARM / arm64 / Apple Silicon** | Architecture mismatch | `--platform linux/amd64` under Docker with qemu — **slow, and the JRE crashes intermittently; not guaranteed** |
| **WSL1** | Incomplete syscall compatibility layer, the JRE will not start | Upgrade to WSL2 |
| **macOS / Windows** | The binaries are Linux ELF, and the scripts detect the platform via `uname`/`/proc` | Use Docker or a Linux machine |

---

## 2. AI / platform capability

Being able to open this page does not mean being able to run this kit. Four requirements:

1. **Can execute shell commands** — not "generate text", but actually run `sh install-all.sh` and read the output
2. **Has a writable filesystem** — at least 1 GB, writable at `/opt` or `$HOME`
3. **Can obtain the binaries** — either `curl` 315 MB, or receive a zip you upload
4. **Hosts on x86_64 Linux with glibc** — see the previous section

### Four kinds of platform that cannot run it

| Platform type | Typical form | Which requirement fails | What it can still do for you |
|---|---|---|---|
| **Chat-only AI** | Web chat, text in / text out | ①②③ — no command execution, no persistent disk, no way to obtain binaries | Have it read this repository's README and write the install commands for you; you paste back the `pdfa check` output and it explains the clause numbers |
| **API-only sandbox** | API playground, request tester | ①③ — a single HTTP request/response, no shell, no disk | It can inspect release JSON and check whether assets are complete; it cannot install |
| **Platforms without file upload** | A text box and nothing else | ③ — cannot obtain the zip, cannot obtain your PDF | Advice and commands only; it never touches your files |
| **Office-only AI** | Word / Excel / PPT assistant | ① — the sandbox only manipulates document objects, no shell, no system packages | It can extract PDF text and edit documents; it cannot perform clause-by-clause ISO 19005 compliance judgement |

### Why "can chat" is not "can run"

A language model can recite PDF/A clause numbers, but **deciding whether a specific file complies requires running veraPDF's machine checks clause by clause** — that is deterministic computation, not a language skill. An AI without a shell can only guess, and a guessed `PASS` is worth nothing.

That is the design of this kit: **the AI calls, veraPDF judges.** The precondition is that the AI can actually make the call.

---

## 3. Paste this to your AI and let it self-check

```
Run these in order and paste the output back verbatim:
uname -s; uname -m; getconf GNU_LIBC_VERSION; command -v unzip tar sha256sum curl wget
```

Verdict:

- `Linux` + `x86_64` + `glibc 2.28+` → **installable**, proceed with `install-all.sh`
- `command not found`, or `uname` reports `Darwin`/`aarch64`/`arm64` → **not installable**, see the fallbacks below

## 4. When it will not install

| Your situation | Viable path |
|---|---|
| Only a phone, or a chat-only AI | Upload the PDF to a Linux machine (or an AI with a shell), then bring back only the `pdfa check` verdict for interpretation |
| Only macOS / Windows | `ubuntu:22.04` under Docker Desktop, mount the PDF directory, install inside the container |
| Only an ARM server | Move to x86_64, or accept qemu's performance and stability risk |
| You just want to know whether one PDF complies | The official veraPDF online validator, or Acrobat's Preflight |

---

See also: [README](../README.en.md) · [bundle manifest](../manifest.json)
