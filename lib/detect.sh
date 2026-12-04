#!/usr/bin/env bash
# lib/detect.sh - deteksi OS dan manajer paket.
# shellcheck shell=bash

# Diisi oleh detect_os().
OS_ID="unknown"
OS_ID_LIKE=""
OS_VERSION=""
OS_CODENAME=""
ARCH="$(uname -m)"
PKG_MANAGER=""

detect_os() {
  if [[ ! -r /etc/os-release ]]; then
    die "tidak bisa membaca /etc/os-release (bukan Linux atau terlalu lama?)."
  fi

  local ID ID_LIKE VERSION_ID VERSION_CODENAME
  # shellcheck disable=SC1091
  . /etc/os-release

  OS_ID="${ID:-unknown}"
  OS_ID_LIKE="${ID_LIKE:-}"
  OS_VERSION="${VERSION_ID:-}"
  OS_CODENAME="${VERSION_CODENAME:-${UBUNTU_CODENAME:-}}"
  ARCH="$(uname -m)"

  case "$OS_ID" in
    debian|ubuntu|linuxmint|pop|raspbian|kali)
      PKG_MANAGER="apt" ;;
    fedora|rhel|centos|rocky|almalinux|ol|amzn)
      if have dnf; then PKG_MANAGER="dnf"; else PKG_MANAGER="yum"; fi ;;
    arch|manjaro|endeavouros|artix)
      PKG_MANAGER="pacman" ;;
    opensuse-leap|opensuse-tumbleweed|opensuse*|sles)
      PKG_MANAGER="zypper" ;;
    *)
      # fallback berdasarkan binary yang ada
      if have apt-get;      then PKG_MANAGER="apt"
      elif have dnf;        then PKG_MANAGER="dnf"
      elif have yum;        then PKG_MANAGER="yum"
      elif have pacman;     then PKG_MANAGER="pacman"
      elif have zypper;     then PKG_MANAGER="zypper"
      else die "manajer paket tidak dikenali untuk OS '$OS_ID'."; fi ;;
  esac
}

# arsitektur untuk unduhan (x86_64/aarch64/armv7l/...).
arch_label() {
  case "$ARCH" in
    x86_64|amd64) echo "amd64" ;;
    aarch64|arm64) echo "arm64" ;;
    armv7l|armhf) echo "armv7" ;;
    *) echo "$ARCH" ;;
  esac
}
