# curs · installer

> **Pasang, perbaiki, perbarui, dan copot `curs` — pemasang cursor Windows/Linux untuk Linux — dengan satu perintah.**

**Bahasa:** [Bahasa Indonesia](#bahasa-indonesia) · [English](#english)

---

## Bahasa Indonesia

Installer `curs` adalah skrip Bash mandiri di folder `installer/` (`installer/install.sh`). Ia mendeteksi distro, menanyakan komponen yang ingin dipasang, memverifikasi SHA-256 setiap artefak, dan tidak mengubah apa pun tanpa konfirmasi. Tidak ada telemetri. Aman dijalankan ulang: eksekusi berikutnya berarti **perbaiki / perbarui**.

### ✨ Fitur

- **Menu panah interaktif** (`read -rsn1` + urai escape) dengan **fallback prompt bernomor** saat stdin bukan TTY, serta **`--yes`** untuk mode non-interaktif.
- **Jalan lewat pipe maupun checkout git.** Saat dipipe (`curl ... | bash`), input dibaca dari `/dev/tty` sehingga menu tetap interaktif.
- **Deteksi distro** dari `/etc/os-release` (`ID`, `ID_LIKE`) untuk `pacman`, `dnf`, `xbps`, `emerge`, `apt`, dan `zypper`. **NixOS** hanya diberi petunjuk, tidak memasang paket sistem.
- **Multi-select komponen** (default: `curs` + `win2xcur`):
  - `curs` — zipapp TUI ke `~/.local/bin/curs` (opsional `/usr/local/bin` hanya bila diminta eksplisit, dengan sudo).
  - `win2xcur 0.2.1` — dipasang di venv privat `~/.local/share/curs/venv` (mengikuti `XDG_DATA_HOME`). Hash wheel diambil dari metadata PyPI resmi dan pemasangan memakai `--require-hashes`.
  - `ImageMagick` — paket sistem lewat package manager distro; perintah persisnya ditampilkan lebih dulu dan **butuh konfirmasi terpisah** sebelum `sudo` dijalankan.
- **Verifikasi integritas**: checksum `dist/curs` dicek terhadap `dist/curs.sha256`; wheel `win2xcur` dicek terhadap SHA-256 dari PyPI. Ketidakcocokan menghentikan pemasangan dan dicatat ke log error.
- **Bahasa Indonesia / English** — installer menanya bahasa lalu menyimpannya ke `~/.config/curs/config.json`; aplikasi `curs` langsung memakai bahasa yang sama. Bahasa bisa diganti kapan saja lewat config atau `CURS_LANG`.
- **Pemeriksaan `PATH`** — bila `~/.local/bin` belum ada di `PATH`, installer menampilkan petunjuk untuk bash/zsh, fish, dan sesi saat ini.
- **Uninstall aman** — membuang binary curs dan venv `win2xcur`; **menanyakan terpisah** (default **Tidak**) untuk state, log, dan tema cursor milik curs. Tema user tanpa penanda tidak pernah disentuh.
- **Log error** — kegagalan installer ditulis ke `~/Document/error/` dengan format yang sama seperti aplikasi (fallback ke `~/.cache/curs`), menyimpan 30 log terakhir.
- **Tanpa telemetri, tanpa root.** Installer menolak dijalankan sebagai root/sudo; ia memanggil sudo sendiri hanya setelah perintahnya ditampilkan dan disetujui.

### 📦 Prasyarat

- Linux dengan Bash dan `python3` **>= 3.10**.
- `curl` atau `wget` untuk mode unduh; `sha256sum` (atau `shasum`/Python) untuk verifikasi.
- Terminal interaktif untuk mode menu. Untuk mode non-interaktif gunakan `--yes`.
- `sudo`/`doas` hanya diperlukan bila Anda memilih **ImageMagick** atau memasang ke `/usr/local/bin`.

### 🚀 Instalasi cepat

Repo `alip-sigma/curs` **hanya berisi installer**. Build aplikasi (`dist/curs` + `dist/curs.sha256`) di-host terpisah di repo artefak **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)**. Installer memakai default `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main` (mengunduh `<CURS_APP_URL>/dist/curs` dan `<CURS_APP_URL>/dist/curs.sha256`):

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash
```

Bootstrap di akar repo (`install.sh`) menjalankan `installer/install.sh` dari checkout lokal; saat dipipe ia mengunduh `installer/install.sh` dari repo installer (`CURS_INSTALLER_URL`, default `https://raw.githubusercontent.com/alip-sigma/curs/main`). Anda juga bisa memanggil installer langsung:

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/installer/install.sh | bash
```

> Ingin hosting artefak lain? Timpa `CURS_APP_URL` setelah tanda `|`: `curl -fsSL .../install.sh | CURS_APP_URL="<URL_APP>" bash` (atau `export` lebih dulu). Build/app tidak pernah diunduh dari repo installer ini.

**Dari checkout git (memakai `dist/` lokal bila ada):**

```bash
git clone https://github.com/alip-sigma/curs.git curs && cd curs
bash installer/install.sh
```

Bila workspace pengembangan Anda juga memiliki `dist/curs` dan `dist/curs.sha256` di sebelah folder `installer/`, installer memakai artefak lokal itu (lebih cepat dan offline untuk komponen `curs`). Paksa unduh dari `CURS_APP_URL` dengan `CURS_FORCE_DOWNLOAD=1` (mis. `CURS_FORCE_DOWNLOAD=1 bash installer/install.sh`).

**Non-interaktif (default aman: `curs` + `win2xcur`, lokasi `~/.local/bin`, tanpa sudo):**

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash -s -- --yes
# atau dari checkout lokal:
bash installer/install.sh --yes --lang en
```

