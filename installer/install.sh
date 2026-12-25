#!/usr/bin/env bash
# curs installer — pasang / perbaiki / copot curs (Windows/Linux cursor installer).
#
# Jalan lewat:  curl -fsSL <URL_INSTALLER>/install.sh | CURS_APP_URL=<URL_APP> bash
#               bash installer/install.sh
# Saat dipipe, input interaktif dibaca dari /dev/tty (fd 3) supaya fd 0 tetap
# dipakai bash untuk membaca skrip. Tanpa TTY memakai prompt bernomor, dan
# --yes menjalankan mode non-interaktif dengan default yang aman.
#
# Tidak ada telemetri. Installer hanya mengunduh berkas yang diminta (dist/curs
# + checksum dari CURS_APP_URL, metadata + wheel win2xcur dari PyPI) dan hanya
# memakai sudo setelah menampilkan perintah persisnya lalu Anda menyetujuinya.

set -Eeuo pipefail

APP_NAME="curs"
APP_VERSION="0.1.0"
INSTALLER_LABEL="installer"
WIN2XCUR_VERSION="0.2.1"
DEFAULT_INSTALLER_URL="https://raw.githubusercontent.com/alip-sigma/curs/main"
DEFAULT_APP_URL="https://raw.githubusercontent.com/alip-sigma/curs-build/main"
WIN2XCUR_JSON_URL="${CURS_WIN2XCUR_JSON_URL:-https://pypi.org/pypi/win2xcur/${WIN2XCUR_VERSION}/json}"

ORIG_ARGS=("$@")
ASSUME_YES=0
FORCE_ACTION=""
LANG_FLAG=""
SHOW_HELP=0
SHOW_VERSION=0
LANG_CODE="id"
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
INPUT_FD=0
USE_ARROWS=0
DRAWN_LINES=0
WORKDIR=""
PYTHON_BIN="python3"
PYTHON_PATH=""
PYTHON_VERSION=""
PY_OK=0
OS_RELEASE_FILE="${CURS_OS_RELEASE:-/etc/os-release}"
DISTRO_ID=""
DISTRO_LIKE=""
DISTRO_NAME=""
DISTRO_VERSION=""
DISTRO_PRETTY=""
PM=""
PM_LABEL=""
CONFIG_FILE=""
STATE_HOME=""
DATA_HOME=""
LOG_PATH=""
LOG_ERROR=""
LOG_WRITTEN=0
JOURNAL=()
CREATED_PATHS=()
MENU_RESULT=-1
MULTI_RESULT=""
ANSWER=""
KEY=""
MULTI_ERROR=0
FAILED_STEP=""

# ------------------------------------------------------------------ warna
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_RED=$'\033[31m'; C_MAGENTA=$'\033[35m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_CYAN=""; C_GREEN=""
  C_YELLOW=""; C_RED=""; C_MAGENTA=""
fi

# ------------------------------------------------------------------ teks
# Semua pesan pengguna ada di sini (ID default, EN). Placeholder memakai %s.
declare -A M_ID=(
  [banner_tagline]="Pemasang cursor Windows/Linux untuk Linux"
  [banner_sub]="pasang · perbaiki · copot"
  [yes]="Ya"
  [no]="Tidak"
  [cancel]="Dibatalkan. Tidak ada yang diubah."
  [menu_hint_single]="↑/↓ pilih · Enter lanjut · q keluar"
  [menu_hint_multi]="↑/↓ pilih · Spasi centang · Enter lanjut · q batal"
  [prompt_choice]="Pilih nomor [1-%s] (Enter = %s): "
  [prompt_multi]="Pilih komponen, pisah koma (kosong = %s): "
  [invalid_choice]="Pilihan tidak valid: %s"
  [need_one]="Pilih minimal satu komponen."
  [yes_no_invalid]="Jawab y atau n."
  [prompt_yn_yes]="[Y/n]"
  [prompt_yn_no]="[y/N]"
  [interrupted]="Dibatalkan oleh pengguna."
  [lang_title]="Pilih bahasa / Choose language"
  [lang_id]="Bahasa Indonesia"
  [lang_en]="English"
  [lang_saved]="Bahasa disimpan ke %s"
  [lang_write_step]="menulis konfigurasi bahasa"
  [err_config]="Gagal menulis konfigurasi %s"
  [action_title]="Pilih tindakan:"
  [action_install_plain]="Pasang curs"
  [action_install_repair]="Perbaiki / perbarui curs"
  [action_uninstall]="Copot curs (uninstall)"
  [action_quit]="Keluar"
  [detected]="Terdeteksi: %s · package manager: %s"
  [detected_unknown]="tidak diketahui"
  [detected_none]="tidak terdeteksi"
  [nixos_note]="NixOS terdeteksi: paket sistem tidak dipasang otomatis. Tambahkan imagemagick/python3 lewat configuration.nix (environment.systemPackages) atau: nix profile install nixpkgs#imagemagick nixpkgs#python3"
  [python_step]="memeriksa Python"
  [python_needed]="curs membutuhkan Python 3.10 atau lebih baru (ditemukan: %s). Pasang python3 dari package manager distro Anda lalu jalankan ulang installer."
  [root_refused]="Jangan jalankan installer sebagai root/sudo. Installer meminta sudo sendiri hanya bila Anda memilih ImageMagick atau /usr/local/bin."
  [need_tty]="Butuh terminal interaktif. Jalankan di terminal, atau pakai --yes untuk mode non-interaktif."
  [comp_title]="Pilih komponen yang dipasang:"
  [comp_curs]="curs"
  [comp_curs_desc]="aplikasi TUI (zipapp) ke %s"
  [comp_win]="win2xcur 0.2.1"
  [comp_win_desc]="konverter di venv privat %s (disarankan)"
  [comp_im]="ImageMagick"
  [comp_im_desc]="paket sistem via %s (butuh sudo, ditanya dulu)"
  [comp_im_desc_nix]="NixOS: hanya cetak petunjuk (tanpa sudo)"
  [comp_im_desc_nopm]="paket sistem: package manager tidak terdeteksi"
  [comp_item_fmt]="%s — %s"
  [loc_title]="Lokasi binary curs:"
  [loc_local]="%s (disarankan, tanpa sudo)"
  [loc_system]="%s (sistem, butuh sudo; hanya atas permintaan)"
  [loc_sudo_missing]="sudo tidak ditemukan; pilih lokasi user atau pasang sudo."
  [summary_title]="Ringkasan:"
  [summary_lang]="Bahasa          : %s"
  [summary_curs]="curs            : %s"
  [summary_win_on]="win2xcur        : %s (win2xcur 0.2.1, venv privat)"
  [summary_win]="win2xcur        : %s"
  [summary_off]="tidak dipilih"
  [summary_image_on]="ImageMagick     : %s (sudo, konfirmasi terpisah)"
  [summary_image]="ImageMagick     : %s"
  [summary_nix_hint]="NixOS (petunjuk)"
  [summary_command]="Perintah        : %s"
  [summary_continue]="Lanjutkan?"
  [step_checksum]="memeriksa checksum SHA-256"
  [step_download]="mengunduh curs"
  [step_resolve_curs]="menyiapkan berkas curs"
  [step_install_curs]="memasang binary curs"
  [step_verify_curs]="memverifikasi binary curs"
  [step_win_check]="memeriksa win2xcur"
  [step_win_meta]="mengambil metadata win2xcur"
  [step_win_download]="mengunduh wheel win2xcur"
  [step_win_verify]="memverifikasi hash wheel win2xcur"
  [step_win_venv]="membuat venv win2xcur"
  [step_win_install]="memasang win2xcur ke venv"
  [step_win_deps]="memasang dependensi win2xcur"
  [step_image_check]="memeriksa ImageMagick"
  [step_image_install]="memasang ImageMagick"
  [step_uninstall_bin]="menghapus binary curs"
  [step_uninstall_venv]="menghapus venv win2xcur"
  [step_uninstall_state]="menghapus state"
  [step_uninstall_logs]="menghapus log"
  [step_uninstall_themes]="menghapus tema cursor"
  [using_local]="Memakai berkas lokal: %s"
  [downloading]="Mengunduh %s ..."
  [err_download]="Gagal mengunduh %s"
  [err_app_url]="CURS_APP_URL belum diatur. Host dist/curs dan dist/curs.sha256 di URL publik, lalu jalankan ulang dengan CURS_APP_URL=<URL_APP> (atau CURS_REPO_URL untuk kompatibilitas)."
  [checksum_missing]="Berkas checksum tidak ditemukan: %s (jalankan 'python3 build.py' untuk checkout lokal)"
  [checksum_invalid]="Format checksum tidak valid di %s"
  [checksum_mismatch]="Checksum SHA-256 tidak cocok untuk %s\n  diharapkan: %s\n  dihitung   : %s"
  [checksum_ok]="SHA-256 terverifikasi: %s"
  [curs_installed]="curs terpasang: %s (%s)"
  [err_install_curs]="Gagal memasang curs ke %s"
  [err_remove]="Gagal menghapus %s"
  [err_command]="Perintah gagal: %s"
  [curs_skipped]="curs tidak dipilih; binary tidak dipasang."
  [curs_noexec]="Binary curs tidak bisa dijalankan setelah dipasang: %s"
  [path_missing]="%s belum ada di PATH."
  [path_hint_bash]="Tambahkan ke ~/.bashrc atau ~/.zshrc:\n  export PATH=\"%s:\$PATH\""
  [path_hint_fish]="Untuk fish:\n  fish_add_path %s"
  [path_hint_now]="Untuk sesi ini saja:\n  export PATH=\"%s:\$PATH\""
  [win_already]="win2xcur 0.2.1 sudah terpasang: %s"
  [win_installing]="Memasang win2xcur 0.2.1 di venv privat %s"
  [err_win_meta]="Gagal mengunduh metadata PyPI %s"
  [win_no_wheel]="Wheel win2xcur 0.2.1 tidak ditemukan di metadata PyPI."
  [win_hash]="Hash wheel win2xcur tidak cocok\n  diharapkan: %s\n  dihitung   : %s"
  [win_hash_ok]="Hash wheel win2xcur terverifikasi: %s"
  [win_venv_fail]="Gagal membuat venv di %s. Di Debian/Ubuntu pasang dulu: sudo apt-get install python3-venv"
  [win_pip_fail]="Gagal memasang win2xcur dengan pip (--require-hashes)."
  [win_deps_note]="Memasang dependensi numpy dan Wand ..."
  [win_deps_fail]="Gagal memasang dependensi numpy/Wand untuk win2xcur."
  [win_verify_fail]="win2xcur 0.2.1 tidak ditemukan di venv setelah pemasangan: %s"
  [win_done]="win2xcur siap: %s"
  [image_present]="ImageMagick sudah terpasang."
  [image_nix]="NixOS: ImageMagick tidak dipasang otomatis. Tambahkan 'pkgs.imagemagick' ke environment.systemPackages (configuration.nix) atau jalankan: nix profile install nixpkgs#imagemagick"
  [image_no_pm]="Package manager tidak terdeteksi; pasang ImageMagick (imagemagick, libmagickwand-dev, python3-venv) secara manual."
  [image_no_sudo]="sudo tidak ditemukan. Jalankan manual: %s"
  [image_cmd_intro]="ImageMagick perlu sudo. Perintah persisnya:\n  %s"
  [image_confirm]="Jalankan perintah di atas sekarang?"
  [image_skipped]="ImageMagick dilewati (tidak dijalankan)."
  [image_skipped_yes]="ImageMagick dilewati dalam mode --yes (butuh sudo; jalankan interaktif atau pasang manual)."
  [image_failed]="Perintah ImageMagick gagal: %s"
  [image_done]="ImageMagick selesai dipasang."
  [done_title]="Selesai."
  [done_run]="Jalankan 'curs' untuk mulai. Butuh Python 3.10+ dan terminal interaktif."
  [done_note_win]="Jika win2xcur gagal saat runtime, pastikan ImageMagick/libMagickWand terpasang; curs otomatis memakai konverter bawaan."
  [fail_title]="Installer gagal: %s"
  [fail_log]="Log error ditulis ke: %s"
  [fail_nolog]="Tidak bisa menulis log error: %s"
  [usage_hint]="Coba 'bash install.sh --help'."
  [err_unknown_opt]="Opsi tidak dikenal: %s"
  [err_unexpected_arg]="Argumen tidak terduga: %s"
  [err_missing_arg]="Opsi %s membutuhkan argumen."
  [err_bad_lang]="Bahasa tidak dikenal: %s (pakai id atau en)"
  [uninstall_title]="Copot curs (uninstall)"
  [uninstall_plan]="Yang akan dicopot:"
  [uninstall_item_bin]="  - binary curs: %s"
  [uninstall_item_venv]="  - venv win2xcur: %s"
  [uninstall_none]="Tidak ada binary atau venv curs yang ditemukan."
  [uninstall_confirm]="Copot sekarang?"
  [uninstall_will_ask]="State, log, dan tema cursor ditanyakan terpisah (default: dipertahankan)."
  [uninstall_removed]="Dihapus: %s"
  [uninstall_not_ours]="Dilewati (bukan binary curs milik installer): %s"
  [uninstall_missing]="Tidak ada: %s"
  [uninstall_system_confirm]="Hapus juga %s dengan sudo?\n  %s"
  [uninstall_system_skipped_yes]="Mode --yes tidak menghapus %s (butuh sudo)."
  [uninstall_state_confirm]="Hapus state curs (%s)?"
  [uninstall_logs_confirm]="Hapus %s berkas log error curs di %s?"
  [uninstall_themes_list]="Tema cursor milik curs yang ditemukan:"
  [uninstall_themes_confirm]="Hapus tema cursor milik curs ini? Tema lain tidak disentuh."
  [uninstall_kept]="Dipertahankan: %s"
  [uninstall_config_kept]="Konfigurasi dipertahankan: %s"
  [uninstall_done]="Uninstall selesai."
  [log_none]="tidak ada"
  [log_unknown]="tidak diketahui"
  [step_default]="menjalankan installer"
  [help_text]="curs installer — pasang, perbaiki, perbarui, atau copot curs\n\nPemakaian:\n  curl -fsSL <URL_INSTALLER>/install.sh | bash\n  bash installer/install.sh [opsi]\n\nOpsi:\n  -y, --yes          non-interaktif: pasang curs + win2xcur dengan default\n      --lang id|en   pilih bahasa antarmuka dan simpan ke config\n      --uninstall    buka alur uninstall (dengan --yes: tanpa tanya, state/log/tema dipertahankan)\n  -h, --help         tampilkan bantuan ini\n      --version      tampilkan versi\n\nLingkungan:\n  CURS_APP_URL           URL dasar yang menyediakan dist/curs dan dist/curs.sha256\n                         (default: %s; build aplikasi di-host terpisah)\n  CURS_REPO_URL          alias lama untuk CURS_APP_URL\n  CURS_INSTALLER_URL     URL dasar repo installer ini (default: %s)\n  CURS_LANG=id|en        bahasa awal bila config belum ada\n  CURS_FORCE_DOWNLOAD=1  abaikan dist/ lokal, unduh dari CURS_APP_URL\n\nKomponen yang bisa dipilih:\n  curs         aplikasi TUI (zipapp) ke ~/.local/bin/curs\n  win2xcur     versi 0.2.1 di venv privat ~/.local/share/curs/venv (default)\n  ImageMagick  paket sistem lewat package manager distro (butuh sudo, ditanya dulu)\n\nTanpa telemetri. Tidak ada yang diubah tanpa konfirmasi. Aman dijalankan ulang.\n"
)

