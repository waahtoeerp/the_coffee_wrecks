#!/bin/bash
# DIAMOND classification of cleaned reads against Swiss-Prot. Run from the login node.
#
# Usage:
#   ./run.sh build                            build the Swiss-Prot database (once)
#   ./run.sh test <SAMPLE> [N_READS]          timing test on the first N reads (default 100000)
#   ./run.sh <SAMPLE> [<SAMPLE> ...]          full classification, one job per sample
#   ./run.sh tree                             build the taxonomy tree from all classifications
#   ./run.sh status                           show which samples have results

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/../../pipeline/config.sh"
source "$HERE/../../pipeline/lib.sh"
source "$HERE/config.sh"

case "${1:-}" in
    build)
        sbatch "$HERE/build_db.sh"
        ;;
    test)
        [ "$#" -eq 2 ] || [ "$#" -eq 3 ] || { echo "Usage: $0 test <SAMPLE> [N_READS]" >&2; exit 1; }
        sbatch --job-name="diamond_test_$2" --time=04:00:00 \
            --export=ALL,N_READS=${3:-100000} "$HERE/classify_sample.sh" "$2"
        ;;
    tree)
        sbatch "$HERE/build_tree.sh"
        ;;
    status)
        printf '%-16s %s\n' SAMPLE CLASSIFIED
        while read -r s; do
            f="$OUTPUTS/$ANALYSIS/$s/classification_full.txt"
            if [ -s "$f" ]; then printf '%-16s %s\n' "$s" yes; else printf '%-16s %s\n' "$s" no; fi
        done < <(sample_ids)
        ;;
    "")
        echo "Usage: $0 build | test <SAMPLE> [N] | status | <SAMPLE> ..." >&2; exit 1
        ;;
    *)
        for s in "$@"; do
            sample_ids | grep -qx "$s" || { echo "FAIL: $s is not in samples.tsv" >&2; exit 1; }
            echo "Submitting classification for $s: $(sbatch --parsable --job-name="diamond_$s" "$HERE/classify_sample.sh" "$s")"
        done
        ;;
esac
