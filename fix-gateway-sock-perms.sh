#!/bin/sh
# Docker Desktop's macOS bind mount creates the gateway's control socket as 0755,
# and chmod on it from inside the container fails (EINVAL), so the gateway can't
# fix its own socket. The dashboard TUI refuses any mode other than 0600 and
# reconnects forever. Fix the mode from the host side.
# Run by the com.dhoman.hermes-gateway-sock-perms LaunchAgent whenever ~/.hermes changes.
sock="${HERMES_HOME:-$HOME/.hermes}/gateway.sock"
[ -S "$sock" ] || exit 0
[ "$(stat -f %Lp "$sock")" = 600 ] || chmod 600 "$sock"