declare -A M_EN=(
  [banner_tagline]="Windows/Linux cursor installer for Linux"
  [banner_sub]="install · repair · uninstall"
  [yes]="Yes"
  [no]="No"
  [cancel]="Cancelled. Nothing was changed."
  [menu_hint_single]="↑/↓ move · Enter select · q quit"
  [menu_hint_multi]="↑/↓ move · Space toggle · Enter continue · q cancel"
  [prompt_choice]="Choose number [1-%s] (Enter = %s): "
  [prompt_multi]="Choose components, comma-separated (empty = %s): "
  [invalid_choice]="Invalid choice: %s"
  [need_one]="Select at least one component."
  [yes_no_invalid]="Answer y or n."
  [prompt_yn_yes]="[Y/n]"
  [prompt_yn_no]="[y/N]"
  [interrupted]="Cancelled by user."
  [lang_title]="Choose language / Pilih bahasa"
  [lang_id]="Bahasa Indonesia"
  [lang_en]="English"
  [lang_saved]="Language saved to %s"
  [lang_write_step]="writing language config"
  [err_config]="Failed to write config %s"
  [action_title]="What do you want to do?"
  [action_install_plain]="Install curs"
  [action_install_repair]="Repair / update curs"
  [action_uninstall]="Uninstall curs"
  [action_quit]="Quit"
  [detected]="Detected: %s · package manager: %s"
  [detected_unknown]="unknown"
  [detected_none]="not detected"
  [nixos_note]="NixOS detected: system packages are not installed automatically. Add imagemagick/python3 via configuration.nix (environment.systemPackages) or: nix profile install nixpkgs#imagemagick nixpkgs#python3"
  [python_step]="checking Python"
  [python_needed]="curs requires Python 3.10 or newer (found: %s). Install python3 from your distro package manager and re-run the installer."
  [root_refused]="Do not run the installer as root/sudo. The installer asks for sudo itself only if you choose ImageMagick or /usr/local/bin."
  [need_tty]="An interactive terminal is required. Run in a terminal, or use --yes for non-interactive mode."
  [comp_title]="Select components to install:"
  [comp_curs]="curs"
  [comp_curs_desc]="TUI app (zipapp) to %s"
  [comp_win]="win2xcur 0.2.1"
  [comp_win_desc]="converter in private venv %s (recommended)"
  [comp_im]="ImageMagick"
  [comp_im_desc]="system package via %s (needs sudo, asks first)"
  [comp_im_desc_nix]="NixOS: prints instructions only (no sudo)"
  [comp_im_desc_nopm]="system package: package manager not detected"
  [comp_item_fmt]="%s — %s"
  [loc_title]="curs binary location:"
  [loc_local]="%s (recommended, no sudo)"
  [loc_system]="%s (system-wide, needs sudo; only by request)"
  [loc_sudo_missing]="sudo not found; choose the user location or install sudo."
  [summary_title]="Summary:"
  [summary_lang]="Language        : %s"
  [summary_curs]="curs            : %s"
  [summary_win_on]="win2xcur        : %s (win2xcur 0.2.1, private venv)"
  [summary_win]="win2xcur        : %s"
  [summary_off]="not selected"
  [summary_image_on]="ImageMagick     : %s (sudo, separate confirmation)"
  [summary_image]="ImageMagick     : %s"
  [summary_nix_hint]="NixOS (instructions)"
  [summary_command]="Command         : %s"
  [summary_continue]="Continue?"
  [step_checksum]="verifying SHA-256 checksum"
  [step_download]="downloading curs"
  [step_resolve_curs]="preparing curs artifact"
  [step_install_curs]="installing curs binary"
  [step_verify_curs]="verifying curs binary"
  [step_win_check]="checking win2xcur"
  [step_win_meta]="fetching win2xcur metadata"
  [step_win_download]="downloading win2xcur wheel"
  [step_win_verify]="verifying win2xcur wheel hash"
  [step_win_venv]="creating win2xcur venv"
  [step_win_install]="installing win2xcur into venv"
  [step_win_deps]="installing win2xcur dependencies"
  [step_image_check]="checking ImageMagick"
  [step_image_install]="installing ImageMagick"
  [step_uninstall_bin]="removing curs binary"
  [step_uninstall_venv]="removing win2xcur venv"
  [step_uninstall_state]="removing state"
  [step_uninstall_logs]="removing logs"
  [step_uninstall_themes]="removing cursor themes"
  [using_local]="Using local artifact: %s"
  [downloading]="Downloading %s ..."
  [err_download]="Failed to download %s"
  [err_app_url]="CURS_APP_URL is not set. Host dist/curs and dist/curs.sha256 at a public URL, then re-run with CURS_APP_URL=<URL_APP> (or CURS_REPO_URL for compatibility)."
  [checksum_missing]="Checksum file not found: %s (run 'python3 build.py' for a local checkout)"
  [checksum_invalid]="Invalid checksum format in %s"
  [checksum_mismatch]="SHA-256 checksum mismatch for %s\n  expected: %s\n  actual  : %s"
  [checksum_ok]="SHA-256 verified: %s"
  [curs_installed]="curs installed: %s (%s)"
  [err_install_curs]="Failed to install curs to %s"
  [err_remove]="Failed to remove %s"
  [err_command]="Command failed: %s"
  [curs_skipped]="curs not selected; binary not installed."
  [curs_noexec]="Installed curs binary cannot be executed: %s"
  [path_missing]="%s is not in PATH yet."
  [path_hint_bash]="Add to ~/.bashrc or ~/.zshrc:\n  export PATH=\"%s:\$PATH\""
  [path_hint_fish]="For fish:\n  fish_add_path %s"
  [path_hint_now]="For this session only:\n  export PATH=\"%s:\$PATH\""
  [win_already]="win2xcur 0.2.1 is already installed: %s"
  [win_installing]="Installing win2xcur 0.2.1 in private venv %s"
  [err_win_meta]="Failed to fetch PyPI metadata %s"
  [win_no_wheel]="win2xcur 0.2.1 wheel not found in PyPI metadata."
  [win_hash]="win2xcur wheel hash mismatch\n  expected: %s\n  actual  : %s"
  [win_hash_ok]="win2xcur wheel hash verified: %s"
  [win_venv_fail]="Failed to create venv at %s. On Debian/Ubuntu install first: sudo apt-get install python3-venv"
  [win_pip_fail]="Failed to install win2xcur with pip (--require-hashes)."
  [win_deps_note]="Installing numpy and Wand dependencies ..."
  [win_deps_fail]="Failed to install numpy/Wand dependencies for win2xcur."
  [win_verify_fail]="win2xcur 0.2.1 not found in venv after installation: %s"
  [win_done]="win2xcur ready: %s"
  [image_present]="ImageMagick is already installed."
  [image_nix]="NixOS: ImageMagick is not installed automatically. Add 'pkgs.imagemagick' to environment.systemPackages (configuration.nix) or run: nix profile install nixpkgs#imagemagick"
  [image_no_pm]="Package manager not detected; install ImageMagick (imagemagick, libmagickwand-dev, python3-venv) manually."
  [image_no_sudo]="sudo not found. Run manually: %s"
  [image_cmd_intro]="ImageMagick needs sudo. Exact command:\n  %s"
  [image_confirm]="Run the command above now?"
  [image_skipped]="ImageMagick skipped (not run)."
  [image_skipped_yes]="ImageMagick skipped in --yes mode (needs sudo; run interactively or install manually)."
  [image_failed]="ImageMagick command failed: %s"
  [image_done]="ImageMagick installation finished."
  [done_title]="Done."
  [done_run]="Run 'curs' to start. It needs Python 3.10+ and an interactive terminal."
  [done_note_win]="If win2xcur fails at runtime, make sure ImageMagick/libMagickWand is installed; curs automatically falls back to the built-in converter."
  [fail_title]="Installer failed: %s"
  [fail_log]="Error log written to: %s"
  [fail_nolog]="Could not write error log: %s"
  [usage_hint]="Try 'bash install.sh --help'."
  [err_unknown_opt]="Unknown option: %s"
  [err_unexpected_arg]="Unexpected argument: %s"
  [err_missing_arg]="Option %s requires an argument."
  [err_bad_lang]="Unknown language: %s (use id or en)"
  [uninstall_title]="Uninstall curs"
  [uninstall_plan]="The following will be removed:"
  [uninstall_item_bin]="  - curs binary: %s"
  [uninstall_item_venv]="  - win2xcur venv: %s"
  [uninstall_none]="No curs binary or venv found."
  [uninstall_confirm]="Uninstall now?"
  [uninstall_will_ask]="State, logs, and cursor themes are asked separately (default: kept)."
  [uninstall_removed]="Removed: %s"
  [uninstall_not_ours]="Skipped (not an installer-owned curs binary): %s"
  [uninstall_missing]="Not present: %s"
  [uninstall_system_confirm]="Also remove %s with sudo?\n  %s"
  [uninstall_system_skipped_yes]="--yes mode does not remove %s (needs sudo)."
  [uninstall_state_confirm]="Remove curs state (%s)?"
  [uninstall_logs_confirm]="Remove %s curs error log file(s) in %s?"
  [uninstall_themes_list]="curs-owned cursor themes found:"
  [uninstall_themes_confirm]="Remove these curs-owned cursor themes? Other themes are not touched."
  [uninstall_kept]="Kept: %s"
  [uninstall_config_kept]="Config kept: %s"
  [uninstall_done]="Uninstall complete."
  [log_none]="none"
  [log_unknown]="unknown"
  [step_default]="running installer"
  [help_text]="curs installer — install, repair, update, or uninstall curs\n\nUsage:\n  curl -fsSL <URL_INSTALLER>/install.sh | bash\n  bash installer/install.sh [options]\n\nOptions:\n  -y, --yes          non-interactive: install curs + win2xcur with defaults\n      --lang id|en   choose interface language and save it to config\n      --uninstall    open the uninstall flow (with --yes: no prompts, keeps state/logs/themes)\n  -h, --help         show this help\n      --version      show version\n\nEnvironment:\n  CURS_APP_URL           base URL hosting dist/curs and dist/curs.sha256\n                         (default: %s; the app build is hosted separately)\n  CURS_REPO_URL          legacy alias for CURS_APP_URL\n  CURS_INSTALLER_URL     base URL of this installer repository (default: %s)\n  CURS_LANG=id|en        initial language when config is missing\n  CURS_FORCE_DOWNLOAD=1  ignore local dist/, download from CURS_APP_URL\n\nSelectable components:\n  curs         TUI app (zipapp) to ~/.local/bin/curs\n  win2xcur     version 0.2.1 in private venv ~/.local/share/curs/venv (default)\n  ImageMagick  system package via distro package manager (needs sudo, asks first)\n\nNo telemetry. Nothing changes without confirmation. Safe to re-run.\n"
)