### 🧭 Panduan interaktif

Saat dijalankan di terminal, installer menampilkan menu panah. Tombol: **↑/↓** pindah, **Spasi** mencentang (multi-select), **Enter** lanjut, **q/Esc** batal. Tanpa TTY (atau dengan `CURS_FORCE_NUMBERED=1`), menu yang sama muncul sebagai prompt bernomor.

1. **Pilih bahasa** — Bahasa Indonesia atau English. Pilihan disimpan ke config aplikasi.
2. **Pilih tindakan** — *Pasang curs*, *Perbaiki / perbarui curs* (muncul bila curs sudah terpasang), *Copot curs (uninstall)*, atau *Keluar*.
3. **Pilih komponen** (multi-select):
   - `curs` — tercentang secara default.
   - `win2xcur 0.2.1` — tercentang secara default; dilewati bila versi yang sama sudah ada di venv.
   - `ImageMagick` — tidak tercentang; hanya menampilkan petunjuk di NixOS.
4. **Lokasi binary curs** — default `~/.local/bin/curs` (tanpa sudo). Opsi `/usr/local/bin/curs` hanya dipakai atas permintaan eksplisit dan meminta konfirmasi tambahan.
5. **Ringkasan & konfirmasi** — menampilkan bahasa, lokasi, komponen, perintah persis, lalu bertanya *Lanjutkan?* (default Ya; menjadi Tidak bila melibatkan sudo).
6. **Eksekusi** — menulis bahasa ke config, mengunduh/menyalin artefak, memverifikasi SHA-256, memasang komponen, lalu menampilkan ringkasan akhir dan petunjuk `PATH`.

`--lang id|en` melewati menu bahasa pertama dan tetap menyimpan pilihan ke config. `--yes` melewati semua menu dengan default aman. Pada `--yes`, ImageMagick tidak pernah dipasang (butuh sudo); jalankan interaktif atau pasang manual.

### 📋 Opsi CLI

| Opsi | Arti |
|---|---|
| `-y`, `--yes` | Non-interaktif: pasang `curs` + `win2xcur 0.2.1` ke `~/.local/bin` dengan default aman. Dengan `--uninstall`: copot binary + venv tanpa bertanya, state/log/tema dipertahankan. |
| `--lang id\|en` | Pilih bahasa antarmuka dan simpan ke `~/.config/curs/config.json`. |
| `--uninstall` | Langsung membuka alur uninstall (tetap ada konfirmasi kecuali dengan `--yes`). |
| `-h`, `--help` | Tampilkan bantuan. |
| `--version` | Tampilkan versi installer. |

### 🌍 Variabel lingkungan

