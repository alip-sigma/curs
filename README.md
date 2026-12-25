# curs · installer

> **Pasang, perbaiki, perbarui, dan copot `curs` — pemasang cursor Windows/Linux untuk Linux — dengan satu perintah.**
>
> **Install, repair, update, and uninstall `curs` — a Windows/Linux cursor installer for Linux — with one command.**

**Bahasa:** [Bahasa Indonesia](#bahasa-indonesia) · [English](#english) · [Dokumentasi installer lengkap](installer/README.md)

> **Catatan repo:** Repositori ini **hanya berisi installer** (`install.sh`, `installer/install.sh`, dan dokumentasinya). Source aplikasi dikelola terpisah dan tidak di-upload ke sini; artefak build (`dist/curs` + `dist/curs.sha256`) di-host di repo terpisah **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)**. Installer memakai default `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main`.
>
> **Repo note:** This repository **only contains the installer** (`install.sh`, `installer/install.sh`, and its docs). The app source is maintained separately and is not uploaded here; the build artifacts (`dist/curs` + `dist/curs.sha256`) are hosted in the separate **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)** repository. The installer defaults to `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main`.

---

## Bahasa Indonesia

Installer `curs` adalah skrip Bash mandiri dengan antarmuka **Bahasa Indonesia / English**. Ia mendeteksi distro, menampilkan menu panah, memverifikasi SHA-256 setiap artefak, dan tidak mengubah apa pun tanpa konfirmasi. Tidak ada telemetri. Aman dijalankan ulang: eksekusi berikutnya berarti **perbaiki / perbarui**.

### ✨ Fitur

- **Menu panah interaktif** (`read -rsn1` + urai escape), fallback prompt bernomor tanpa TTY, dan `--yes` untuk mode non-interaktif.
- **Jalan lewat pipe maupun checkout git.** Saat dipipe, input dibaca dari `/dev/tty` agar menu tetap interaktif.
- **Deteksi distro** dari `/etc/os-release` (`ID`, `ID_LIKE`): `pacman`, `dnf`, `xbps`, `emerge`, `apt`, `zypper`. **NixOS** hanya diberi petunjuk, tidak memasang paket sistem.
- **Multi-select komponen** (default `curs` + `win2xcur`):
  - `curs` — zipapp TUI ke `~/.local/bin/curs` (opsional `/usr/local/bin` hanya bila diminta eksplisit, dengan sudo).
  - `win2xcur 0.2.1` — venv privat `~/.local/share/curs/venv`; hash wheel diambil dari metadata PyPI dan dipasang dengan `--require-hashes`.
  - `ImageMagick` — paket sistem lewat package manager distro; perintah persis ditampilkan dan butuh konfirmasi terpisah sebelum `sudo`. Di Debian/Ubuntu termasuk `python3-venv` + `libmagickwand-dev`.
- **Verifikasi integritas** — `dist/curs` dicek terhadap `dist/curs.sha256`; wheel `win2xcur` dicek terhadap SHA-256 dari PyPI.
- **Bahasa ID/EN** — pilihan installer disimpan ke `~/.config/curs/config.json` (dan dipakai aplikasi); bisa diganti lewat config atau `CURS_LANG`.
- **Cek `PATH`** — memberi petunjuk bash/zsh, fish, dan sesi saat ini bila `~/.local/bin` belum ada di `PATH`.
- **Uninstall aman** — membuang binary + venv; menanyakan terpisah (default **Tidak**) untuk state, log, dan tema cursor milik curs. Tema user tanpa penanda tidak pernah disentuh.
- **Log error** — kegagalan ditulis ke `~/Document/error/` dengan format yang sama seperti aplikasi (fallback `~/.cache/curs`), menyimpan 30 log terakhir.
- **Tanpa telemetri, tanpa root.** Installer menolak dijalankan sebagai root/sudo dan hanya memanggil sudo setelah perintah persis ditampilkan serta disetujui.

### 🚀 Instalasi