t() {
  local key="$1"
  if [[ "$LANG_CODE" == "en" ]]; then
    printf '%s' "${M_EN[$key]:-${M_ID[$key]:-$key}}"
  else
    printf '%s' "${M_ID[$key]:-$key}"
  fi
}

say() {
  local key="$1"; shift
  local fmt
  fmt="$(t "$key")"
  printf -- "$fmt" "$@"
  printf '\n'
}

# ------------------------------------------------------------------ util
trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

pretty_path() {
  local p="$1"
  if [[ -n "${HOME:-}" && "$p" == "$HOME/"* ]]; then
    printf '~/%s' "${p#"$HOME/"}"
  else
    printf '%s' "$p"
  fi
}

journal() {
  JOURNAL+=("$(date '+%H:%M:%S') $1")
}

normalize_lang() {
  local raw
  raw="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  raw="${raw%%_*}"
  raw="${raw%%-*}"
  case "$raw" in
    id|indonesia|ind|bahasa) printf 'id' ;;
    en|english|eng|inggris) printf 'en' ;;
    *) return 1 ;;
  esac
}

usage_error() {
  local msg="$1"
  printf '%s: %s\n' "$APP_NAME" "$msg" >&2
  printf '%s\n' "$(t usage_hint)" >&2
  exit 2
}

# ------------------------------------------------------------------ argumen
parse_args() {
  while (($#)); do
    case "$1" in
      -y|--yes)
        ASSUME_YES=1
        shift
        ;;
      --uninstall)
        FORCE_ACTION="uninstall"
        shift
        ;;
      --lang)
        if (($# < 2)); then
          usage_error "$(printf -- "$(t err_missing_arg)" "--lang")"
        fi
        LANG_FLAG="$2"
        shift 2
        ;;
      --lang=*)
        LANG_FLAG="${1#*=}"
        shift
        ;;
      -h|--help)
        SHOW_HELP=1
        shift
        ;;
      --version)
        SHOW_VERSION=1
        shift
        ;;
      --)
        shift
        if (($#)); then
          usage_error "$(printf -- "$(t err_unexpected_arg)" "$1")"
        fi
        ;;
      -*)
        usage_error "$(printf -- "$(t err_unknown_opt)" "$1")"
        ;;
      *)
        usage_error "$(printf -- "$(t err_unexpected_arg)" "$1")"
        ;;
    esac
  done
}

init_language_early() {
  local saved=""
  if [[ -n "${LANG_FLAG:-}" ]]; then
    if ! LANG_CODE="$(normalize_lang "$LANG_FLAG")"; then
      LANG_CODE="id"
      usage_error "$(printf -- "$(t err_bad_lang)" "$LANG_FLAG")"
    fi
    return 0
  fi
  if [[ -n "${CURS_LANG:-}" ]]; then
    if LANG_CODE="$(normalize_lang "${CURS_LANG}")"; then
      return 0
    fi
  fi
  LANG_CODE="id"
  # Baca config lebih awal bila Python ada; kalau tidak, regex sederhana.
  if [[ -n "${HOME:-}" && -f "${CONFIG_FILE:-/nonexistent}" ]]; then
    saved="$(read_config_language || true)"
    if [[ -n "$saved" ]]; then
      LANG_CODE="$saved"
    fi
  fi
}