| Variabel | Default | Fungsi |
|---|---|---|
| `CURS_APP_URL` | `https://raw.githubusercontent.com/alip-sigma/curs-build/main` | URL dasar yang menyediakan `dist/curs` dan `dist/curs.sha256` (boleh `file://...`). Build aplikasi di-host terpisah di repo `curs-build`. |
| `CURS_REPO_URL` | kosong | Alias lama untuk `CURS_APP_URL` (menimpa default bila diisi; tetap didukung agar skrip lama tidak rusak). |
| `CURS_INSTALLER_URL` | `https://raw.githubusercontent.com/alip-sigma/curs/main` | URL dasar repo installer; dipakai bootstrap `install.sh` saat dipipe untuk mengunduh `installer/install.sh`. |
| `CURS_LANG` | ikut config / `id` | Bahasa awal antarmuka installer/aplikasi bila config belum ada atau flag `--lang` tidak diberikan. |
| `CURS_FORCE_DOWNLOAD` | `0` | `1` = abaikan `dist/` lokal dan unduh paksa dari `CURS_APP_URL`. |
| `NO_COLOR` | kosong | Isi apa pun untuk mematikan warna ANSI. |

### ⚙️ Komponen & detail pemasangan

| Komponen | Lokasi | Catatan |
|---|---|---|
| `curs` | `~/.local/bin/curs` (atau `/usr/local/bin/curs` bila diminta) | Disalin dari `dist/curs` lokal atau diunduh dari `<CURS_APP_URL>/dist/curs`; SHA-256 selalu dicek terhadap `dist/curs.sha256`. Binary diverifikasi dengan `--version`. |
| `win2xcur 0.2.1` | `~/.local/share/curs/venv` (`$XDG_DATA_HOME/curs/venv`) | Metadata wheel diambil dari `https://pypi.org/pypi/win2xcur/0.2.1/json`; wheel diunduh, dicek SHA-256-nya, lalu dipasang di venv dengan `pip install --require-hashes --no-deps`. Dependensi `numpy` dan `Wand` dipasang terpisah hanya bila belum bisa diimpor. |
| `ImageMagick` | paket sistem | `pacman -S --needed imagemagick` · `dnf install -y ImageMagick` · `xbps-install -Sy ImageMagick` · `emerge --noreplace media-gfx/imagemagick` · `apt-get install -y imagemagick libmagickwand-dev python3-venv` · `zypper --non-interactive install ImageMagick`. Perintah persis dengan `sudo` ditampilkan dan dikonfirmasi terpisah. Di Debian/Ubuntu ikut dipasang `python3-venv` dan `libmagickwand-dev`. |

**NixOS:** installer mendeteksi NixOS dan hanya mencetak petunjuk, misalnya menambahkan `pkgs.imagemagick` dan `python3` ke `environment.systemPackages` di `configuration.nix`, atau `nix profile install nixpkgs#imagemagick nixpkgs#python3`. Tidak ada paket sistem yang dipasang otomatis.

**Re-run = repair/update:** menjalankan installer lagi saat `curs` sudah ada akan memasang ulang binary terbaru (diverifikasi checksum), mempertahankan config, dan melewati `win2xcur` yang versinya sudah 0.2.1. Binary yang hilang dipulihkan.

### 🗑️ Uninstall

Pilih **Copot curs (uninstall)** dari menu atau jalankan:

```bash
bash installer/install.sh --uninstall
bash installer/install.sh --uninstall --yes   # non-interaktif, aman
```

Yang dilakukan:

1. Menampilkan rencana: binary curs user/sistem dan venv `win2xcur`.
2. Meminta konfirmasi *Copot sekarang?* (default **Tidak**).
3. Menghapus `~/.local/bin/curs` dan venv `~/.local/share/curs/venv`. Binary di `/usr/local/bin/curs` hanya dihapus bila Anda menyetujui perintah `sudo rm -f -- /usr/local/bin/curs` yang ditampilkan (mode `--yes` tidak menghapusnya). File di `~/.local/bin/curs` yang bukan binary curs tidak disentuh.
4. **Menanyakan terpisah, semuanya default Tidak:**
   - state `~/.local/state/curs`,
   - log error `~/Document/error/curs-*.log` (dan fallback `~/.cache/curs`),
   - tema cursor **milik curs** (folder dengan penanda `.curs.json`, `.convert-cursor`, atau `.jane-installer`) di `$XDG_DATA_HOME/icons` dan `~/.icons`. Tema tanpa penanda tidak pernah dihapus.
5. Mempertahankan `~/.config/curs/config.json`.

### 🛡️ Keamanan, privasi, dan log error

