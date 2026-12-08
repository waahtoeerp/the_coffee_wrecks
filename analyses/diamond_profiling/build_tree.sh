#!/bin/bash
#SBATCH --job-name=diamond_tree
#SBATCH --account=project_2019675
#SBATCH --partition=small
#SBATCH --time=02:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=16G
#SBATCH --mail-type=FAIL
#SBATCH --mail-user=eero.saarinen@helsinki.fi

# Builds the taxonomy tree from the DIAMOND classifications of all samples in
# samples.tsv. Submitted by run.sh; do not run it on the login node.
set -euo pipefail

source /scratch/project_2019675/the_coffee_wrecks/pipeline/config.sh
source /scratch/project_2019675/the_coffee_wrecks/pipeline/lib.sh
source /scratch/project_2019675/the_coffee_wrecks/analyses/diamond_profiling/config.sh
source $CW_REPO/load_modules.sh
module load python-data/3.12-31.03

HERE=$CW_REPO/analyses/diamond_profiling
CLS=$OUTPUTS/$ANALYSIS
OUT=$CLS/tree
mkdir -p "$OUT"

mapfile -t SAMPLES < <(sample_ids)
for s in "${SAMPLES[@]}"; do
    f="$CLS/$s/classification_full.txt"
    [ -s "$f" ] || { echo "FAIL: missing $f" >&2; exit 1; }
    awk -F'\t' '$2 != 0 {c[$2]++} END {for (t in c) print t"\t"c[t]}' "$f" > "$OUT/$s.taxid_counts.tsv"
done

python3 "$HERE/build_tree.py" --taxonomy "$OUTPUTS/databases/taxonomy" \
    --counts-dir "$OUT" --out "$OUT" --samples "${SAMPLES[@]}"
[ -s "$OUT/taxonomy_overview.png" ] || { echo "FAIL: no figure written" >&2; exit 1; }
echo "PASS: tree written to $OUT"
