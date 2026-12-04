#!/usr/bin/env bash
# lib/packages.sh - abstraksi manajer paket (apt/dnf/yum/pacman/zypper).
# shellcheck shell=bash

pkg_update() {
  case "$PKG_MANAGER" in
    apt)    run $SUDO apt-get update -qq ;;
    dnf)    run $SUDO dnf -y check-update || true ;;
    yum)    run $SUDO yum -y check-update || true ;;
    pacman) run $SUDO pacman -Sy --noconfirm ;;
    zypper) run $SUDO zypper --non-interactive refresh ;;
    *) die "pkg_update: manajer paket '$PKG_MANAGER' tak dikenal." ;;
  esac
}

pkg_upgrade() {
  case "$PKG_MANAGER" in
    apt)    run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get -y upgrade ;;
    dnf)    run $SUDO dnf -y upgrade ;;
    yum)    run $SUDO yum -y update ;;
    pacman) run $SUDO pacman -Su --noconfirm ;;
    zypper) run $SUDO zypper --non-interactive update ;;
    *) die "pkg_upgrade: manajer paket '$PKG_MANAGER' tak dikenal." ;;
  esac
}

pkg_install() {
  [[ $# -eq 0 ]] && return 0
  case "$PKG_MANAGER" in
    apt)    run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@" ;;
    dnf)    run $SUDO dnf install -y "$@" ;;
    yum)    run $SUDO yum install -y "$@" ;;
    pacman) run $SUDO pacman -Syu --noconfirm --needed "$@" ;;
    zypper) run $SUDO zypper --non-interactive install "$@" ;;
    *) die "pkg_install: manajer paket '$PKG_MANAGER' tak dikenal." ;;
  esac
}

# pkg_available <nama> - cek paket ada di repo (best effort).
pkg_available() {
  local p="$1"
  case "$PKG_MANAGER" in
    apt)    apt-cache show "$p" >/dev/null 2>&1 ;;
    dnf|yum) $PKG_MANAGER list available "$p" >/dev/null 2>&1 || $PKG_MANAGER info "$p" >/dev/null 2>&1 ;;
    pacman) pacman -Si "$p" >/dev/null 2>&1 ;;
    zypper) zypper --non-interactive info "$p" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

# Paket dasar yang selalu dibutuhkan server.
BASE_PACKAGES=(
  curl wget ca-certificates gnupg git jq openssl rsync sudo
)

install_base_packages() {
  info "Memasang paket dasar..."
  pkg_install "${BASE_PACKAGES[@]}"
}
