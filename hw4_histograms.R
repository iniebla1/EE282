#!/usr/bin/env Rscript
# hw4_histograms.R
# Sequence-length (log10) and GC% histograms for each genome partition.
# Input:  data/processed/hw4_<part>_len_gc.tsv  (name, length, Ns, GC%_ACGT, GC%_bioawk)
# Output: output/figures/hw4_<part>_length_hist.png, hw4_<part>_gc_hist.png
# Usage (from repo root): Rscript code/scripts/hw4_histograms.R

suppressPackageStartupMessages(library(ggplot2))

parts <- list(
  le100kb = list(label = "Sequences ≤ 100 kb", len_bins = 40, gc_binwidth = 1),
  gt100kb = list(label = "Sequences > 100 kb",     len_bins = 15, gc_binwidth = 0.5)
)

for (p in names(parts)) {
  cfg <- parts[[p]]
  d <- read.delim(sprintf("data/processed/hw4_%s_len_gc.tsv", p), header = FALSE,
                  col.names = c("name", "length", "Ns", "gc", "gc_bioawk"))
  n <- nrow(d)

  # 1. Length distribution on a log10 axis
  g1 <- ggplot(d, aes(length)) +
    geom_histogram(bins = cfg$len_bins, fill = "steelblue", colour = "white") +
    scale_x_log10(labels = scales::label_number(scale_cut = scales::cut_short_scale())) +
    labs(title = sprintf("Sequence length distribution: %s (n = %d)", cfg$label, n),
         x = "Sequence length (bp, log10 scale)", y = "Number of sequences") +
    theme_bw()
  ggsave(sprintf("output/figures/hw4_%s_length_hist.png", p), g1, width = 7, height = 4.5, dpi = 150)

  # 2. GC% distribution (GC / (A+C+G+T), Ns excluded)
  g2 <- ggplot(d, aes(gc)) +
    geom_histogram(binwidth = cfg$gc_binwidth, fill = "darkorange", colour = "white") +
    labs(title = sprintf("GC%% distribution: %s (n = %d)", cfg$label, n),
         x = "GC content (%, Ns excluded)", y = "Number of sequences") +
    theme_bw()
  ggsave(sprintf("output/figures/hw4_%s_gc_hist.png", p), g2, width = 7, height = 4.5, dpi = 150)

  cat(sprintf("%s: n=%d  length %s-%s bp (median %s)  GC%% %.1f-%.1f (median %.1f)\n",
              p, n, format(min(d$length), big.mark = ","), format(max(d$length), big.mark = ","),
              format(median(d$length), big.mark = ","), min(d$gc), max(d$gc), median(d$gc)))
}