- **Tanpa telemetri.** Installer hanya mengunduh artefak yang Anda pilih: `dist/curs`, `dist/curs.sha256`, metadata PyPI `win2xcur`, dan wheel `win2xcur` (dependensi `numpy`/`Wand` bila diperlukan).
- **Integritas artefak.** `dist/curs` diverifikasi terhadap `dist/curs.sha256`; wheel `win2xcur` terhadap SHA-256 dari metadata PyPI. Ketidakcocokan = gagal, tidak dipasang.
- **Sudo minimal dan transparan.** Perintah persis ditampilkan sebelum konfirmasi; tidak ada `sudo` di mode `--yes` (ImageMagick dilewati, binary sistem tidak dihapus).
- **Root ditolak.** Menjalankan installer sebagai root/sudo keluar dengan kode 2.
- **Log error** ditulis ke `~/Document/error/curs-<YYYYMMDD-HHMMSS>.log` (fallback `~/.cache/curs`) dengan format yang sama seperti aplikasi: `curs versi:`, `waktu:`, `argv:`, `python:`, `distro:`, `sesi:`, `rice:`, `win2xcur:`, `langkah gagal:`, `traceback:`, `50 peristiwa terakhir:`. Log lama dipangkas, menyisakan 30 file terbaru.
- **Kode keluar:** `0` sukses/batal, `1` error (log ditulis), `2` salah pemakaian/root/bukan terminal, `130` Ctrl+C. Direktori kerja sementara selalu dibersihkan.

### 🩺 Pemecahan masalah

| Gejala | Solusi |
|---|---|
| `curs: ... belum ada di PATH` | Jalankan `export PATH="$HOME/.local/bin:$PATH"` atau tambahkan ke `~/.bashrc`/`~/.zshrc` (petunjuk fish juga ditampilkan). |
| Checksum tidak cocok / `dist/curs.sha256` hilang | Untuk artefak lokal, bangun ulang `dist/curs` + `dist/curs.sha256` di workspace app lalu ulangi. Untuk mode unduh, pastikan `CURS_APP_URL` benar (default repo `alip-sigma/curs-build`) dan URL tersebut memuat `dist/curs` + `dist/curs.sha256`. |
| Unduhan `dist/curs` gagal | Cek koneksi dan apakah `https://raw.githubusercontent.com/alip-sigma/curs-build/main/dist/curs` (atau `CURS_APP_URL` Anda) bisa diakses lewat `curl -fsSL`. |
| `win2xcur` gagal dipasang | Pada Debian/Ubuntu pastikan `python3-venv` terpasang. Aplikasi tetap berjalan memakai konverter bawaan bila `win2xcur` gagal saat runtime. Untuk konversi via `win2xcur`, pastikan ImageMagick/`libmagickwand-dev` terpasang. |
| `Butuh terminal interaktif` | Jalankan dari terminal, atau pakai `--yes` untuk mode non-interaktif. |
| Ingin tanpa menu | `bash installer/install.sh --yes` (default aman). |
| `Python 3.10 atau lebih baru` | Pasang `python3` dari package manager distro, lalu jalankan ulang installer. |
| Config bahasa rusak | Installer mencadangkan file lama ke `config.json.bak-<waktu>` lalu menulis config JSON valid. Aplikasi mengabaikan nilai tak dikenal dan kembali ke `id`. |
| Gagal di tengah jalan | Buka log terbaru di `~/Document/error/` (atau `~/.cache/curs/`), lalu jalankan ulang installer — aman diulang. |

### 🧩 Konfigurasi & bahasa

Config aplikasi dan installer: `~/.config/curs/config.json` (menghormati `XDG_CONFIG_HOME`).

```json
{
  "language": "id",
  "default_size": 32,
  "scan_path": "~/Downloads"
}
```

| Kunci | Nilai | Default | Catatan |
|---|---|---|---|
| `language` | `"id"` atau `"en"` | `"id"` | Dibaca aplikasi dan installer. `CURS_LANG` menimpa nilai ini. |
| `default_size` | bilangan bulat 16–128 | `32` | Ukuran cursor awal yang disarankan di alur ukuran. Nilai tidak valid diabaikan. |
| `scan_path` | path folder/`.zip` | `$HOME` | Dipakai sebagai akar pindai bila `-p` tidak diberikan dan path masih valid; jika tidak valid kembali ke `$HOME`. |

- **Urutan prioritas bahasa aplikasi:** `CURS_LANG` → `config.json` → `id`.
- Installer menggabungkan pilihan bahasa ke config tanpa menghapus kunci lain. Bila JSON rusak, file lama dicadangkan sebelum ditulis ulang.
- Ganti bahasa manual: sunting `language` di config atau jalankan installer lagi lalu pilih bahasa lain. Contoh: `CURS_LANG=en curs --help`.

