#!/usr/bin/env bash
# hw4_genome_summary.sh
# Split the D. melanogaster all-chromosome FASTA into sequences <= 100 kb and
# sequences > 100 kb, then report, for each partition:
#   total nucleotides, total Ns, total number of sequences.
#
# Requires: curl, bioawk, faSize (conda env ee282)
# Usage (from repo root): bash code/scripts/hw4_genome_summary.sh

set -euo pipefail

RELEASE="r6.69"
BASE="https://s3ftp.flybase.org/genomes/Drosophila_melanogaster/current/fasta"
FILE="dmel-all-chromosome-${RELEASE}.fasta.gz"
RAW="data/raw"
PROC="data/processed"

mkdir -p "$RAW" "$PROC"

# ---- Download (skipped if already present from HW3) + checksum --------------
if [[ ! -s "$RAW/$FILE" ]]; then
    curl -sSL -o "$RAW/$FILE" "$BASE/$FILE"
fi
curl -sSL -o "$RAW/fasta_md5sum.txt" "$BASE/md5sum.txt"

if command -v md5sum >/dev/null; then MD5="md5sum"; else MD5="md5 -r"; fi
expected=$(grep " ${FILE}$" "$RAW/fasta_md5sum.txt" | awk '{print $1}')
observed=$($MD5 "$RAW/$FILE" | awk '{print $1}')
[[ "$expected" == "$observed" ]] && echo "Checksum OK ($observed)" \
    || { echo "Checksum MISMATCH" >&2; exit 1; }

# ---- Partition at 100 kb ----------------------------------------------------
# bioawk -c fastx exposes each record as $name and $seq.
bioawk -c fastx 'length($seq) <= 100000 { print ">"$name"\n"$seq }' "$RAW/$FILE" \
    > "$PROC/dmel_le100kb.fasta"
bioawk -c fastx 'length($seq) >  100000 { print ">"$name"\n"$seq }' "$RAW/$FILE" \
    > "$PROC/dmel_gt100kb.fasta"

# ---- Summaries --------------------------------------------------------------
# faSize line 1: <total> bases (<N> N's ...) in <seqs> sequences in 1 files
for part in le100kb gt100kb; do
    echo "== ${part}"
    faSize "$PROC/dmel_${part}.fasta" | awk 'NR==1 {
        printf "Total number of nucleotides: %s\n", $1
        printf "Total number of Ns:          %s\n", substr($3, 2)
        printf "Total number of sequences:   %s\n", $(NF-4)
    }'
done