# ------------------------------------------------------------------ paths & runtime
xdg_dir() {
  local key="$1" default="$2" val="${!1:-}"
  if [[ -n "$val" ]]; then
    if [[ "$val" == /* ]]; then
      printf '%s' "$val"
    else
      printf '%s' "$HOME/$val"
    fi
  else
    printf '%s' "$default"
  fi
}

setup_paths() {
  if [[ -z "${HOME:-}" || ! -d "${HOME:-}" ]]; then
    printf '%s: HOME tidak valid atau tidak ditemukan.\n' "$APP_NAME" >&2
    exit 1
  fi
  CONFIG_FILE="$(xdg_dir XDG_CONFIG_HOME "$HOME/.config")/curs/config.json"
  STATE_HOME="$(xdg_dir XDG_STATE_HOME "$HOME/.local/state")"
  DATA_HOME="$(xdg_dir XDG_DATA_HOME "$HOME/.local/share")"
  CACHE_HOME="$(xdg_dir XDG_CACHE_HOME "$HOME/.cache")"
  SYSTEM_BIN_DIR="${CURS_SYSTEM_BIN_DIR:-/usr/local/bin}"
  LOCAL_BIN_DIR="$HOME/.local/bin"
  LOCAL_BIN_FILE="$LOCAL_BIN_DIR/curs"
  SYSTEM_BIN_FILE="$SYSTEM_BIN_DIR/curs"
  VENV_DIR="$DATA_HOME/curs/venv"
  LOG_DIR_DEFAULT="$HOME/Document/error"
  LOG_DIR_FALLBACK="$CACHE_HOME/curs"
}

setup_script_dir() {
  if [[ -n "$SCRIPT_PATH" ]]; then
    local dir
    dir="$(dirname "$SCRIPT_PATH")"
    if [[ -d "$dir" ]]; then
      SCRIPT_DIR="$(cd "$dir" && pwd -P)"
    fi
  fi
}

setup_input() {
  # Saat dipipe (BASH_SOURCE kosong), bash membaca skrip dari fd 0; input
  # pengguna harus dibuka dari /dev/tty lewat fd terpisah.
  if [[ -z "$SCRIPT_PATH" ]]; then
    if { exec 3</dev/tty; } 2>/dev/null; then
      INPUT_FD=3
    else
      INPUT_FD=0
      if (( ! ASSUME_YES )); then
        printf '%s: %s\n' "$APP_NAME" "$(t need_tty)" >&2
        exit 2
      fi
    fi
  else
    INPUT_FD=0
  fi
  USE_ARROWS=0
  if [[ -t "$INPUT_FD" && -t 1 && "${TERM:-dumb}" != "dumb" && -z "${CURS_FORCE_NUMBERED:-}" ]]; then
    USE_ARROWS=1
  fi
}

detect_python() {
  local cand="${CURS_PYTHON:-python3}"
  PYTHON_BIN="$cand"
  PYTHON_PATH=""
  PYTHON_VERSION=""
  PY_OK=0
  if command -v "$cand" >/dev/null 2>&1; then
    PYTHON_PATH="$(command -v "$cand")"
    PYTHON_BIN="$PYTHON_PATH"
    PYTHON_VERSION="$("$PYTHON_PATH" -c 'import sys; print(".".join(str(x) for x in sys.version_info[:3]))' 2>/dev/null || true)"
    if "$PYTHON_PATH" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' >/dev/null 2>&1; then
      PY_OK=1
    fi
  fi
}

read_config_language() {
  [[ -f "$CONFIG_FILE" ]] || return 1
  local val=""
  if (( PY_OK )); then
    val="$("$PYTHON_BIN" - "$CONFIG_FILE" <<'PY' 2>/dev/null || true
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, dict) and isinstance(data.get("language"), str):
        print(data["language"])
except Exception:
    pass
PY
)"
    if [[ -z "$val" ]] && [[ ! -s "$CONFIG_FILE" ]]; then
      return 1
    fi
  else
    val="$(grep -o '"language"[[:space:]]*:[[:space:]]*"[^"]*"' "$CONFIG_FILE" 2>/dev/null | head -n 1 | sed -E 's/.*"([^"]*)"$/\1/' || true)"
  fi
  if [[ -n "$val" ]]; then
    normalize_lang "$val" 2>/dev/null || return 1
  else
    return 1
  fi
}

# ------------------------------------------------------------------ distro
detect_distro() {
  DISTRO_ID=""; DISTRO_LIKE=""; DISTRO_NAME=""; DISTRO_VERSION=""; DISTRO_PRETTY=""
  if [[ -r "$OS_RELEASE_FILE" ]]; then
    local line key val
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      line="$(trim "$line")"
      [[ -z "$line" || "$line" == \#* ]] && continue
      [[ "$line" == *=* ]] || continue
      key="${line%%=*}"
      key="$(trim "$key")"
      val="${line#*=}"
      val="$(trim "$val")"
      if [[ "$val" == \"*\" && "$val" == *\" &&
            ${#val} -ge 2 ]]; then
        val="${val:1:${#val}-2}"
      elif [[ "$val" == \'*\' && "$val" == *\' &&
            ${#val} -ge 2 ]]; then
        val="${val:1:${#val}-2}"
      fi
      case "$key" in
        ID) DISTRO_ID="$val" ;;
        ID_LIKE) DISTRO_LIKE="$val" ;;
        NAME) DISTRO_NAME="$val" ;;
        VERSION) DISTRO_VERSION="$val" ;;
        PRETTY_NAME) DISTRO_PRETTY="$val" ;;
      esac
    done < "$OS_RELEASE_FILE"
  fi
  local tokens=()
  if [[ -n "$DISTRO_ID" ]]; then
    tokens+=("${DISTRO_ID,,}")
  fi
  if [[ -n "$DISTRO_LIKE" ]]; then
    local tok
    for tok in $DISTRO_LIKE; do
      tokens+=("${tok,,}")
    done
  fi

  PM=""; PM_LABEL=""
  local tok
  for tok in "${tokens[@]}"; do
    case "$tok" in
      nixos)
        PM="nix"; PM_LABEL="NixOS"; break ;;
      arch|archarm|manjaro|endeavouros|cachyos|garuda|artix|arcolinux)
        PM="pacman"; PM_LABEL="pacman"; break ;;
      fedora|rhel|centos|rocky|almalinux|nobara)
        PM="dnf"; PM_LABEL="dnf"; break ;;
      void)
        PM="xbps"; PM_LABEL="xbps"; break ;;
      gentoo|funtoo)
        PM="emerge"; PM_LABEL="emerge"; break ;;
      debian|ubuntu|linuxmint|pop|elementary|kali|raspbian|devuan|neon|zorin|mx|deepin|parrot)
        PM="apt"; PM_LABEL="apt"; break ;;
      opensuse*|suse|sles|sled)
        PM="zypper"; PM_LABEL="zypper"; break ;;
    esac
  done
  if [[ -z "$PM" ]]; then
    local cand
    for cand in pacman dnf xbps-install emerge apt-get zypper; do
      if command -v "$cand" >/dev/null 2>&1; then
        case "$cand" in
          pacman) PM="pacman"; PM_LABEL="pacman" ;;
          dnf) PM="dnf"; PM_LABEL="dnf" ;;
          xbps-install) PM="xbps"; PM_LABEL="xbps" ;;
          emerge) PM="emerge"; PM_LABEL="emerge" ;;
          apt-get) PM="apt"; PM_LABEL="apt" ;;
          zypper) PM="zypper"; PM_LABEL="zypper" ;;
        esac
        break
      fi
    done
  fi
}

distro_display() {
  if [[ -n "$DISTRO_PRETTY" ]]; then
    printf '%s' "$DISTRO_PRETTY"
  elif [[ -n "$DISTRO_NAME" && -n "$DISTRO_VERSION" ]]; then
    printf '%s %s' "$DISTRO_NAME" "$DISTRO_VERSION"
  elif [[ -n "$DISTRO_NAME" ]]; then
    printf '%s' "$DISTRO_NAME"
  elif [[ -n "$DISTRO_ID" ]]; then
    printf '%s' "$DISTRO_ID"
  else
    t detected_unknown
  fi
}

distro_for_log() {
  if [[ -n "$DISTRO_NAME" && -n "$DISTRO_VERSION" ]]; then
    printf '%s %s' "$DISTRO_NAME" "$DISTRO_VERSION"
  elif [[ -n "$DISTRO_PRETTY" ]]; then
    printf '%s' "$DISTRO_PRETTY"
  else
    t log_unknown
  fi
}

resolve_sudo() {
  SUDO_BIN=""
  if [[ -n "${CURS_SUDO:-}" ]]; then
    if command -v "$CURS_SUDO" >/dev/null 2>&1; then
      SUDO_BIN="$CURS_SUDO"
    else
      SUDO_BIN="$CURS_SUDO"
    fi
  elif command -v sudo >/dev/null 2>&1; then
    SUDO_BIN="sudo"
  elif command -v doas >/dev/null 2>&1; then
    SUDO_BIN="doas"
  fi
  if [[ -n "$SUDO_BIN" ]]; then
    SUDO_DISPLAY="$(basename -- "$SUDO_BIN")"
  else
    SUDO_DISPLAY="sudo"
  fi
}

# ------------------------------------------------------------------ log error installer
argv_repr() {
  local prog="${SCRIPT_PATH:-install.sh}"
  if (( PY_OK )); then
    "$PYTHON_BIN" -c 'import sys; print(repr(sys.argv[2:]))' -- "$prog" "${ORIG_ARGS[@]}" 2>/dev/null && return 0
  fi
  local out="['$prog'"
  local a
  for a in "${ORIG_ARGS[@]}"; do
    out+=", '$a'"
  done
  out+="]"
  printf '%s' "$out"
}

python_for_log() {
  if [[ -n "$PYTHON_PATH" ]]; then
    "$PYTHON_PATH" -c 'import platform, sys; print(f"{sys.version.split()[0]} ({platform.platform()})")' 2>/dev/null && return 0
  fi
  t log_none
}

session_for_log() {
  local raw="${XDG_CURRENT_DESKTOP:-${XDG_SESSION_DESKTOP:-${DESKTOP_SESSION:-}}}"
  if [[ -z "$raw" ]]; then
    t log_unknown
    return 0
  fi
  raw="${raw%%:*}"
  raw="${raw//;/ }"
  if [[ -n "${XDG_SESSION_TYPE:-}" ]]; then
    printf '%s (%s)' "$raw" "${XDG_SESSION_TYPE}"
  else
    printf '%s' "$raw"
  fi
}

win2xcur_for_log() {
  local p=""
  if [[ -x "$VENV_DIR/bin/win2xcur" ]]; then
    p="$VENV_DIR/bin/win2xcur"
  elif command -v win2xcur >/dev/null 2>&1; then
    p="$(command -v win2xcur)"
  fi
  if [[ -z "$p" ]]; then
    printf '%s' "$(t log_none)"
    return 0
  fi
  local ver=""
  if (( PY_OK )); then
    if [[ -x "$VENV_DIR/bin/python" ]]; then
      ver="$("$VENV_DIR/bin/python" -c 'import importlib.metadata as m; print(m.version("win2xcur"))' 2>/dev/null || true)"
    fi
    if [[ -z "$ver" ]]; then
      ver="$("$PYTHON_BIN" -c 'import importlib.metadata as m; print(m.version("win2xcur"))' 2>/dev/null || true)"
    fi
  fi
  printf '%s (%s)' "$p" "${ver:-$(t log_unknown)}"
}

prune_logs() {
  local dir="$1"
  local -a files=()
  local f
  while IFS= read -r f; do
    [[ -n "$f" ]] && files+=("$f")
  done < <(find "$dir" -maxdepth 1 -type f -name 'curs-*.log' 2>/dev/null | sort)
  local n=${#files[@]}
  local i
  for ((i = 0; i < n - 30; i++)); do
    rm -f -- "${files[$i]}" 2>/dev/null || true
  done
}

write_error_log() {
  local step="$1" tb="$2"
  LOG_PATH=""
  LOG_ERROR=""
  local stamp
  stamp="$(date '+%Y%m%d-%H%M%S')"
  local -a dirs=("$LOG_DIR_DEFAULT" "$LOG_DIR_FALLBACK")
  local dir path n=1
  for dir in "${dirs[@]}"; do
    mkdir -p "$dir" 2>/dev/null || continue
    path="$dir/curs-$stamp.log"
    while [[ -e "$path" ]]; do
      path="$dir/curs-$stamp-$n.log"
      n=$((n + 1))
    done
    if ! { : > "$path"; } 2>/dev/null; then
      LOG_ERROR="tidak bisa menulis $path"
      continue
    fi
    {
      printf 'curs versi: %s\n' "$APP_VERSION"
      printf 'waktu: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
      printf 'argv: %s\n' "$(argv_repr)"
      printf 'python: %s\n' "$(python_for_log)"
      printf 'distro: %s\n' "$(distro_for_log)"
      printf 'sesi: %s\n' "$(session_for_log)"
      printf 'rice: %s\n' "$(t log_unknown)"
      printf 'win2xcur: %s\n' "$(win2xcur_for_log)"
      printf 'langkah gagal: %s\n' "$step"
      printf 'traceback:\n'
      if [[ -n "$tb" ]]; then
        printf '%s\n' "$tb"
      fi
      printf '50 peristiwa terakhir:\n'
      local total=${#JOURNAL[@]} start=0 i
      if (( total > 50 )); then
        start=$((total - 50))
      fi
      for ((i = start; i < total; i++)); do
        printf '  %s\n' "${JOURNAL[$i]}"
      done
    } > "$path" 2>/dev/null || {
      LOG_ERROR="gagal menulis $path"
      rm -f -- "$path" 2>/dev/null || true
      continue
    }
    prune_logs "$dir"
    LOG_PATH="$path"
    LOG_ERROR=""
    return 0
  done
  return 1
}

on_exit_cleanup() {
  if [[ -n "$WORKDIR" && -d "$WORKDIR" ]]; then
    rm -rf -- "$WORKDIR" 2>/dev/null || true
  fi
}

die() {
  local msg="$1"
  local tb=""
  tb="installer: $msg"
  tb+=$'\n'"berkas: ${SCRIPT_PATH:-install.sh}"
  tb+=$'\n'"baris: ${BASH_LINENO[0]:-?}"
  printf '%s: %s\n' "$APP_NAME" "$msg" >&2
  log_and_exit 1 "$tb"
}

on_err() {
  local status="$1" line="$2" cmd="$3"
  trap - ERR
  set +e
  local tb
  tb="command failed with exit status $status"$'\n'"perintah: $cmd"$'\n'"baris: $line"$'\n'"fungsi: ${FUNCNAME[*]:-}"
  log_and_exit "$status" "$tb"
}

on_interrupt() {
  trap - ERR
  set +e
  printf '\n%s\n' "$(t interrupted)" >&2
  exit 130
}

log_and_exit() {
  local status="$1" tb="$2"
  trap - ERR
  set +e
  if (( LOG_WRITTEN == 0 )); then
    LOG_WRITTEN=1
    local step="$FAILED_STEP"
    [[ -z "$step" ]] && step="$(t step_default)"
    if write_error_log "$step" "$tb"; then
      printf '\n%s\n' "${C_RED}$(printf -- "$(t fail_title)" "$step")${C_RESET}" >&2
      printf '%s\n' "${C_DIM}$(printf -- "$(t fail_log)" "$LOG_PATH")${C_RESET}" >&2
    else
      printf '\n%s\n' "${C_RED}$(printf -- "$(t fail_title)" "$step")${C_RESET}" >&2
      printf '%s\n' "${C_RED}$(printf -- "$(t fail_nolog)" "${LOG_ERROR:-unknown}")${C_RESET}" >&2
    fi
  fi
  exit "${status:-1}"
}

# ------------------------------------------------------------------ menu
draw_screen() {
  if (( DRAWN_LINES > 0 )); then
    printf '\033[%dA\033[J' "$DRAWN_LINES"
  fi
  local line
  for line in "${DRAW[@]}"; do
    printf '%s\n' "$line"
  done
  DRAWN_LINES=${#DRAW[@]}
}

read_answer() {
  local line=""
  if ! IFS= read -r line <&"$INPUT_FD"; then
    ANSWER=""
    return 1
  fi
  line="${line%$'\r'}"
  ANSWER="$line"
  if [[ ! -t "$INPUT_FD" ]]; then
    printf '\n'
  fi
  return 0
}

read_key() {
  local key="" rest="" seq2=""
  KEY=""
  if ! IFS= read -rsn1 key <&"$INPUT_FD"; then
    KEY="EOF"
    return 0
  fi
  if [[ "$key" == $'\x1b' ]]; then
    if IFS= read -rsn1 -t 0.08 rest <&"$INPUT_FD"; then
      if [[ "$rest" == "[" || "$rest" == "O" ]]; then
        if IFS= read -rsn1 -t 0.08 seq2 <&"$INPUT_FD"; then
          case "$seq2" in
            A) KEY="UP"; return 0 ;;
            B) KEY="DOWN"; return 0 ;;
            C) KEY="RIGHT"; return 0 ;;
            D) KEY="LEFT"; return 0 ;;
          esac
        fi
      fi
      KEY="ESC"
      return 0
    fi
    KEY="ESC"
    return 0
  fi
  case "$key" in
    ""|$'\n'|$'\r') KEY="ENTER" ;;
    k) KEY="UP" ;;
    j) KEY="DOWN" ;;
    " ") KEY="SPACE" ;;
    q|Q) KEY="QUIT" ;;
    *) KEY="OTHER" ;;
  esac
}

# menu_single <judul> <default 0-based> <item>...
menu_single() {
  local title="$1" def="$2"
  shift 2
  local -a items=("$@")
  local count=${#items[@]}
  MENU_RESULT=-1
  if (( count == 0 )); then
    return 0
  fi
  if (( def < 0 || def >= count )); then
    def=0
  fi
  local i sel="$def"
  if (( USE_ARROWS )); then
    while true; do
      DRAW=("${C_BOLD}${title}${C_RESET}" "")
      for ((i = 0; i < count; i++)); do
        if (( i == sel )); then
          DRAW+=("  ${C_CYAN}❯${C_RESET} ${C_BOLD}${items[$i]}${C_RESET}")
        else
          DRAW+=("    ${items[$i]}")
        fi
      done
      DRAW+=("" "${C_DIM}$(t menu_hint_single)${C_RESET}")
      draw_screen
      read_key
      case "$KEY" in
        UP) sel=$(((sel - 1 + count) % count)) ;;
        DOWN) sel=$(((sel + 1) % count)) ;;
        ENTER) MENU_RESULT=$sel; DRAWN_LINES=0; return 0 ;;
        ESC|QUIT|EOF) DRAWN_LINES=0; MENU_RESULT=-1; return 0 ;;
      esac
    done
  fi
  printf '%s\n\n' "${C_BOLD}${title}${C_RESET}"
  for ((i = 0; i < count; i++)); do
    printf '  %d) %s\n' "$((i + 1))" "${items[$i]}"
  done
  printf '\n'
  local defnum=$((def + 1))
  while true; do
    printf -- "$(t prompt_choice)" "$count" "$defnum"
    if ! read_answer; then
      MENU_RESULT=-1
      return 0
    fi
    local ans
    ans="$(trim "$ANSWER")"
    if [[ -z "$ans" ]]; then
      MENU_RESULT=$def
      return 0
    fi
    if [[ "$ans" =~ ^[0-9]+$ ]] && ((ans >= 1 && ans <= count)); then
      MENU_RESULT=$((ans - 1))
      return 0
    fi
    say invalid_choice "$ans"
  done
}

# menu_multi <judul> <default csv 1-based> <item>...
menu_multi() {
  local title="$1" default_csv="$2"
  shift 2
  local -a items=("$@")
  local count=${#items[@]}
  MULTI_RESULT=""
  local -a state=()
  local i
  for ((i = 0; i < count; i++)); do
    state[i]=0
  done
  local IFS=','
  local -a defs=()
  read -r -a defs <<< "$default_csv"
  IFS=$' \t\n'
  local d
  for d in "${defs[@]}"; do
    d="$(trim "$d")"
    if [[ "$d" =~ ^[0-9]+$ ]] && ((d >= 1 && d <= count)); then
      state[$((d - 1))]=1
    fi
  done
  MULTI_ERROR=0
  if (( USE_ARROWS )); then
    local sel=0
    while true; do
      DRAW=("${C_BOLD}${title}${C_RESET}" "")
      for ((i = 0; i < count; i++)); do
        local mark="[ ]"
        if (( state[i] == 1 )); then
          mark="[x]"
        fi
        if (( i == sel )); then
          DRAW+=("  ${C_CYAN}❯${C_RESET} ${C_GREEN}${mark}${C_RESET} ${C_BOLD}${items[$i]}${C_RESET}")
        else
          DRAW+=("    ${mark} ${items[$i]}")
        fi
      done
      if (( MULTI_ERROR == 1 )); then
        DRAW+=("" "  ${C_YELLOW}$(t need_one)${C_RESET}")
      fi
      DRAW+=("" "${C_DIM}$(t menu_hint_multi)${C_RESET}")
      draw_screen
      read_key
      case "$KEY" in
        UP) sel=$(((sel - 1 + count) % count)) ;;
        DOWN) sel=$(((sel + 1) % count)) ;;
        SPACE)
          if (( state[sel] == 1 )); then state[sel]=0; else state[sel]=1; fi
          MULTI_ERROR=0
          ;;
        ENTER)
          local chosen=() idx
          for ((idx = 0; idx < count; idx++)); do
            if (( state[idx] == 1 )); then
              chosen+=("$((idx + 1))")
            fi
          done
          if ((${#chosen[@]} == 0)); then
            MULTI_ERROR=1
            continue
          fi
          local out=""
          for idx in "${chosen[@]}"; do
            if [[ -n "$out" ]]; then out+=","; fi
            out+="$idx"
          done
          MULTI_RESULT="$out"
          DRAWN_LINES=0
          return 0
          ;;
        ESC|QUIT|EOF) DRAWN_LINES=0; MULTI_RESULT=""; return 0 ;;
      esac
    done
  fi
  printf '%s\n\n' "${C_BOLD}${title}${C_RESET}"
  for ((i = 0; i < count; i++)); do
    local mark="[ ]"
    if (( state[i] == 1 )); then mark="[x]"; fi
    printf '  %s %d) %s\n' "$mark" "$((i + 1))" "${items[$i]}"
  done
  printf '\n'
  while true; do
    printf -- "$(t prompt_multi)" "$default_csv"
    if ! read_answer; then
      MULTI_RESULT=""
      return 0
    fi
    local ans
    ans="$(trim "$ANSWER")"
    if [[ -z "$ans" ]]; then
      ans="$default_csv"
    fi
    ans="${ans// /,}"
    ans="${ans//;/,}"
    local -a toks=()
    local old_ifs="$IFS"
    IFS=','
    read -r -a toks <<< "$ans"
    IFS="$old_ifs"
    local -a picked=()
    local bad="" tok
    for tok in "${toks[@]}"; do
      tok="$(trim "$tok")"
      [[ -z "$tok" ]] && continue
      if [[ "$tok" =~ ^[0-9]+$ ]] && ((tok >= 1 && tok <= count)); then
        if [[ " ${picked[*]} " != *" $tok "* ]]; then
          picked+=("$tok")
        fi
      else
        bad="$tok"
        break
      fi
    done
    if [[ -n "$bad" ]]; then
      say invalid_choice "$bad"
      continue
    fi
    if ((${#picked[@]} == 0)); then
      say need_one
      continue
    fi
    MULTI_RESULT="$(IFS=','; printf '%s' "${picked[*]}")"
    return 0
  done
}

# confirm <pertanyaan> <default_yes 0|1>
confirm() {
  local question="$1" def_yes="$2"
  if (( USE_ARROWS )); then
    local def=1
    if (( def_yes == 1 )); then def=0; fi
    menu_single "$question" "$def" "$(t yes)" "$(t no)"
    if (( MENU_RESULT == 0 )); then
      return 0
    fi
    return 1
  fi
  local suffix
  while true; do
    if (( def_yes == 1 )); then suffix="$(t prompt_yn_yes)"; else suffix="$(t prompt_yn_no)"; fi
    printf '%s %s ' "$question" "$suffix"
    if ! read_answer; then
      return 1
    fi
    local ans
    ans="$(trim "$ANSWER")"
    ans="${ans,,}"
    if [[ -z "$ans" ]]; then
      if (( def_yes == 1 )); then return 0; else return 1; fi
    fi
    case "$ans" in
      y|ya|yes|1|true) return 0 ;;
      n|no|tidak|0|false) return 1 ;;
      *) printf '%s\n' "$(t yes_no_invalid)" ;;
    esac
  done
}

# ------------------------------------------------------------------ UI umum
print_banner() {
  local inner=40
  local title="  curs · installer · v${APP_VERSION}"
  local pad=$((inner - ${#title}))
  if (( pad < 0 )); then pad=0; fi
  local spaces=""
  printf -v spaces '%*s' "$pad" ''
  local bar=""
  printf -v bar '%*s' "$inner" ''
  bar="${bar// /─}"
  printf '\n%s\n' "${C_CYAN}${C_BOLD}  ╭${bar}╮${C_RESET}"
  printf '%s\n' "${C_CYAN}${C_BOLD}  │${C_RESET}${C_BOLD}${title}${C_RESET}${spaces}${C_CYAN}${C_BOLD}│${C_RESET}"
  printf '%s\n\n' "${C_CYAN}${C_BOLD}  ╰${bar}╯${C_RESET}"
  printf '%s\n' "  ${C_BOLD}$(t banner_tagline)${C_RESET}  ${C_DIM}· $(t banner_sub)${C_RESET}"
  printf '\n'
}

choose_language() {
  if [[ -n "$LANG_FLAG" ]] || (( ASSUME_YES )); then
    return 0
  fi
  local def=0
  if [[ "$LANG_CODE" == "en" ]]; then def=1; fi
  menu_single "$(t lang_title)" "$def" "$(t lang_id)" "$(t lang_en)"
  if (( MENU_RESULT < 0 )); then
    say cancel
    exit 0
  fi
  if (( MENU_RESULT == 1 )); then
    LANG_CODE="en"
  else
    LANG_CODE="id"
  fi
}

check_python_for_install() {
  FAILED_STEP="$(t python_step)"
  if (( PY_OK == 0 )); then
    local found="${PYTHON_VERSION:-$(t log_none)}"
    die "$(printf -- "$(t python_needed)" "$found")"
  fi
}

show_detection() {
  local distro pm
  distro="$(distro_display)"
  if [[ "$PM" == "nix" ]]; then
    pm="$PM_LABEL"
  elif [[ -n "$PM_LABEL" ]]; then
    pm="$PM_LABEL"
  else
    pm="$(t detected_none)"
  fi
  say detected "$distro" "$pm"
  if [[ "$PM" == "nix" ]]; then
    printf '%s\n' "  ${C_YELLOW}$(t nixos_note)${C_RESET}"
  fi
}

write_language_config() {
  local step
  step="$(t lang_write_step)"
  FAILED_STEP="$step"
  journal "menulis config bahasa: $LANG_CODE -> $CONFIG_FILE"
  local cfg_dir
  cfg_dir="$(dirname "$CONFIG_FILE")"
  mkdir -p "$cfg_dir" || die "$(printf -- "$(t err_config)" "$CONFIG_FILE")"
  if ! "$PYTHON_BIN" - "$CONFIG_FILE" "$LANG_CODE" <<'PY'
import json
import os
import sys
import time
from pathlib import Path

path = Path(sys.argv[1])
lang = sys.argv[2]
data = {}
if path.exists():
    try:
        raw = path.read_text(encoding="utf-8")
        loaded = json.loads(raw)
        if isinstance(loaded, dict):
            data = loaded
        else:
            raise ValueError("config is not a JSON object")
    except Exception:
        backup = path.with_name(path.name + ".bak-" + time.strftime("%Y%m%d-%H%M%S"))
        try:
            path.replace(backup)
        except OSError:
            pass
        data = {}
data["language"] = lang
path.parent.mkdir(parents=True, exist_ok=True)
tmp = path.with_name(path.name + ".tmp." + str(os.getpid()))
tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
os.replace(tmp, path)
PY
  then
    die "$(printf -- "$(t err_config)" "$CONFIG_FILE")"
  fi
  say lang_saved "$CONFIG_FILE"
}

# ------------------------------------------------------------------ checksum & unduh
sha256_file() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" 2>/dev/null | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" 2>/dev/null | awk '{print $1}'
  else
    "$PYTHON_BIN" - "$file" <<'PY'
import hashlib, sys
h = hashlib.sha256()
with open(sys.argv[1], "rb") as f:
    for chunk in iter(lambda: f.read(1 << 20), b""):
        h.update(chunk)
print(h.hexdigest())
PY
  fi
}

fetch_url() {
  local url="$1" dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 --connect-timeout 15 "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$dest" "$url"
  else
    return 127
  fi
}

verify_checksum_file() {
  local file="$1" sumfile="$2"
  FAILED_STEP="$(t step_checksum)"
  if [[ ! -f "$sumfile" ]]; then
    die "$(printf -- "$(t checksum_missing)" "$sumfile")"
  fi
  local expected
  expected="$(awk 'NR==1 {print $1}' "$sumfile" 2>/dev/null || true)"
  expected="${expected,,}"
  if [[ ! "$expected" =~ ^[0-9a-f]{64}$ ]]; then
    die "$(printf -- "$(t checksum_invalid)" "$sumfile")"
  fi
  local actual
  if ! actual="$(sha256_file "$file")" || [[ -z "$actual" ]]; then
    die "SHA-256 tool unavailable for $file"
  fi
  actual="${actual,,}"
  if [[ "$actual" != "$expected" ]]; then
    die "$(printf -- "$(t checksum_mismatch)" "$file" "$expected" "$actual")"
  fi
  say checksum_ok "$actual"
  journal "checksum OK: $actual"
}

file_url_for() {
  if (( PY_OK )); then
    "$PYTHON_BIN" -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).resolve().as_uri())' "$1"
  else
    printf 'file://%s' "$1"
  fi
}

# ------------------------------------------------------------------ komponen: curs
install_curs_component() {
  local artifact="" sumfile="" local_mode=0
  FAILED_STEP="$(t step_resolve_curs)"
  local base="${CURS_APP_URL:-${CURS_REPO_URL:-$DEFAULT_APP_URL}}"
  base="${base%/}"

  if [[ "${CURS_FORCE_DOWNLOAD:-0}" != "1" && -n "$SCRIPT_DIR" ]]; then
    local cand
    for cand in "$SCRIPT_DIR/dist/curs" "$SCRIPT_DIR/../dist/curs"; do
      if [[ -f "$cand" ]]; then
        artifact="$cand"
        sumfile="${cand}.sha256"
        local_mode=1
        break
      fi
    done
  fi

  if (( local_mode == 1 )); then
    say using_local "$artifact"
    journal "memakai dist lokal: $artifact"
  else
    if [[ -z "$base" ]]; then
      FAILED_STEP="$(t step_download)"
      die "$(t err_app_url)"
    fi
    FAILED_STEP="$(t step_download)"
    artifact="$WORKDIR/curs"
    sumfile="$WORKDIR/curs.sha256"
    say downloading "$base/dist/curs"
    journal "mengunduh: $base/dist/curs"
    if ! fetch_url "$base/dist/curs" "$artifact"; then
      die "$(printf -- "$(t err_download)" "$base/dist/curs")"
    fi
    say downloading "$base/dist/curs.sha256"
    if ! fetch_url "$base/dist/curs.sha256" "$sumfile"; then
      die "$(printf -- "$(t err_download)" "$base/dist/curs.sha256")"
    fi
  fi

  verify_checksum_file "$artifact" "$sumfile"

  local target=""
  if (( CURS_TARGET_SYSTEM == 1 )); then
    FAILED_STEP="$(t step_install_curs)"
    if [[ -z "$SUDO_BIN" ]]; then
      die "$(printf -- "$(t loc_sudo_missing)")"
    fi
    local cmd_display
    cmd_display="$SUDO_DISPLAY install -m 755 $(printf '%q' "$artifact") $(printf '%q' "$SYSTEM_BIN_FILE")"
    printf '%s\n' "  ${C_DIM}${cmd_display}${C_RESET}"
    journal "menjalankan: $cmd_display"
    if ! "$SUDO_BIN" install -m 755 "$artifact" "$SYSTEM_BIN_FILE"; then
      die "$(printf -- "$(t err_install_curs)" "$SYSTEM_BIN_FILE")"
    fi
    target="$SYSTEM_BIN_FILE"
  else
    FAILED_STEP="$(t step_install_curs)"
    mkdir -p "$LOCAL_BIN_DIR"
    local tmp="$LOCAL_BIN_DIR/.curs.tmp.$$"
    cp -- "$artifact" "$tmp"
    chmod 755 "$tmp"
    mv -f -- "$tmp" "$LOCAL_BIN_FILE"
    target="$LOCAL_BIN_FILE"
  fi

  FAILED_STEP="$(t step_verify_curs)"
  local version_out=""
  if ! version_out="$("$target" --version 2>/dev/null)"; then
    die "$(printf -- "$(t curs_noexec)" "$target")"
  fi
  version_out="$(trim "$version_out")"
  say curs_installed "$target" "$version_out"
  journal "curs terpasang: $target ($version_out)"
  INSTALLED_CURS_PATH="$target"
}

check_path_hint() {
  local dir="$1"
  case ":${PATH:-}:" in
    *":$dir:"*) return 0 ;;
  esac
  printf '\n%s\n' "${C_YELLOW}$(printf -- "$(t path_missing)" "$dir")${C_RESET}"
  say path_hint_bash "$dir"
  say path_hint_fish "$dir"
  say path_hint_now "$dir"
}

# ------------------------------------------------------------------ komponen: win2xcur
install_win2xcur_component() {
  FAILED_STEP="$(t step_win_check)"
  local venv="$VENV_DIR"
  if [[ -x "$venv/bin/win2xcur" ]] && "$venv/bin/python" -c 'import importlib.metadata as m, sys; sys.exit(0 if m.version("win2xcur") == "0.2.1" else 1)' >/dev/null 2>&1; then
    say win_already "$venv/bin/win2xcur"
    journal "win2xcur sudah ada: $venv/bin/win2xcur"
    return 0
  fi

  FAILED_STEP="$(t step_win_meta)"
  say win_installing "$venv"
  journal "memasang win2xcur 0.2.1 ke $venv"
  local json="$WORKDIR/win2xcur.json"
  if ! fetch_url "$WIN2XCUR_JSON_URL" "$json"; then
    die "$(printf -- "$(t err_win_meta)" "$WIN2XCUR_JSON_URL")"
  fi
  local -a meta=()
  local parsed=""
  if ! parsed="$("$PYTHON_BIN" - "$json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    data = json.load(f)
for item in data.get("urls", []):
    name = item.get("filename", "")
    if name.startswith("win2xcur-0.2.1-") and name.endswith(".whl"):
        digest = (item.get("digests") or {}).get("sha256", "")
        if digest:
            print(item.get("url", ""))
            print(digest)
            print(name)
            break
PY
)"; then
    die "$(printf -- "$(t err_win_meta)" "$WIN2XCUR_JSON_URL")"
  fi
  if [[ -n "$parsed" ]]; then
    mapfile -t meta <<< "$parsed"
  fi
  if ((${#meta[@]} < 2)) || [[ -z "${meta[0]:-}" || -z "${meta[1]:-}" ]]; then
    die "$(t win_no_wheel)"
  fi
  local wheel_url="${meta[0]}"
  local wheel_sha="${meta[1],,}"
  local wheel_name="${meta[2]:-win2xcur-${WIN2XCUR_VERSION}-py3-none-any.whl}"
  wheel_name="${wheel_name##*/}"
  wheel_name="${wheel_name//\//_}"

  FAILED_STEP="$(t step_win_download)"
  local wheel_path="$WORKDIR/$wheel_name"
  say downloading "$wheel_url"
  journal "mengunduh wheel: $wheel_url"
  if ! fetch_url "$wheel_url" "$wheel_path"; then
    die "$(printf -- "$(t err_download)" "$wheel_url")"
  fi

  FAILED_STEP="$(t step_win_verify)"
  local actual
  if ! actual="$(sha256_file "$wheel_path")" || [[ -z "$actual" ]]; then
    die "SHA-256 tool unavailable for $wheel_path"
  fi
  actual="${actual,,}"
  if [[ "$actual" != "$wheel_sha" ]]; then
    die "$(printf -- "$(t win_hash)" "$wheel_sha" "$actual")"
  fi
  say win_hash_ok "$actual"
  journal "hash wheel win2xcur OK: $actual"

  FAILED_STEP="$(t step_win_venv)"
  mkdir -p "$(dirname "$venv")"
  if ! "$PYTHON_BIN" -m venv --clear "$venv"; then
    die "$(printf -- "$(t win_venv_fail)" "$venv")"
  fi

  FAILED_STEP="$(t step_win_install)"
  local wheel_uri
  wheel_uri="$(file_url_for "$wheel_path")"
  if ! "$venv/bin/python" -m pip install --quiet --disable-pip-version-check --no-input --require-hashes --no-deps --force-reinstall --no-cache-dir "${wheel_uri}#sha256=${wheel_sha}"; then
    die "$(t win_pip_fail)"
  fi

  if ! "$venv/bin/python" -c 'import numpy, wand' >/dev/null 2>&1; then
    FAILED_STEP="$(t step_win_deps)"
    say win_deps_note
    journal "memasang dependensi numpy dan Wand"
    if ! "$venv/bin/python" -m pip install --quiet --disable-pip-version-check --no-input --no-cache-dir numpy Wand; then
      die "$(t win_deps_fail)"
    fi
  fi

  FAILED_STEP="$(t step_win_check)"
  if [[ ! -x "$venv/bin/win2xcur" ]] || ! "$venv/bin/python" -c 'import importlib.metadata as m, sys; sys.exit(0 if m.version("win2xcur") == "0.2.1" else 1)' >/dev/null 2>&1; then
    die "$(printf -- "$(t win_verify_fail)" "$venv/bin/win2xcur")"
  fi
  say win_done "$venv/bin/win2xcur"
  journal "win2xcur siap: $venv/bin/win2xcur"
}

# ------------------------------------------------------------------ komponen: ImageMagick
set_image_command() {
  IM_CMD=()
  case "$PM" in
    pacman) IM_CMD=(pacman -S --needed imagemagick) ;;
    dnf) IM_CMD=(dnf install -y ImageMagick) ;;
    xbps) IM_CMD=(xbps-install -Sy ImageMagick) ;;
    emerge) IM_CMD=(emerge --noreplace media-gfx/imagemagick) ;;
    apt) IM_CMD=(apt-get install -y imagemagick libmagickwand-dev python3-venv) ;;
    zypper) IM_CMD=(zypper --non-interactive install ImageMagick) ;;
    *) return 1 ;;
  esac
  return 0
}

