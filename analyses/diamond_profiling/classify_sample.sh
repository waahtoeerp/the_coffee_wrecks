#!/bin/bash
#SBATCH --job-name=diamond_cls
#SBATCH --account=project_2019675
#SBATCH --partition=small
#SBATCH --time=72:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --mail-type=END,FAIL
#SBATCH --mail-user=eero.saarinen@helsinki.fi

# Classifies one sample's cleaned reads with DIAMOND blastx against Swiss-Prot,
# writing a per-read taxonomic classification (outfmt 102).
# N_READS (optional, default all): classify only the first N reads, for a timing test.
# Submitted by run.sh; do not run it on the login node.
set -euo pipefail

source /scratch/project_2019675/the_coffee_wrecks/pipeline/config.sh
source /scratch/project_2019675/the_coffee_wrecks/analyses/diamond_profiling/config.sh
source $CW_REPO/load_modules.sh
module load diamond/2.2.5

SAMPLE=$1
IN=$OUTPUTS/read_cleanup/$SAMPLE/clean.fq.gz
DB=$OUTPUTS/databases/$DB_NAME.dmnd
OUT=$OUTPUTS/$ANALYSIS/$SAMPLE
mkdir -p "$OUT/tmp"
[ -s "$IN" ] || { echo "FAIL: missing $IN (run read_cleanup first)" >&2; exit 1; }
[ -s "$DB" ] || { echo "FAIL: missing $DB (run build_db.sh first)" >&2; exit 1; }

if [ -n "${N_READS:-}" ]; then
    QUERY="$OUT/test_input.fq"
    # head closes the pipe once it has N reads; zcat then gets SIGPIPE, which is expected
    (zcat "$IN" | head -n $((N_READS * 4)) > "$QUERY") 2>/dev/null || true
    [ "$(wc -l < "$QUERY")" -eq $((N_READS * 4)) ] || { echo "FAIL: could not write $N_READS reads to $QUERY" >&2; exit 1; }
    SUFFIX=test
else
    QUERY="$IN"
    SUFFIX=full
fi

start=$(date +%s)
diamond blastx --db "$DB" --query "$QUERY" \
    --out "$OUT/classification_${SUFFIX}.txt" \
    --outfmt 102 \
    $DIAMOND_MODE --id "$MIN_IDENTITY" --evalue "$EVALUE" \
    --query-gencode "$GENCODE" --top "$TOP_PERCENT" \
    --threads "$SLURM_CPUS_PER_TASK" --tmpdir "$OUT/tmp"
echo "diamond finished in $(( $(date +%s) - start )) s"

classified=$(awk -F'\t' '$2 != 0' "$OUT/classification_${SUFFIX}.txt" | wc -l)
total=$(zcat -f "$QUERY" | awk 'END{print NR/4}')
echo "PASS: $SAMPLE ($SUFFIX): $classified of $total reads assigned to a taxon"
