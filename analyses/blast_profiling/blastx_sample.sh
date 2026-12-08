#!/bin/bash
#SBATCH --job-name=blastx_sample
#SBATCH --account=project_2019675
#SBATCH --partition=small
#SBATCH --time=72:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --mail-type=END,FAIL
#SBATCH --mail-user=eero.saarinen@helsinki.fi

# Pilot comparison with DIAMOND: BLASTX of a random subsample of one sample's
# cleaned reads (read_cleanup output) against the shared NR database. The subsample
# is taken with a fixed seed, so DIAMOND and BLAST see the same reads.
# BLAST has no identity option, so hits below 30% identity are dropped afterwards,
# matching the DIAMOND setting.
# Submitted by run.sh; do not run it on the login node.
set -euo pipefail

source /scratch/project_2019675/the_coffee_wrecks/pipeline/config.sh
source /scratch/project_2019675/the_coffee_wrecks/analyses/diamond_profiling/config.sh
source $CW_REPO/load_modules.sh
module load blast/2.17.0
module load seqtk/1.4

SAMPLE=$1
N_READS=${N_READS:-2000}
SEED=42
IN=$OUTPUTS/read_cleanup/$SAMPLE/clean.fq.gz
OUT=$OUTPUTS/blast_profiling/$SAMPLE
mkdir -p "$OUT"
[ -s "$IN" ] || { echo "FAIL: missing $IN (run read_cleanup first)" >&2; exit 1; }

seqtk sample -s"$SEED" "$IN" "$N_READS" | seqtk seq -A > "$OUT/reads.fa"
n_reads=$(grep -c '^>' "$OUT/reads.fa")
echo "$SAMPLE: $n_reads random reads (seed $SEED) to search"
[ "$n_reads" -eq "$N_READS" ] || { echo "FAIL: expected $N_READS reads, got $n_reads" >&2; exit 1; }

start=$(date +%s)
blastx -db nr -query "$OUT/reads.fa" \
    -outfmt "6 qseqid sseqid pident length evalue bitscore staxids sscinames stitle" \
    -evalue "$EVALUE" -max_target_seqs 25 -query_gencode "$GENCODE" \
    -num_threads "$SLURM_CPUS_PER_TASK" -out "$OUT/blastx_nr_all.tsv"
echo "blastx finished in $(( $(date +%s) - start )) s"

awk -F'\t' -v id="$MIN_IDENTITY" '$3 >= id' "$OUT/blastx_nr_all.tsv" > "$OUT/blastx_nr.tsv"
hit_reads=$(cut -f1 "$OUT/blastx_nr.tsv" | sort -u | wc -l)
echo "PASS: $SAMPLE: $hit_reads of $n_reads reads have a hit at >= ${MIN_IDENTITY}% identity"
