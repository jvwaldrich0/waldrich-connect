#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs a command next to the real daemon of KDE Connect and made-up devices, in a network, a home and a
# session bus of their own: it can't reach your network, your devices or your settings.
# usage: lab.sh COMMAND [ARG…]      in the command, $LAB is the folder with phone/received.log and phone/send
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [[ -z ${INSIDE:-} ]]; then
    export LAB=${LAB:-$(mktemp -d /tmp/waldrich-lab.XXXXXX)} HOST_CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
    export PYTHON=${PYTHON:-$(python3 -c 'import sys; print(sys.executable)')}
    export HOME=$LAB/home XDG_CONFIG_HOME=$LAB/home/.config XDG_DATA_HOME=$LAB/home/.local/share XDG_CACHE_HOME=$LAB/home/.cache XDG_RUNTIME_DIR=$LAB/run
    mkdir -p "$XDG_CONFIG_HOME/kdeconnect" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_RUNTIME_DIR" "$HOME/Downloads" "$LAB"/{phone,tablet,laptop}; chmod 700 "$XDG_RUNTIME_DIR"
    # a bus that starts nothing by itself
    cat > "$LAB/bus.conf" <<END
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:dir=$LAB/run</listen>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
END
    INSIDE=1 exec unshare --user --map-current-user --net --pid --fork --kill-child --mount-proc --keep-caps -- dbus-run-session --config-file="$LAB/bus.conf" -- "$0" "$@"
fi
ip link set lo up
ip link add lab type dummy && for n in 1 2 3 4; do ip addr add 10.9.0.$n/24 dev lab; done && ip link set lab up
[[ -z ${COLORS:-} ]] || cat "$COLORS" > "$XDG_CONFIG_HOME/kdeglobals"
[[ -f $XDG_CONFIG_HOME/kdeconnect/config ]] || printf '[General]\nname=desk\n' > "$XDG_CONFIG_HOME/kdeconnect/config"
QT_QPA_PLATFORM=${DAEMON_PLATFORM:-offscreen} kdeconnectd > "$LAB/daemon.log" 2>&1 &
call() { gdbus call --session --dest org.kde.kdeconnect --object-path "$1" --method "${@:2}"; }
for _ in {1..60}; do self=$(call /modules/kdeconnect org.kde.kdeconnect.daemon.selfId 2> /dev/null | tr -d "(',)") && [[ -n $self ]] && break; sleep 0.1; done
for device in phone tablet laptop; do echo "$self" > "$LAB/$device/computer"; done
sleep 0.6 # the daemon refuses who comes twice in half a second
start() { "$PYTHON" "$here/phone.py" 10.9.0.1 --dir "$LAB/$1" --from "$2" "${@:3}" > "$LAB/$1/out.log" 2>&1 & }
[[ -n ${ALONE:-} ]] || start phone 10.9.0.2 ${ART:+--art "$ART"}
[[ -z ${MORE:-} ]] || { start tablet 10.9.0.3 --name "Galaxy Tab" --type tablet; start laptop 10.9.0.4 --name "studio" --type laptop; }
until_() { for _ in {1..80}; do "$@" > /dev/null 2>&1 && return; sleep 0.05; done; echo "waited too long: $*" >&2; exit 1; }
[[ -n ${ALONE:-} ]] || until_ grep -q identity "$LAB/phone/received.log"
if [[ -z ${ALONE:-} ]]; then # who the numbers of the messages are
    people=$XDG_DATA_HOME/kpeoplevcard/kdeconnect-$(cat "$LAB/phone/id"); mkdir -p "$people"
    card() { printf 'BEGIN:VCARD\nVERSION:2.1\nFN:%s\nTEL;CELL:%s\nEND:VCARD\n' "$2" "$3" > "$people/$1.vcf"; }
    card 1 "Marco Rossi" "+1 555-0142"; card 2 "Lena Fischer" +15550177; card 3 "Tom Baker" +15550188
fi
if [[ -n ${PAIRED:-} && ! -f $LAB/phone/paired ]]; then
    device=/modules/kdeconnect/devices/$(cat "$LAB/phone/id")
    until_ call "$device" org.kde.kdeconnect.device.requestPairing
    until_ test -f "$LAB/phone/paired"
fi
export QT_QPA_PLATFORM=${QT_QPA_PLATFORM:-xcb}
"$@"
