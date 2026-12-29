#!/bin/bash
# Print a checksum of what build/dosbox-x is made from: upstream.txt's commits, the files' sizes and times, and patches/.
set -euo pipefail
cd "$(dirname "$0")/.."
{
    cat upstream.txt patches/*.patch scripts/prepare.sh
    find upstream/dosbox-x upstream/fluidsynth upstream/pogue-overlay -type f -printf '%P %s %T@\n' | LC_ALL=C sort
} | sha256sum | cut -d' ' -f1