### 🗂️ Struktur repo installer & pengembangan

Repo ini sengaja **hanya memuat installer**:

```text
.
├── install.sh                 # bootstrap satu baris (memanggil installer/ atau mengunduh saat dipipe)
├── installer/
│   ├── install.sh             # installer Bash mandiri (ID/EN)
│   └── README.md              # dokumen ini
└── README.md                  # halaman depan repo installer
```

Source dan build aplikasi (`src/curs/`, `tests/`, `build.py`, `dist/curs`) dikelola **terpisah** di workspace pengembangan lokal dan tidak di-upload ke repo ini. Artefak `dist/curs` + `dist/curs.sha256` di-host di repo publik terpisah **`alip-sigma/curs-build`**; `CURS_APP_URL` default mengarah ke sana. Setelah membangun ulang app, unggah ulang kedua artefak itu ke `curs-build` agar versi yang diunduh installer terbaru.

- Di workspace pengembangan lokal (berisi app + tests): bangun ulang artefak dengan `python3 build.py` (menulis `dist/curs` dan `dist/curs.sha256`), lalu jalankan seluruh tes dengan `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=src python3 -m unittest discover -s tests`.
- Tes installer memakai `HOME` palsu, `CURS_OS_RELEASE` palsu, stub `sudo`/package manager, dan wheel `win2xcur` palsu lewat `CURS_WIN2XCUR_JSON_URL` — **tidak pernah menjalankan sudo sungguhan atau menyentuh `~` asli**.
- Hook pengujian lanjutan (bukan untuk penggunaan normal): `CURS_PYTHON`, `CURS_OS_RELEASE`, `CURS_WIN2XCUR_JSON_URL`, `CURS_SUDO`, `CURS_SYSTEM_BIN_DIR`, `CURS_FORCE_NUMBERED`.

---

## English

`curs` installer is a self-contained Bash script in `installer/` (`installer/install.sh`). It detects your distro, asks which components you want, verifies SHA-256 for every artifact, and never changes anything without confirmation. No telemetry. Safe to re-run: every subsequent run means **repair / update**.

### ✨ Features

- **Interactive arrow menu** (`read -rsn1` + escape-sequence parsing) with a **numbered-prompt fallback** when stdin is not a TTY, plus **`--yes`** for non-interactive use.
- **Works through a pipe and from a git checkout.** When piped (`curl ... | bash`), prompts read from `/dev/tty` so the menus stay interactive.
- **Distro detection** from `/etc/os-release` (`ID`, `ID_LIKE`) for `pacman`, `dnf`, `xbps`, `emerge`, `apt`, and `zypper`. **NixOS** only prints instructions; it never installs system packages.
- **Multi-select components** (default: `curs` + `win2xcur`):
  - `curs` — TUI zipapp installed to `~/.local/bin/curs` (optional `/usr/local/bin` only on explicit request, with sudo).
  - `win2xcur 0.2.1` — installed in a private venv at `~/.local/share/curs/venv` (respects `XDG_DATA_HOME`). The wheel hash is fetched from official PyPI metadata and installation uses `--require-hashes`.
  - `ImageMagick` — system package via the distro package manager; the exact command is shown first and a **separate confirmation** is required before `sudo` runs.
- **Integrity verification**: `dist/curs` is checked against `dist/curs.sha256`; the `win2xcur` wheel is checked against the SHA-256 from PyPI. A mismatch aborts and is written to the error log.
- **Indonesian / English** — the installer asks for a language and saves it to `~/.config/curs/config.json`; the `curs` app uses the same language. You can change it later in the config or via `CURS_LANG`.
- **`PATH` check** — if `~/.local/bin` is not on `PATH`, the installer prints hints for bash/zsh, fish, and the current session.
- **Safe uninstall** — removes the curs binary and the `win2xcur` venv; **separately asks** (default **No**) about state, logs, and curs-owned cursor themes. User themes without ownership markers are never touched.
- **Error log** — installer failures are written to `~/Document/error/` in the same format as the app (with a `~/.cache/curs` fallback), keeping the latest 30 logs.
- **No telemetry, no root.** The installer refuses to run as root/sudo; it invokes sudo itself only after showing the exact command and getting your consent.

### 📦 Requirements

- Linux with Bash and `python3` **>= 3.10**.
- `curl` or `wget` for download mode; `sha256sum` (or `shasum`/Python) for verification.
- An interactive terminal for menu mode. Use `--yes` for non-interactive mode.
- `sudo`/`doas` is only needed if you select **ImageMagick** or install to `/usr/local/bin`.

