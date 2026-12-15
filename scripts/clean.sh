#!/usr/bin/env bash
set -euo pipefail

keep=3
# A long-running system can outlive both the age and generation limits.
if [[ -e /run/booted-system ]]; then
    rank=0
    while read -r generation; do
        rank=$((rank + 1))
        if [[ "$generation" -ef /run/booted-system ]]; then
            if ((rank > keep)); then keep=$rank; fi
            break
        fi
    done < <(printf '%s\n' /nix/var/nix/profiles/system-*-link | sort -Vr)
fi

exec nh clean all --keep "$keep" --keep-since 14d --no-gcroots --no-direnv "$@"