install_imagemagick_component() {
  FAILED_STEP="$(t step_image_check)"
  if command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1; then
    say image_present
    journal "ImageMagick sudah ada"
    return 0
  fi
  if [[ "$PM" == "nix" ]]; then
    say image_nix
    journal "NixOS: petunjuk ImageMagick dicetak, tidak memasang"
    return 0
  fi
  if [[ -z "$PM" ]] || ! set_image_command; then
    die "$(t image_no_pm)"
  fi
  local cmd_display="$SUDO_DISPLAY ${IM_CMD[*]}"
  if [[ -z "$SUDO_BIN" ]]; then
    die "$(printf -- "$(t image_no_sudo)" "$cmd_display")"
  fi
  if (( ASSUME_YES )); then
    say image_skipped_yes
    journal "ImageMagick dilewati (--yes)"
    return 0
  fi
  say image_cmd_intro "$cmd_display"
  if ! confirm "$(t image_confirm)" 0; then
    say image_skipped
    journal "ImageMagick dilewati oleh pengguna"
    return 0
  fi
  FAILED_STEP="$(t step_image_install)"
  journal "menjalankan: $cmd_display"
  if ! "$SUDO_BIN" "${IM_CMD[@]}"; then
    die "$(printf -- "$(t image_failed)" "$cmd_display")"
  fi
  say image_done
}