### 🚀 Quick install

The `alip-sigma/curs` repository **only contains the installer**. The app build (`dist/curs` + `dist/curs.sha256`) is hosted separately in the **[alip-sigma/curs-build](https://github.com/alip-sigma/curs-build)** artifact repository. The installer defaults to `CURS_APP_URL=https://raw.githubusercontent.com/alip-sigma/curs-build/main` (it downloads `<CURS_APP_URL>/dist/curs` and `<CURS_APP_URL>/dist/curs.sha256`):

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash
```

The repository-root bootstrap (`install.sh`) runs `installer/install.sh` inside a local checkout; when piped it downloads `installer/install.sh` from the installer repository (`CURS_INSTALLER_URL`, default `https://raw.githubusercontent.com/alip-sigma/curs/main`). You can also invoke the installer directly:

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/installer/install.sh | bash
```

> Want a different artifact host? Override `CURS_APP_URL` after the pipe: `curl -fsSL .../install.sh | CURS_APP_URL="<URL_APP>" bash` (or `export` it first). The app build is never downloaded from this installer repository.

**From a git checkout (uses local `dist/` when present):**

```bash
git clone https://github.com/alip-sigma/curs.git curs && cd curs
bash installer/install.sh
```

If your development workspace also has `dist/curs` and `dist/curs.sha256` next to the `installer/` folder, the installer uses those local artifacts (faster and offline for the `curs` component). Force downloading from `CURS_APP_URL` with `CURS_FORCE_DOWNLOAD=1` (e.g. `CURS_FORCE_DOWNLOAD=1 bash installer/install.sh`).

**Non-interactive (safe defaults: `curs` + `win2xcur`, `~/.local/bin`, no sudo):**

```bash
curl -fsSL https://raw.githubusercontent.com/alip-sigma/curs/main/install.sh | bash -s -- --yes
# or from a local checkout:
bash installer/install.sh --yes --lang en
```

### 🧭 Interactive guide

In a terminal, the installer shows arrow menus. Keys: **↑/↓** move, **Space** toggle (multi-select), **Enter** continue, **q/Esc** cancel. Without a TTY (or with `CURS_FORCE_NUMBERED=1`), the same menus appear as numbered prompts.

1. **Choose language** — Bahasa Indonesia or English. Saved to the app config.
2. **Choose action** — *Install curs*, *Repair / update curs* (shown when curs is already installed), *Uninstall curs*, or *Quit*.
3. **Choose components** (multi-select):
   - `curs` — checked by default.
   - `win2xcur 0.2.1` — checked by default; skipped when the same version already exists in the venv.
   - `ImageMagick` — unchecked; on NixOS only prints instructions.
4. **curs binary location** — default `~/.local/bin/curs` (no sudo). `/usr/local/bin/curs` is only used on explicit request and requires extra confirmation.
5. **Summary & confirmation** — shows language, location, components, and exact command, then asks *Continue?* (default Yes; becomes No when sudo is involved).
6. **Execute** — writes the language config, downloads/copies artifacts, verifies SHA-256, installs components, then prints the final summary and `PATH` hint.

`--lang id|en` skips the first language menu and still saves the choice to config. `--yes` skips all menus using safe defaults. In `--yes` mode, ImageMagick is never installed (it needs sudo); run interactively or install it manually.

### 📋 CLI options

| Option | Meaning |
|---|---|
| `-y`, `--yes` | Non-interactive: install `curs` + `win2xcur 0.2.1` to `~/.local/bin` with safe defaults. With `--uninstall`: remove binary + venv without prompts, keep state/logs/themes. |
| `--lang id\|en` | Choose interface language and save it to `~/.config/curs/config.json`. |
| `--uninstall` | Open the uninstall flow directly (still confirmed unless `--yes`). |
| `-h`, `--help` | Show help. |
| `--version` | Show installer version. |

### 🌍 Environment variables

| Variable | Default | Purpose |
|---|---|---|
| `CURS_APP_URL` | `https://raw.githubusercontent.com/alip-sigma/curs-build/main` | Base URL hosting `dist/curs` and `dist/curs.sha256` (`file://...` is allowed). The app build is hosted separately in the `curs-build` repo. |
| `CURS_REPO_URL` | empty | Legacy alias for `CURS_APP_URL` (overrides the default when set; still supported for old scripts). |
| `CURS_INSTALLER_URL` | `https://raw.githubusercontent.com/alip-sigma/curs/main` | Base URL of the installer repository; used by the `install.sh` bootstrap when piped to download `installer/install.sh`. |
| `CURS_LANG` | config / `id` | Initial installer/app language when no config exists or `--lang` is not given. |
| `CURS_FORCE_DOWNLOAD` | `0` | `1` = ignore local `dist/` and force downloading from `CURS_APP_URL`. |
| `NO_COLOR` | empty | Set to anything to disable ANSI colors. |

### ⚙️ Components & installation details

| Component | Location | Notes |
|---|---|---|
| `curs` | `~/.local/bin/curs` (or `/usr/local/bin/curs` on request) | Copied from local `dist/curs` or downloaded from `<CURS_APP_URL>/dist/curs`; SHA-256 is always checked against `dist/curs.sha256`. The binary is verified with `--version`. |
| `win2xcur 0.2.1` | `~/.local/share/curs/venv` (`$XDG_DATA_HOME/curs/venv`) | Wheel metadata is fetched from `https://pypi.org/pypi/win2xcur/0.2.1/json`; the wheel is downloaded, SHA-256 verified, then installed into the venv with `pip install --require-hashes --no-deps`. Dependencies `numpy` and `Wand` are installed separately only if they cannot be imported. |
| `ImageMagick` | system package | `pacman -S --needed imagemagick` · `dnf install -y ImageMagick` · `xbps-install -Sy ImageMagick` · `emerge --noreplace media-gfx/imagemagick` · `apt-get install -y imagemagick libmagickwand-dev python3-venv` · `zypper --non-interactive install ImageMagick`. The exact command with `sudo` is shown and confirmed separately. On Debian/Ubuntu, `python3-venv` and `libmagickwand-dev` are included. |

**NixOS:** the installer detects NixOS and only prints instructions, e.g. adding `pkgs.imagemagick` and `python3` to `environment.systemPackages` in `configuration.nix`, or `nix profile install nixpkgs#imagemagick nixpkgs#python3`. No system packages are installed automatically.

**Re-run = repair/update:** running the installer again when `curs` is present reinstalls the latest checksum-verified binary, keeps your config, and skips `win2xcur` if version 0.2.1 is already present. A missing binary is restored.

### 🗑️ Uninstall

Choose **Uninstall curs** from the menu or run:

```bash
bash installer/install.sh --uninstall
bash installer/install.sh --uninstall --yes   # non-interactive, safe
```

What happens:

1. Shows the plan: user/system curs binary and the `win2xcur` venv.
2. Asks *Uninstall now?* (default **No**).
3. Removes `~/.local/bin/curs` and `~/.local/share/curs/venv`. A binary at `/usr/local/bin/curs` is removed only if you approve the displayed `sudo rm -f -- /usr/local/bin/curs` command (`--yes` mode leaves it alone). A non-curs file at `~/.local/bin/curs` is never touched.
4. **Asks separately, all default No:**
   - state `~/.local/state/curs`,
   - error logs `~/Document/error/curs-*.log` (and `~/.cache/curs` fallback),
   - **curs-owned** cursor themes (folders with `.curs.json`, `.convert-cursor`, or `.jane-installer` markers) in `$XDG_DATA_HOME/icons` and `~/.icons`. Themes without markers are never deleted.
5. Keeps `~/.config/curs/config.json`.

### 🛡️ Security, privacy, and error logs

- **No telemetry.** The installer only downloads the artifacts you selected: `dist/curs`, `dist/curs.sha256`, PyPI `win2xcur` metadata, and the `win2xcur` wheel (`numpy`/`Wand` dependencies when needed).
- **Artifact integrity.** `dist/curs` is verified against `dist/curs.sha256`; the `win2xcur` wheel against the SHA-256 from PyPI metadata. A mismatch aborts without installing.
- **Minimal, transparent sudo.** The exact command is shown before confirmation; no `sudo` is used in `--yes` mode (ImageMagick is skipped, system binary is kept).
- **Root refused.** Running the installer as root/sudo exits with code 2.
- **Error log** is written to `~/Document/error/curs-<YYYYMMDD-HHMMSS>.log` (fallback `~/.cache/curs`) in the same format as the app: `curs versi:`, `waktu:`, `argv:`, `python:`, `distro:`, `sesi:`, `rice:`, `win2xcur:`, `langkah gagal:`, `traceback:`, `50 peristiwa terakhir:`. Old logs are pruned to keep the latest 30 files.
- **Exit codes:** `0` success/cancelled, `1` error (log written), `2` usage error/root/non-TTY, `130` Ctrl+C. Temporary work directories are always cleaned up.

### 🩺 Troubleshooting

| Symptom | Fix |
|---|---|
| `curs: ... not in PATH yet` | Run `export PATH="$HOME/.local/bin:$PATH"` or add it to `~/.bashrc`/`~/.zshrc` (fish hint is printed too). |
| Checksum mismatch / `dist/curs.sha256` missing | For local artifacts, rebuild `dist/curs` + `dist/curs.sha256` in the app workspace and retry. For download mode, ensure `CURS_APP_URL` is correct (default: `alip-sigma/curs-build`) and that URL hosts `dist/curs` + `dist/curs.sha256`. |
| Downloading `dist/curs` fails | Check your connection and whether `https://raw.githubusercontent.com/alip-sigma/curs-build/main/dist/curs` (or your `CURS_APP_URL`) is reachable with `curl -fsSL`. |
| `win2xcur` fails to install | On Debian/Ubuntu make sure `python3-venv` is installed. The app still works with its built-in converter when `win2xcur` fails at runtime. For `win2xcur` conversion, make sure ImageMagick/`libmagickwand-dev` is installed. |
| `An interactive terminal is required` | Run from a terminal, or use `--yes` for non-interactive mode. |
| Want no menus | `bash installer/install.sh --yes` (safe defaults). |
| `Python 3.10 or newer` | Install `python3` from your distro package manager and re-run the installer. |
| Broken language config | The installer backs up the old file to `config.json.bak-<time>` then writes valid JSON. The app ignores unknown values and falls back to `id`. |
| Failed halfway | Open the latest log in `~/Document/error/` (or `~/.cache/curs/`), then re-run the installer — it is safe to repeat. |

### 🧩 Configuration & language

App/installer config: `~/.config/curs/config.json` (respects `XDG_CONFIG_HOME`).

```json
{
  "language": "id",
  "default_size": 32,
  "scan_path": "~/Downloads"
}
```

| Key | Values | Default | Notes |
|---|---|---|---|
| `language` | `"id"` or `"en"` | `"id"` | Read by the app and installer. `CURS_LANG` overrides this value. |
| `default_size` | integer 16–128 | `32` | Default cursor size suggested by the size flow. Invalid values are ignored. |
| `scan_path` | folder/`.zip` path | `$HOME` | Used as scan root when `-p` is not given and the path is still valid; falls back to `$HOME` otherwise. |

- **App language priority:** `CURS_LANG` → `config.json` → `id`.
- The installer merges the selected language into config without discarding other keys. If the JSON is invalid, the old file is backed up before rewriting.
- Change language manually: edit `language` in config or re-run the installer and pick another language. Example: `CURS_LANG=en curs --help`.

### 🗂️ Installer repository structure & development

This repository deliberately **contains only the installer**:

```text
.
├── install.sh                 # one-line bootstrap (calls installer/ or downloads when piped)
├── installer/
│   ├── install.sh             # self-contained Bash installer (ID/EN)
│   └── README.md              # this document
└── README.md                  # installer repository landing page
```

The app source and build (`src/curs/`, `tests/`, `build.py`, `dist/curs`) are maintained **separately** in the local development workspace and are not uploaded to this repository. The `dist/curs` + `dist/curs.sha256` artifacts are hosted in the separate public **`alip-sigma/curs-build`** repository; the default `CURS_APP_URL` points there. After rebuilding the app, upload both artifacts to `curs-build` so the installer downloads the latest build.

- In the local development workspace (which holds the app + tests): rebuild artifacts with `python3 build.py` (writes `dist/curs` and `dist/curs.sha256`), then run the whole test suite with `PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=src python3 -m unittest discover -s tests`.
- Installer tests use fake `HOME`, fake `CURS_OS_RELEASE`, stub `sudo`/package managers, and a fake `win2xcur` wheel via `CURS_WIN2XCUR_JSON_URL` — they **never run real sudo or touch the real `~`**.
- Advanced test hooks (not for normal use): `CURS_PYTHON`, `CURS_OS_RELEASE`, `CURS_WIN2XCUR_JSON_URL`, `CURS_SUDO`, `CURS_SYSTEM_BIN_DIR`, `CURS_FORCE_NUMBERED`.
