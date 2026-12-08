#!/bin/bash
#SBATCH --job-name=diamond_db
#SBATCH --account=project_2019675
#SBATCH --partition=small
#SBATCH --time=02:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --mail-type=FAIL
#SBATCH --mail-user=eero.saarinen@helsinki.fi

# Builds the DIAMOND database from Swiss-Prot with an accession-to-taxid map and
# the NCBI taxonomy, so DIAMOND can classify reads per taxon. Run once.
set -euo pipefail

source /scratch/project_2019675/the_coffee_wrecks/pipeline/config.sh
source /scratch/project_2019675/the_coffee_wrecks/analyses/diamond_profiling/config.sh
source $CW_REPO/load_modules.sh
module load diamond/2.2.5

DB_DIR=$OUTPUTS/databases
TAX_SRC=$OUTPUTS/metagenomic_screening/coffee_kraken2_db/taxonomy
mkdir -p "$DB_DIR/taxonomy"
cp "$TAX_SRC/nodes.dmp" "$TAX_SRC/names.dmp" "$DB_DIR/taxonomy/"

# DIAMOND expects the NCBI accession2taxid layout: accession, accession.version, taxid, gi
TAXMAP="$DB_DIR/${DB_NAME}_taxonmap.tsv"
if [ ! -s "$TAXMAP" ]; then
    { printf 'accession\taccession.version\ttaxid\tgi\n'
      awk -F'\t' '{printf "%s\t%s\t%s\t0\n", $1, $1, $2}' "$DB_DIR/sprot_accession2taxid.tsv"
    } > "$TAXMAP"
fi

diamond makedb --in "$SPROT_FASTA" --db "$DB_DIR/$DB_NAME" \
    --taxonmap "$TAXMAP" \
    --taxonnodes "$DB_DIR/taxonomy/nodes.dmp" \
    --taxonnames "$DB_DIR/taxonomy/names.dmp" \
    --threads "$SLURM_CPUS_PER_TASK"

[ -s "$DB_DIR/$DB_NAME.dmnd" ] || { echo "FAIL: $DB_DIR/$DB_NAME.dmnd not written" >&2; exit 1; }
echo "PASS: database written to $DB_DIR/$DB_NAME.dmnd"
