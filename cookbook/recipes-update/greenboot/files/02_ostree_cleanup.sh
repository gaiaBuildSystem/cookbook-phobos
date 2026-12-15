#!/bin/bash

# mars deploy does not delete the dropped deployment nor prune the ostree
# repo, so the deploy is faster. It leaves this marker and the work is done
# here, after the new deployment booted fine. In the background, so the
# green state is not delayed.

MARKER=/var/lib/mars/cleanup-pending

[ -e "$MARKER" ] || exit 0

OSTREE=$(command -v ostree) || exit 0
CMD="$OSTREE admin cleanup && rm -f $MARKER"

if command -v systemd-run >/dev/null 2>&1; then
    systemd-run --no-block --collect \
        --unit=mars-ostree-cleanup \
        --description="ostree cleanup after mars deploy" \
        /bin/sh -c "$CMD"
else
    nohup /bin/sh -c "$CMD" >/dev/null 2>&1 &
fi

exit 0