Build aplikasi di-host terpisah di repo artefak **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)** (hanya berisi `dist/curs` + `dist/curs.sha256`). Installer sudah memakai default `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main`, jadi cukup satu perintah:

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash
```

**Non-interaktif:**

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash -s -- --yes
```

**Dari checkout git:**

```bash
git clone https://github.com/alip-sigma/curs.git curs && cd curs
bash installer/install.sh
```

> Untuk memakai hosting artefak lain, timpa `CURS_APP_URL` (letakkan **setelah** tanda `|`, mis. `curl -fsSL ... | CURS_APP_URL="<URL_APP>" bash`, atau `export` lebih dulu). Jika workspace lokal memiliki `dist/curs` + `dist/curs.sha256` di sebelah folder `installer/`, installer memakai artefak lokal itu; paksa unduh dengan `CURS_FORCE_DOWNLOAD=1`.

### 🧭 Opsi & lingkungan

| Opsi | Arti |
|---|---|
| `-y`, `--yes` | Non-interaktif dengan default aman (`curs` + `win2xcur`, `~/.local/bin`, tanpa sudo). Dengan `--uninstall`: copot binary + venv, pertahankan state/log/tema. |
| `--lang id\|en` | Pilih bahasa antarmuka dan simpan ke config. |
| `--uninstall` | Buka alur uninstall (tetap ada konfirmasi kecuali `--yes`). |
| `-h`, `--help` | Bantuan. |
| `--version` | Versi installer. |

| Variabel | Default | Fungsi |
|---|---|---|
| `CURS_APP_URL` | `https://raw.githubusercontent.com/alip-sigma/curs-build/main` | URL dasar hosting `dist/curs` + `dist/curs.sha256`. |
| `CURS_REPO_URL` | kosong | Alias lama untuk `CURS_APP_URL` (menimpa default bila diisi). |
| `CURS_INSTALLER_URL` | `https://raw.githubusercontent.com/alip-sigma/curs/main` | URL dasar repo installer ini (dipakai bootstrap untuk mengunduh `installer/install.sh`). |
| `CURS_LANG` | ikut config / `id` | Bahasa awal bila config belum ada. |
| `CURS_FORCE_DOWNLOAD` | `0` | `1` = abaikan `dist/` lokal dan unduh dari `CURS_APP_URL`. |
| `NO_COLOR` | kosong | Isi apa pun untuk mematikan warna ANSI. |

**Re-run = repair/update:** menjalankan ulang memasang binary terbaru (terverifikasi checksum), mempertahankan config, dan melewati `win2xcur` yang sudah versi 0.2.1.

**Uninstall:**

```bash
bash installer/install.sh --uninstall
bash installer/install.sh --uninstall --yes   # non-interaktif, aman
```

### 📁 Struktur repo & dokumen lengkap

```text
.
├── install.sh          # bootstrap satu baris (memanggil installer/ atau mengunduh saat dipipe)
├── installer/
│   ├── install.sh      # installer Bash mandiri (ID/EN)
│   └── README.md       # dokumentasi lengkap (ID/EN)
└── README.md
```

Detail komponen, perintah package manager, uninstall, log error, keamanan, troubleshooting, dan konfigurasi ada di **[installer/README.md](installer/README.md)**.

---

## English

The `curs` installer is a self-contained Bash script with a **Bahasa Indonesia / English** interface. It detects your distro, shows arrow menus, verifies SHA-256 for every artifact, and never changes anything without confirmation. No telemetry. Safe to re-run: every subsequent run means **repair / update**.

### ✨ Features

- **Interactive arrow menu** (`read -rsn1` + escape parsing), numbered-prompt fallback without a TTY, and `--yes` for non-interactive use.
- **Works through a pipe and from a git checkout.** When piped, prompts read from `/dev/tty` so menus stay interactive.
- **Distro detection** from `/etc/os-release` (`ID`, `ID_LIKE`): `pacman`, `dnf`, `xbps`, `emerge`, `apt`, `zypper`. **NixOS** only prints instructions; it never installs system packages.
- **Multi-select components** (default `curs` + `win2xcur`):
  - `curs` — TUI zipapp to `~/.local/bin/curs` (optional `/usr/local/bin` only on explicit request, with sudo).
  - `win2xcur 0.2.1` — private venv at `~/.local/share/curs/venv`; the wheel hash is fetched from PyPI metadata and installed with `--require-hashes`.
  - `ImageMagick` — system package via the distro package manager; the exact command is shown and a separate confirmation is required before `sudo`. On Debian/Ubuntu this includes `python3-venv` + `libmagickwand-dev`.