# ------------------------------------------------------------------ alur pasang
choose_components() {
  local local_bin_pretty
  local_bin_pretty="$(pretty_path "$LOCAL_BIN_FILE")"
  local curs_item win_item im_item im_desc
  curs_item="$(printf -- "$(t comp_item_fmt)" "$(t comp_curs)" "$(printf -- "$(t comp_curs_desc)" "$local_bin_pretty")")"
  win_item="$(printf -- "$(t comp_item_fmt)" "$(t comp_win)" "$(printf -- "$(t comp_win_desc)" "$(pretty_path "$VENV_DIR")")")"
  if [[ "$PM" == "nix" ]]; then
    im_desc="$(t comp_im_desc_nix)"
  elif [[ -n "$PM_LABEL" ]]; then
    im_desc="$(printf -- "$(t comp_im_desc)" "$PM_LABEL")"
  else
    im_desc="$(t comp_im_desc_nopm)"
  fi
  im_item="$(printf -- "$(t comp_item_fmt)" "$(t comp_im)" "$im_desc")"
  if (( ASSUME_YES )); then
    COMP_CURS=1; COMP_WIN=1; COMP_IM=0
    return 0
  fi
  menu_multi "$(t comp_title)" "1,2" "$curs_item" "$win_item" "$im_item"
  if [[ -z "$MULTI_RESULT" ]]; then
    say cancel
    exit 0
  fi
  COMP_CURS=0; COMP_WIN=0; COMP_IM=0
  local IFS=','
  local -a picks=()
  read -r -a picks <<< "$MULTI_RESULT"
  IFS=$' \t\n'
  local p
  for p in "${picks[@]}"; do
    case "$p" in
      1) COMP_CURS=1 ;;
      2) COMP_WIN=1 ;;
      3) COMP_IM=1 ;;
    esac
  done
  journal "komponen dipilih: curs=$COMP_CURS win2xcur=$COMP_WIN imagemagick=$COMP_IM"
}

