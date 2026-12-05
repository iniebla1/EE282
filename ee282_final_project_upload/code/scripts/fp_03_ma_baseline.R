#!/usr/bin/env Rscript
# EE282 final project - Figure 3: MA plot of baseline (Wk0) lesional R vs NR (DESeq2 model M1).
# Same style as the lab slide (DESeq2::plotMA, blue = padj < 0.1); every significant gene is labelled
# in a column right of the points, genes higher in responders above 0 and lower below 0.
# Input : output/tables/final_project/q3_M1_baseline_R_vs_NR.csv (written by fp_02_deseq2.R)
# Output: output/figures/final_project/fig4_MA_baseline_R_vs_NR.png / .pdf
suppressMessages(library(DESeq2))
options(scipen = 999)

repo <- Sys.getenv("REPO", ".")
FIG  <- file.path(repo, "output/figures/final_project")
PADJ <- 0.1

res <- read.csv(file.path(repo, "output/tables/final_project/q3_M1_baseline_R_vs_NR.csv"))
res <- res[!is.na(res$log2FoldChange), ]
res_obj <- DESeqResults(S4Vectors::DataFrame(res[, c("baseMean", "log2FoldChange", "lfcSE",
                                                     "stat", "pvalue", "padj")], row.names = res$gene))
sig <- res[!is.na(res$padj) & res$padj < PADJ, ]
cat(nrow(sig), "genes padj <", PADJ, "\n")

label_column <- function(hits, start_y, step) {
  if (nrow(hits) == 0) return(invisible())
  lab_x <- max(res$baseMean) * 0.35
  lab_y <- seq(start_y, by = step, length.out = nrow(hits))
  segments(hits$baseMean, hits$log2FoldChange, lab_x * 0.92, lab_y, col = "grey40", lwd = 0.6)
  text(lab_x, lab_y, labels = hits$gene, cex = 0.75, col = "blue", pos = 4, offset = 0)
}

draw <- function() {
  par(mar = c(5, 5, 2, 1))
  plotMA(res_obj, alpha = PADJ, ylim = c(-5.5, 5.5), colSig = "blue",
         xlab = "mean of normalized counts", ylab = "log2 fold change (responders / non-responders)")
  up   <- sig[sig$log2FoldChange > 0, ]; up   <- up[order(-up$log2FoldChange), ]
  down <- sig[sig$log2FoldChange < 0, ]; down <- down[order(-down$log2FoldChange), ]
  label_column(up,   start_y = 5.2,  step = -0.36)
  label_column(down, start_y = -3.0, step = -0.40)
}

out <- file.path(FIG, "fig4_MA_baseline_R_vs_NR")
pdf(paste0(out, ".pdf"), width = 7.5, height = 6); draw(); invisible(dev.off())
png(paste0(out, ".png"), width = 7.5, height = 6, units = "in", res = 300); draw(); invisible(dev.off())
cat("wrote", paste0(out, ".png"), "\n")
