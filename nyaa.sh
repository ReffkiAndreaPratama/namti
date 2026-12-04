#!/usr/bin/env bash
# nyaa.sh - alias ramah: sama seperti ./bootstrap.sh
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/bootstrap.sh" "$@"