choose_curs_location() {
  CURS_TARGET_SYSTEM=0
  if (( ASSUME_YES )); then
    return 0
  fi
  local local_pretty system_pretty
  local_pretty="$(pretty_path "$LOCAL_BIN_FILE")"
  system_pretty="$(pretty_path "$SYSTEM_BIN_FILE")"
  menu_single "$(t loc_title)" 0 \
    "$(printf -- "$(t loc_local)" "$local_pretty")" \
    "$(printf -- "$(t loc_system)" "$system_pretty")"
  if (( MENU_RESULT < 0 )); then
    say cancel
    exit 0
  fi
  if (( MENU_RESULT == 1 )); then
    if [[ -z "$SUDO_BIN" ]]; then
      say loc_sudo_missing
      CURS_TARGET_SYSTEM=0
    else
      CURS_TARGET_SYSTEM=1
    fi
  fi
}

print_summary() {
  printf '\n%s\n' "${C_BOLD}$(t summary_title)${C_RESET}"
  local lang_name="Bahasa Indonesia (id)"
  if [[ "$LANG_CODE" == "en" ]]; then lang_name="English (en)"; fi
  say summary_lang "$lang_name"
  if (( COMP_CURS == 1 )); then
    if (( CURS_TARGET_SYSTEM == 1 )); then
      say summary_curs "$SYSTEM_BIN_FILE"
    else
      say summary_curs "$LOCAL_BIN_FILE"
    fi
  else
    say summary_curs "$(t summary_off)"
  fi
  if (( COMP_WIN == 1 )); then
    say summary_win_on "$VENV_DIR"
  else
    say summary_win "$(t summary_off)"
  fi
  if (( COMP_IM == 1 )); then
    if [[ "$PM" == "nix" ]]; then
      say summary_image_on "$(t summary_nix_hint)"
    elif [[ -n "$PM" ]] && set_image_command; then
      say summary_image_on "$SUDO_DISPLAY ${IM_CMD[*]}"
    else
      say summary_image_on "$(t comp_im_desc_nopm)"
    fi
  else
    say summary_image "$(t summary_off)"
  fi
  if (( COMP_CURS == 1 && CURS_TARGET_SYSTEM == 1 )); then
    say summary_command "$SUDO_DISPLAY install -m 755 <curs> $SYSTEM_BIN_FILE"
  fi
  printf '\n'
}

run_install_flow() {
  if [[ "$FORCE_ACTION" != "uninstall" ]]; then
    if (( ! ASSUME_YES )); then
      local action_items=()
      if [[ -x "$LOCAL_BIN_FILE" || -x "$SYSTEM_BIN_FILE" ]]; then
        action_items+=("$(t action_install_repair)")
      else
        action_items+=("$(t action_install_plain)")
      fi
      action_items+=("$(t action_uninstall)" "$(t action_quit)")
      menu_single "$(t action_title)" 0 "${action_items[@]}"
      if (( MENU_RESULT < 0 )); then
        say cancel
        exit 0
      fi
      if (( MENU_RESULT == 2 )); then
        exit 0
      fi
      if (( MENU_RESULT == 1 )); then
        run_uninstall_flow
        return 0
      fi
    fi
  fi

  check_python_for_install
  journal "mulai: aksi=install lang=$LANG_CODE langkah=$((ASSUME_YES ? 1 : 0))"
  show_detection
  choose_components
  if (( COMP_CURS == 1 )); then
    choose_curs_location
  else
    CURS_TARGET_SYSTEM=0
  fi
  print_summary
  if (( ! ASSUME_YES )); then
    local default_yes=1
    if (( CURS_TARGET_SYSTEM == 1 || COMP_IM == 1 )); then
      default_yes=0
    fi
    if ! confirm "$(t summary_continue)" "$default_yes"; then
      say cancel
      exit 0
    fi
  fi

  INSTALLED_CURS_PATH=""
  write_language_config

  if (( COMP_CURS == 1 )); then
    install_curs_component
    check_path_hint "$(dirname "$INSTALLED_CURS_PATH")"
  else
    say curs_skipped
  fi
  if (( COMP_WIN == 1 )); then
    install_win2xcur_component
  fi
  if (( COMP_IM == 1 )); then
    install_imagemagick_component
  fi

  printf '\n%s\n' "${C_GREEN}${C_BOLD}$(t done_title)${C_RESET}"
  journal "selesai: pemasangan berhasil"
  if (( COMP_CURS == 1 )); then
    say done_run
  fi
  if (( COMP_WIN == 1 )); then
    say done_note_win
  fi
  return 0
}

