#!/bin/bash
set -euo pipefail
umask 077

device=${1:-booted}
app=${DSH_SIMULATOR_BUNDLE_ID:-local.recovery.ComposerToolbar}
profile="${DSH_HOME:-$HOME/.dsh}/profiles/desktop/cordis.patch.yml"

xcrun simctl get_app_container "$device" "$app" >/dev/null
services=$(xcrun simctl spawn "$device" launchctl list)
if awk -v app="$app" '$1 ~ /^[0-9]+$/ && index($3, "UIKitApplication:" app "[") == 1 { found = 1 } END { exit !found }' <<<"$services"; then
    echo 'Close DSH Remote in the simulator before connecting.' >&2
    exit 1
fi

scratch=$(mktemp -d /tmp/dsh-desktop-simulator.XXXXXXXX)
cleanup() {
    if [[ -f "$scratch/armed" ]]; then
        if cmp -s "$profile" "$scratch/patched.yml"; then
            mv -f "$scratch/original.yml" "$profile"
        else
            echo "Desktop profile changed during login. Backup: $scratch/original.yml" >&2
        fi
    fi
    if [[ -f "$scratch/launch-url" ]]; then
        unlink "$scratch/launch-url"
    fi
    if [[ ! -f "$scratch/original.yml" ]]; then
        unlink "$scratch/patched.yml"
        unlink "$scratch/login.mjs"
        unlink "$scratch/armed"
        rmdir "$scratch"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

cp -p "$profile" "$scratch/original.yml"
cp -p "$profile" "$scratch/patched.yml"
cat >"$scratch/login.mjs" <<'EOF'
import { writeFileSync } from 'node:fs'

export const inject = ['connection', 'webServer']

export function apply(ctx) {
    const origin = `${ctx.webServer.protocol}//127.0.0.1:${ctx.webServer.port}`
    writeFileSync(new URL('./launch-url', import.meta.url), ctx.connection.authenticatedUrl(origin), { mode: 0o600 })
}
EOF
printf '\n- insert:\n    - id: sloplang-desktop-simulator-login\n      name: "%s/login.mjs"\n' "$scratch" >>"$scratch/patched.yml"
if ! cmp -s "$profile" "$scratch/original.yml"; then
    echo 'Desktop profile changed before login. Try again.' >&2
    exit 1
fi
touch "$scratch/armed"
cat "$scratch/patched.yml" >"$profile"

for ((attempt = 0; attempt < 15; attempt++)); do
    if [[ -s "$scratch/launch-url" ]]; then
        SIMCTL_CHILD_DSH_LOGIN_URL="$(cat "$scratch/launch-url")" xcrun simctl launch "$device" "$app"
        exit
    fi
    sleep 1
done

echo 'The running DSH Desktop profile did not issue a simulator login URL.' >&2
exit 1
