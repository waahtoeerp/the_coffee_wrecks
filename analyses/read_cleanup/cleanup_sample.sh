#!/bin/bash
#SBATCH --job-name=cleanup
#SBATCH --account=project_2019675
#SBATCH --partition=small
#SBATCH --time=12:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=8G
#SBATCH --mail-type=FAIL
#SBATCH --mail-user=eero.saarinen@helsinki.fi

# Cleans one sample's raw paired reads for downstream searches: removes adapters,
# trims low-quality ends, merges overlapping pairs, drops reads shorter than
# MIN_LENGTH. Output is one gzipped FASTQ (merged reads, then unmerged R1, then
# unmerged R2). Submitted by run.sh; do not run it on the login node.

set -euo pipefail

source /scratch/project_2019675/the_coffee_wrecks/pipeline/config.sh
source /scratch/project_2019675/the_coffee_wrecks/pipeline/lib.sh
source /scratch/project_2019675/the_coffee_wrecks/analyses/read_cleanup/config.sh
source $CW_REPO/load_modules.sh
module load fastp/1.0.1

SAMPLE=$1
read -r R1 R2 <<< "$(sample_reads "$SAMPLE")"
R1=$BASE/$R1
R2=$BASE/$R2
OUT=$OUTPUTS/read_cleanup/$SAMPLE
mkdir -p "$OUT"

for f in "$R1" "$R2"; do
    [ -s "$f" ] || { echo "FAIL: missing read file $f" >&2; exit 1; }
done

fastp -i "$R1" -I "$R2" \
    --detect_adapter_for_pe \
    --qualified_quality_phred "$QUALITY_PHRED" \
    --length_required "$MIN_LENGTH" \
    --merge --merged_out "$OUT/merged.fq.gz" \
    --out1 "$OUT/unmerged_R1.fq.gz" --out2 "$OUT/unmerged_R2.fq.gz" \
    --json "$OUT/fastp.json" --html "$OUT/fastp.html" \
    --thread "$SLURM_CPUS_PER_TASK"

cat "$OUT/merged.fq.gz" "$OUT/unmerged_R1.fq.gz" "$OUT/unmerged_R2.fq.gz" > "$OUT/clean.fq.gz"
gzip -t "$OUT/clean.fq.gz" || { echo "FAIL: clean.fq.gz is not a valid gzip file" >&2; exit 1; }
rm -f "$OUT/merged.fq.gz" "$OUT/unmerged_R1.fq.gz" "$OUT/unmerged_R2.fq.gz"

reads=$(zcat "$OUT/clean.fq.gz" | awk 'END{print NR/4}')
[ "$reads" -gt 0 ] || { echo "FAIL: no reads survived cleanup" >&2; exit 1; }
echo "PASS: $SAMPLE cleaned, $reads reads in $OUT/clean.fq.gz"
