#!/bin/bash
# Taxonomic profiling by BLASTX against the shared NR database, one sample at a time.
# Usage (from the login node): ./analyses/blast_profiling/run.sh <SAMPLE>
# Submits blastx_sample.sh as a job; it can run for a long time.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ "$#" -eq 1 ] || { echo "Usage: $0 <SAMPLE>" >&2; exit 1; }
sbatch --job-name="blastx_$1" "$HERE/blastx_sample.sh" "$1"
