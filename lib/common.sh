#!/usr/bin/env bash
# lib/common.sh - fungsi bersama untuk seluruh skrip siap-server.
# shellcheck shell=bash

# ---------------------------------------------------------------------------
# Warna (hanya aktif kalau output ke terminal)
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_RED=$'\033[0;31m'
  C_GRN=$'\033[0;32m'
  C_YEL=$'\033[0;33m'
  C_BLU=$'\033[0;34m'
  C_BOLD=$'\033[1m'
  C_RST=$'\033[0m'
else
  C_RED='' C_GRN='' C_YEL='' C_BLU='' C_BOLD='' C_RST=''
fi

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
log()  { printf '%s\n' "$*"; }
info() { printf '%s==>%s %s\n' "$C_BLU" "$C_RST" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_GRN" "$C_RST" "$*"; }
warn() { printf '%s warn%s %s\n' "$C_YEL" "$C_RST" "$*" >&2; }
err()  { printf '%sfail%s %s\n' "$C_RED" "$C_RST" "$*" >&2; }
die()  { err "$*"; exit 1; }

# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------
have() { command -v "$1" >/dev/null 2>&1; }

is_root() { [[ "${EUID:-$(id -u)}" -eq 0 ]]; }

# SUDO diisi kosong kalau root, 'sudo' kalau bukan.
SUDO=""
require_root_or_sudo() {
  if is_root; then
    SUDO=""
    return 0
  fi
  if have sudo; then
    SUDO="sudo"
    return 0
  fi
  die "jalankan sebagai root, atau pasang 'sudo' dan pakai user dengan hak sudo."
}

# Mode global (bisa di-set dari argumen bootstrap).
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
NONINTERACTIVE="${NONINTERACTIVE:-0}"

# run <cmd...> - eksekusi, atau cetak kalau dry-run.
run() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s' "$C_YEL" "$C_RST"
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

# run_sh "<string shell>" - eksekusi via bash -c (untuk pipeline).
run_sh() {
  local cmd="$1"
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s[dry-run]%s %s\n' "$C_YEL" "$C_RST" "$cmd"
    return 0
  fi
  bash -c "$cmd"
}

# confirm "<pertanyaan>" - kembali 0 kalau ya.
confirm() {
  local prompt="${1:-Lanjutkan?}"
  [[ "$ASSUME_YES" == 1 ]] && return 0
  [[ "$NONINTERACTIVE" == 1 ]] && return 1
  local reply
  read -r -p "$prompt [y/N] " reply || true
  [[ "$reply" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# gen_secret [bytes] - string hex acak (default 32 byte -> 64 hex).
gen_secret() {
  local n="${1:-32}"
  if have openssl; then
    openssl rand -hex "$n"
  elif [[ -r /dev/urandom ]]; then
    od -An -N"$n" -tx1 /dev/urandom | tr -d ' \n'
  else
    die "tidak bisa membuat secret acak (openssl/ /dev/urandom tidak ada)."
  fi
}

# need_cmd <cmd...> - pastikan perintah ada.
need_cmd() {
  local c
  for c in "$@"; do
    have "$c" || die "perintah '$c' tidak ditemukan."
  done
}

# read_kv_file <file> - echo nilai untuk key (pakai: val=$(read_kv KEY file)).
kv_get() {
  local key="$1" file="$2"
  [[ -f "$file" ]] || return 1
  # ambil baris KEY=..., buang kutip, trim
  sed -n "s/^${key}=//p" "$file" | head -n1 | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}
