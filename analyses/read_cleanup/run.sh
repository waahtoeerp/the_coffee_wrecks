#!/bin/bash
# Read cleanup for new or existing samples. Run from the login node.
#
# Usage:
#   ./run.sh <SAMPLE> [<SAMPLE> ...]   submit one cleanup job per sample
#   ./run.sh status                    show which samples are cleaned, and read counts
#   ./run.sh --dry-run <SAMPLE> ...    check the input files, submit nothing

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../../pipeline/config.sh"
source "$HERE/../../pipeline/lib.sh"
source "$HERE/config.sh"

if [ "${1:-}" = "status" ]; then
    printf '%-16s %-8s %s\n' SAMPLE CLEAN READS
    while read -r s; do
        f="$OUTPUTS/$ANALYSIS/$s/clean.fq.gz"
        if [ -s "$f" ]; then
            printf '%-16s %-8s %s\n' "$s" yes "$(zcat "$f" | awk 'END{print NR/4}')"
        else
            printf '%-16s %-8s %s\n' "$s" no -
        fi
    done < <(sample_ids)
    exit 0
fi

dry=0
if [ "${1:-}" = "--dry-run" ]; then dry=1; shift; fi

[ "$#" -ge 1 ] || { echo "Usage: $0 [--dry-run] <SAMPLE> [<SAMPLE> ...]" >&2; exit 1; }

for s in "$@"; do
    if ! sample_ids | grep -qx "$s"; then
        echo "FAIL: $s is not in samples.tsv" >&2
        exit 1
    fi
    read -r R1 R2 <<< "$(sample_reads "$s")"
    for f in "$BASE/$R1" "$BASE/$R2"; do
        [ -s "$f" ] || { echo "FAIL: missing $f" >&2; exit 1; }
    done
    if [ "$dry" -eq 1 ]; then
        echo "Would clean $s from $R1 and $R2"
    else
        echo "Submitting cleanup for $s: $(sbatch --parsable --job-name="cleanup_$s" "$HERE/cleanup_sample.sh" "$s")"
    fi
done
