#!/usr/bin/env bash
# hw4_genome_plots.sh
# For each partition made by hw4_genome_summary.sh:
#   1. sequence length histogram (log10)
#   2. sequence GC% histogram
#   3. cumulative sequence size, largest to smallest (plotCDF)
#
# Requires: bioawk, Rscript + ggplot2, plotCDF (class utility)
# Usage (from repo root, after hw4_genome_summary.sh):
#   bash code/scripts/hw4_genome_plots.sh

set -euo pipefail

PROC="data/processed"
FIG="output/figures"
mkdir -p "$FIG"

for part in le100kb gt100kb; do
    # ---- Length and GC per sequence -----------------------------------------
    # bioawk's gc() divides by the full length, including Ns, which makes
    # gap-rich scaffolds look AT-rich. GC% here is G+C over A+C+G+T only;
    # gc() is kept in the last column for comparison.
    # Columns: name  length  Ns  GC%(ACGT only)  GC%(bioawk gc())
    bioawk -c fastx '{
        s = toupper($seq)
        n = gsub(/N/, "", s)
        gcn = gsub(/[GC]/, "", s)
        acgt = length($seq) - n
        printf "%s\t%d\t%d\t%s\t%.4f\n", $name, length($seq), n,
               (acgt > 0 ? sprintf("%.4f", 100 * gcn / acgt) : "NA"), 100 * gc($seq)
    }' "$PROC/dmel_${part}.fasta" > "$PROC/hw4_${part}_len_gc.tsv"

    # ---- Sorted sizes for the cumulative plot -------------------------------
    cut -f2 "$PROC/hw4_${part}_len_gc.tsv" | sort -rn > "$PROC/hw4_${part}_lengths_sorted.txt"
done

# ---- Histograms (plots 1 and 2) ---------------------------------------------
Rscript code/scripts/hw4_histograms.R

# ---- Cumulative size (plot 3) -----------------------------------------------
# plotCDF is the class utility (copied from ~/bin/plotCDF on HPC3). Its x-axis
# stops at rank 300, which cuts off the <= 100 kb partition (1,863 sequences),
# so that partition is also drawn with a copy whose axis extends to the last rank.
for part in le100kb gt100kb; do
    Rscript code/scripts/plotCDF "$PROC/hw4_${part}_lengths_sorted.txt" "$FIG/hw4_${part}_cdf.png"
done
Rscript code/scripts/hw4_plotCDF_fullrange "$PROC/hw4_le100kb_lengths_sorted.txt" \
    "$FIG/hw4_le100kb_cdf_fullrange.png"
