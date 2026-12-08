# Settings specific to DIAMOND classification. Shared settings are in pipeline/config.sh.
ANALYSIS=diamond_profiling
DB_NAME=sprot
SPROT_FASTA=/dataset/project_2020345/blast/uniprot_sprot.fasta.gz
# Search settings (agreed 2026-10-31)
DIAMOND_MODE=--fast
MIN_IDENTITY=30
EVALUE=1e-3
GENCODE=11
TOP_PERCENT=10