- **Integrity verification** — `dist/curs` is checked against `dist/curs.sha256`; the `win2xcur` wheel against the SHA-256 from PyPI.
- **ID/EN language** — the installer stores your choice in `~/.config/curs/config.json` (also used by the app); change it later via config or `CURS_LANG`.
- **`PATH` check** — prints hints for bash/zsh, fish, and the current session when `~/.local/bin` is not on `PATH`.
- **Safe uninstall** — removes the binary + venv; separately asks (default **No**) about state, logs, and curs-owned cursor themes. User themes without ownership markers are never touched.
- **Error log** — failures are written to `~/Document/error/` in the same format as the app (fallback `~/.cache/curs`), keeping the latest 30 logs.
- **No telemetry, no root.** The installer refuses to run as root/sudo and only invokes sudo after the exact command is shown and approved.

### 🚀 Installation

The app build is hosted separately in the **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)** artifact repository (only `dist/curs` + `dist/curs.sha256`). The installer already defaults to `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main`, so one command is enough:

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash
```

**Non-interactive:**

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash -s -- --yes
```

**From a git checkout:**

```bash
git clone https://github.com/alip-sigma/curs.git curs && cd curs
bash installer/install.sh
```

> To use a different artifact host, override `CURS_APP_URL` (put it **after** the `|`, e.g. `curl -fsSL ... | CURS_APP_URL="<URL_APP>" bash`, or `export` it first). If your local workspace has `dist/curs` + `dist/curs.sha256` next to the `installer/` folder, the installer uses those local artifacts; force download with `CURS_FORCE_DOWNLOAD=1`.

### 🧭 Options & environment

| Option | Meaning |
|---|---|
| `-y`, `--yes` | Non-interactive safe defaults (`curs` + `win2xcur`, `~/.local/bin`, no sudo). With `--uninstall`: remove binary + venv, keep state/logs/themes. |
| `--lang id\|en` | Choose interface language and save it to config. |
| `--uninstall` | Open the uninstall flow (still confirmed unless `--yes`). |
| `-h`, `--help` | Show help. |
| `--version` | Show installer version. |

| Variable | Default | Purpose |
|---|---|---|
| `CURS_APP_URL` | `https://raw.githubusercontent.com/alip-sigma/curs-build/main` | Base URL hosting `dist/curs` + `dist/curs.sha256`. |
| `CURS_REPO_URL` | empty | Legacy alias for `CURS_APP_URL` (overrides the default when set). |
| `CURS_INSTALLER_URL` | `https://raw.githubusercontent.com/alip-sigma/curs/main` | Base URL of this installer repository (used by the bootstrap to download `installer/install.sh`). |
| `CURS_LANG` | config / `id` | Initial language when no config exists. |
| `CURS_FORCE_DOWNLOAD` | `0` | `1` = ignore local `dist/` and download from `CURS_APP_URL`. |
| `NO_COLOR` | empty | Set to anything to disable ANSI colors. |

**Re-run = repair/update:** re-running installs the latest checksum-verified binary, keeps your config, and skips `win2xcur` if version 0.2.1 is already present.

**Uninstall:**

```bash
bash installer/install.sh --uninstall
bash installer/install.sh --uninstall --yes   # non-interactive, safe
```

### 📁 Repository layout & full docs

```text
.
├── install.sh          # one-line bootstrap (calls installer/ or downloads when piped)
├── installer/
│   ├── install.sh      # self-contained Bash installer (ID/EN)
│   └── README.md       # full documentation (ID/EN)
└── README.md
```

Component details, package manager commands, uninstall, error logs, security, troubleshooting, and configuration are in **[installer/README.md](installer/README.md)**.