# ------------------------------------------------------------------ uninstall
is_curs_binary() {
  local file="$1"
  [[ -f "$file" ]] || return 1
  if (( PY_OK )); then
    "$PYTHON_BIN" - "$file" <<'PY' >/dev/null 2>&1
import sys, zipfile
path = sys.argv[1]
try:
    if not zipfile.is_zipfile(path):
        sys.exit(1)
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
    sys.exit(0 if "curs/cli.py" in names else 1)
except Exception:
    sys.exit(1)
PY
    return $?
  fi
  grep -aq 'curs/cli.py' "$file" 2>/dev/null
}

collect_owned_themes() {
  OWNED_THEMES=()
  local base d
  local -a bases=("$DATA_HOME/icons" "$HOME/.icons")
  shopt -s nullglob
  for base in "${bases[@]}"; do
    [[ -d "$base" ]] || continue
    for d in "$base"/*; do
      if [[ -d "$d" && ! -L "$d" ]] && { [[ -e "$d/.curs.json" ]] || [[ -e "$d/.convert-cursor" ]] || [[ -e "$d/.jane-installer" ]]; }; then
        OWNED_THEMES+=("$d")
      fi
    done
  done
  shopt -u nullglob
}

run_uninstall_flow() {
  FAILED_STEP="$(t uninstall_title)"
  printf '\n%s\n' "${C_BOLD}$(t uninstall_title)${C_RESET}"
  if [[ "$PM" == "nix" ]]; then
    say nixos_note
  fi
  journal "mulai: aksi=uninstall"

  local -a local_logs=()
  local f
  local -a log_dirs=("$LOG_DIR_DEFAULT" "$LOG_DIR_FALLBACK")
  shopt -s nullglob
  for f in "$LOG_DIR_DEFAULT"/curs-*.log; do
    local_logs+=("$f")
  done
  for f in "$LOG_DIR_FALLBACK"/curs-*.log; do
    local_logs+=("$f")
  done
  shopt -u nullglob

  local has_any=0
  printf '\n%s\n' "$(t uninstall_plan)"
  if [[ -e "$LOCAL_BIN_FILE" || -L "$LOCAL_BIN_FILE" ]]; then
    say uninstall_item_bin "$LOCAL_BIN_FILE"
    has_any=1
  fi
  if [[ -e "$SYSTEM_BIN_FILE" || -L "$SYSTEM_BIN_FILE" ]]; then
    say uninstall_item_bin "$SYSTEM_BIN_FILE"
    has_any=1
  fi
  if [[ -e "$VENV_DIR" ]]; then
    say uninstall_item_venv "$VENV_DIR"
    has_any=1
  fi
  if (( has_any == 0 )); then
    say uninstall_none
  fi
  say uninstall_will_ask

  if (( ASSUME_YES )); then
    : # mode non-interaktif: lanjut copot binary + venv
  else
    if ! confirm "$(t uninstall_confirm)" 0; then
      say cancel
      exit 0
    fi
  fi

  # --- binary user
  FAILED_STEP="$(t step_uninstall_bin)"
  if [[ -e "$LOCAL_BIN_FILE" || -L "$LOCAL_BIN_FILE" ]]; then
    if is_curs_binary "$LOCAL_BIN_FILE"; then
      rm -f -- "$LOCAL_BIN_FILE" || die "$(printf -- "$(t err_remove)" "$LOCAL_BIN_FILE")"
      say uninstall_removed "$LOCAL_BIN_FILE"
      journal "dihapus: $LOCAL_BIN_FILE"
    else
      say uninstall_not_ours "$LOCAL_BIN_FILE"
    fi
  else
    say uninstall_missing "$LOCAL_BIN_FILE"
  fi

  # --- binary sistem (butuh sudo; hanya atas permintaan eksplisit)
  if [[ -e "$SYSTEM_BIN_FILE" || -L "$SYSTEM_BIN_FILE" ]]; then
    if is_curs_binary "$SYSTEM_BIN_FILE"; then
      if (( ASSUME_YES )); then
        say uninstall_system_skipped_yes "$SYSTEM_BIN_FILE"
      else
        local cmd_display=""
        cmd_display="$SUDO_DISPLAY rm -f -- $(printf '%q' "$SYSTEM_BIN_FILE")"
        if [[ -n "$SUDO_BIN" ]] && confirm "$(printf -- "$(t uninstall_system_confirm)" "$SYSTEM_BIN_FILE" "$cmd_display")" 0; then
          FAILED_STEP="$(t step_uninstall_bin)"
          journal "menjalankan: $cmd_display"
          if ! "$SUDO_BIN" rm -f -- "$SYSTEM_BIN_FILE"; then
            die "$(printf -- "$(t err_command)" "$cmd_display")"
          fi
          say uninstall_removed "$SYSTEM_BIN_FILE"
        else
          say uninstall_kept "$SYSTEM_BIN_FILE"
        fi
      fi
    else
      say uninstall_not_ours "$SYSTEM_BIN_FILE"
    fi
  fi

  # --- venv
  FAILED_STEP="$(t step_uninstall_venv)"
  if [[ -e "$VENV_DIR" ]]; then
    rm -rf -- "$VENV_DIR" || die "$(printf -- "$(t err_remove)" "$VENV_DIR")"
    say uninstall_removed "$VENV_DIR"
    journal "dihapus: $VENV_DIR"
    rmdir -- "$(dirname "$VENV_DIR")" 2>/dev/null || true
  else
    say uninstall_missing "$VENV_DIR"
  fi

  # --- state (default: tidak dihapus)
  local state_dir="$STATE_HOME/curs"
  if [[ -e "$state_dir" ]]; then
    if (( ASSUME_YES )); then
      say uninstall_kept "$state_dir"
    elif confirm "$(printf -- "$(t uninstall_state_confirm)" "$state_dir")" 0; then
      FAILED_STEP="$(t step_uninstall_state)"
      rm -rf -- "$state_dir" || die "$(printf -- "$(t err_remove)" "$state_dir")"
      say uninstall_removed "$state_dir"
      journal "dihapus: $state_dir"
    else
      say uninstall_kept "$state_dir"
    fi
  else
    say uninstall_missing "$state_dir"
  fi

  # --- log (default: tidak dihapus)
  local ldir
  for ldir in "${log_dirs[@]}"; do
    local -a dir_logs=()
    for f in "$ldir"/curs-*.log; do
      [[ -f "$f" ]] && dir_logs+=("$f")
    done
    ((${#dir_logs[@]} > 0)) || continue
    local log_desc="${#dir_logs[@]} log: $ldir"
    if (( ASSUME_YES )); then
      say uninstall_kept "$log_desc"
    elif confirm "$(printf -- "$(t uninstall_logs_confirm)" "${#dir_logs[@]}" "$ldir")" 0; then
      FAILED_STEP="$(t step_uninstall_logs)"
      local lf
      for lf in "${dir_logs[@]}"; do
        rm -f -- "$lf" || die "$(printf -- "$(t err_remove)" "$lf")"
      done
      say uninstall_removed "$log_desc"
      journal "dihapus: ${#dir_logs[@]} log di $ldir"
    else
      say uninstall_kept "$log_desc"
    fi
  done

  # --- tema cursor milik curs (default: tidak dihapus; tema lain tidak pernah disentuh)
  collect_owned_themes
  if ((${#OWNED_THEMES[@]} > 0)); then
    printf '\n%s\n' "$(t uninstall_themes_list)"
    local td
    for td in "${OWNED_THEMES[@]}"; do
      printf '  - %s\n' "$td"
    done
    if (( ASSUME_YES )); then
      say uninstall_kept "${#OWNED_THEMES[@]} tema cursor"
    elif confirm "$(t uninstall_themes_confirm)" 0; then
      FAILED_STEP="$(t step_uninstall_themes)"
      for td in "${OWNED_THEMES[@]}"; do
        # Pastikan ulang penanda kepemilikan sebelum menghapus.
        if [[ -e "$td/.curs.json" || -e "$td/.convert-cursor" || -e "$td/.jane-installer" ]]; then
          rm -rf -- "$td" || die "$(printf -- "$(t err_remove)" "$td")"
          say uninstall_removed "$td"
          journal "dihapus (tema milik curs): $td"
        fi
      done
    else
      say uninstall_kept "${#OWNED_THEMES[@]} tema cursor"
    fi
  fi

  say uninstall_config_kept "$CONFIG_FILE"
  printf '\n%s\n' "${C_GREEN}${C_BOLD}$(t uninstall_done)${C_RESET}"
  journal "selesai: uninstall"
  return 0
}

# ------------------------------------------------------------------ main
prescan_language() {
  local a prev="" val=""
  for a in "$@"; do
    if [[ "$prev" == "--lang" ]]; then
      val="$a"
      break
    fi
    case "$a" in
      --lang=*)
        val="${a#*=}"
        break
        ;;
    esac
    prev="$a"
  done
  if [[ -z "$val" && -n "${CURS_LANG:-}" ]]; then
    val="$CURS_LANG"
  fi
  if [[ -n "$val" ]]; then
    local norm=""
    if norm="$(normalize_lang "$val")"; then
      LANG_CODE="$norm"
    fi
  fi
}

main() {
  prescan_language "$@"
  parse_args "$@"
  setup_paths
  detect_python
  init_language_early

  if (( SHOW_HELP == 1 )); then
    printf -- "$(t help_text)" "$DEFAULT_APP_URL" "$DEFAULT_INSTALLER_URL"
    return 0
  fi
  if (( SHOW_VERSION == 1 )); then
    printf '%s %s %s\n' "$APP_NAME" "$INSTALLER_LABEL" "$APP_VERSION"
    return 0
  fi

  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    printf '%s: %s\n' "$APP_NAME" "$(t root_refused)" >&2
    return 2
  fi

  if [[ -n "$LANG_FLAG" ]]; then
    if ! LANG_CODE="$(normalize_lang "$LANG_FLAG")"; then
      LANG_CODE="id"
      usage_error "$(printf -- "$(t err_bad_lang)" "$LANG_FLAG")"
    fi
  fi

  setup_script_dir
  setup_input
  detect_distro
  resolve_sudo
  detect_python

  trap on_exit_cleanup EXIT
  trap 'on_err "$?" "$LINENO" "$BASH_COMMAND"' ERR
  trap on_interrupt INT TERM
  WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/curs-install.XXXXXX")"

  # Muat ulang bahasa dari config bila belum ditentukan flag/env.
  if [[ -z "$LANG_FLAG" && -z "${CURS_LANG:-}" ]]; then
    local saved=""
    if saved="$(read_config_language 2>/dev/null)"; then
      LANG_CODE="$saved"
    fi
  fi

  print_banner
  choose_language
  journal "bahasa: $LANG_CODE"

  if [[ "$FORCE_ACTION" == "uninstall" ]]; then
    run_uninstall_flow
    return 0
  fi
  run_install_flow
  return 0
}

main "$@"
