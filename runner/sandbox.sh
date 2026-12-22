#!/usr/bin/env bash
# Lightweight sandbox (bubblewrap): host /usr read-only, /work = the run's work
# dir (only writable path), private /tmp + HOME, own PID namespace, no /home,
# no other runs visible. Host tools (blender, chrome, ffmpeg, rsvg) are reused
# — zero images to build. Needs the apparmor profile from README once.
#   ./sandbox.sh <workdir> -- <cmd...>
# The mayfly bridge runs bash in its default cwd $TMPDIR/todoforai, not --path
# (see pelican/RESULTS.md) → bind the work dir there too, so both paths are one dir.
# Own network namespace via pasta: localhost is private to the run, outbound internet
# works. Host services stay reachable on the host's non-loopback IPs.
# NOT isolated: the API key is readable via /proc inside — use dedicated bench keys only.
# Env passed through: TODOFORAI_API_TOKEN, TODOFORAI_API_URL, TFA_PROMPT, TFA_MODEL, TFA_AGENT, TFA_PROJECT.
set -euo pipefail; cd "$(dirname "$0")"
W=$(readlink -f "$1"); shift; [ "${1:-}" = -- ] && shift
DIST=$(readlink -f ../terminal-bench/todoforai_tbench/dist)
binds=(); for p in /snap /opt/google /etc/alternatives; do [ -e "$p" ] && binds+=(--ro-bind "$p" "$p"); done
# Snap wrappers need cgroups/snapd (fail in bwrap) → call the real binaries.
# (order matters: these come after --dev /dev / --tmpfs /run; resolv.conf → /run/systemd/resolve.)
# GPU passthrough (EEVEE/Cycles/WebGL): DRM render nodes + NVIDIA device nodes.
for g in /dev/dri /dev/nvidia*; do [ -e "$g" ] && binds+=(--dev-bind "$g" "$g"); done
# /vendor: pinned three.js for threejs-* tasks (vendor.sh), read-only, same for every model.
# bun: modern JS runtime/bundler (host node is 18).
[ -x /snap/blender/current/blender ] && binds+=(--symlink /snap/blender/current/blender /tbin/blender)
# Host's current bridge over dist's: the agent's `read` needs read_file_b64 (bridge ≥ v1.5.x,
# 10-07); an older one returns "unknown function" → models can't see their screenshots. Fail hard.
BR=; for b in $(type -ap todoforai-bridge) "$HOME/.local/bin/todoforai-bridge"; do
  b=$(readlink -f "$b"); [ -x "$b" ] && grep -q read_file_b64 "$b" && { BR=$b; break; }; done
[ -n "$BR" ] || { echo "sandbox: no todoforai-bridge with read_file_b64 (image read) — update the bridge" >&2; exit 3; }
binds+=(--ro-bind "$BR" /tbin/todoforai-bridge)
BUN=$(command -v bun || true); [ -n "$BUN" ] && binds+=(--ro-bind "$(readlink -f "$BUN")" /tbin/bun --symlink bun /tbin/bunx)
command -v pasta >/dev/null || { echo "sandbox: pasta missing — sudo apt install passt" >&2; exit 3; }
# none = no port forwarding either way; --no-map-gw = the gateway IP is not host loopback.
# pasta maps us to root → bwrap maps back to the caller's uid. The sh is PID 1 of pasta's
# PID namespace; as PID 1 bwrap itself would ignore the SIGTERM of run.sh's watchdog. pdeathsig: no orphans if pasta dies.
exec pasta --quiet --ipv4-only --config-net --no-map-gw -t none -u none -T none -U none -- \
  setpriv --pdeathsig KILL sh -c '"$@"; exit $?' sh bwrap --unshare-user --uid "$(id -u)" --gid "$(id -g)" --ro-bind /usr /usr --ro-bind /etc /etc \
  --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin \
  --proc /proc --dev /dev --tmpfs /tmp --tmpfs /run --tmpfs /var --tmpfs /home \
  "${binds[@]}" --ro-bind-try /run/systemd/resolve /run/systemd/resolve --ro-bind-try /mnt/wsl /mnt/wsl \
  --dir /tmp/home --dir /tbin --bind "$W" /work --bind "$W" /tmp/todoforai --ro-bind "$DIST" /tfa --ro-bind "$PWD/rec" /rec --ro-bind-try "$PWD/vendor" /vendor --chdir /work \
  --unshare-pid --unshare-uts --unshare-ipc --die-with-parent --new-session \
  --clearenv --setenv HOME /tmp/home --setenv USER bench --setenv TERM xterm \
  --setenv PATH /tbin:/tfa:/usr/local/bin:/usr/bin:/bin \
  --setenv TODOFORAI_API_TOKEN "${TODOFORAI_API_TOKEN:-}" --setenv TODOFORAI_API_URL "${TODOFORAI_API_URL:-}" \
  --setenv TFA_PROMPT "${TFA_PROMPT:-}" --setenv TFA_MODEL "${TFA_MODEL:-}" --setenv TFA_AGENT "${TFA_AGENT:-}" --setenv TFA_PROJECT "${TFA_PROJECT:-}" \
  -- "$@"
