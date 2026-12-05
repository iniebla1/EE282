#!/usr/bin/env Rscript
# EE282 final project - Question 3: which genes distinguish responders, and which change with nbUVB?
#
# Input : data/raw/final_project/pseudobulk_counts_biopsy_x_celltype.csv.gz  (gene x pseudobulk raw counts)
#         data/raw/final_project/pseudobulk_metadata_biopsy_x_celltype.csv
#         data/raw/final_project/panel_genes.txt   (genes shared by every slide's Xenium panel)
# Output: output/tables/final_project/q3_<model>.csv
#
# Whole-biopsy pseudobulk: all cell types of one lesional biopsy (patient x timepoint) are summed, so
# the biological replicate is the patient; sections of the same lesion are technical replicates.
# Models (Benjamini-Hochberg padj < 0.1):
#   M0 baseline lesional vs nonlesional ~ patient + condition                (Wk0, paired)
#   M1 baseline R vs NR           ~ response                                (Wk0 only)
#   M2 all patients, time         ~ patient + timepoint                     (Wk0/Wk12/Wk24, paired)
#   M3 time within NR and within R  ~ patient + timepoint + Wk12:R + Wk24:R (NR = reference)
suppressPackageStartupMessages({
  library(DESeq2); library(dplyr); library(tibble)
})

repo <- Sys.getenv("REPO", ".")
IN   <- file.path(repo, "data/raw/final_project")
TAB  <- file.path(repo, "output/tables/final_project");  dir.create(TAB, recursive = TRUE, showWarnings = FALSE)

ALPHA     <- 0.1
MIN_CELLS <- 10
EXCLUDE   <- "SID04"   # scalp biopsy, flagged on the T-VASI waterfall
RESPONSE  <- c(SID02 = "R", SID05 = "R", SID06 = "R", SID07 = "R", SID09 = "R", SID15 = "R", SID16 = "R",
               SID01 = "NR", SID04 = "NR", SID10 = "NR", SID11 = "NR", SID13 = "NR", SID14 = "NR")

## load, restrict to the shared panel, sum every cell type within each biopsy ---------------------
cnt  <- as.matrix(read.csv(file.path(IN, "pseudobulk_counts_biopsy_x_celltype.csv.gz"),
                           row.names = 1, check.names = FALSE))
meta <- read.csv(file.path(IN, "pseudobulk_metadata_biopsy_x_celltype.csv"), row.names = 1)
panel <- readLines(file.path(IN, "panel_genes.txt"))
cnt  <- cnt[rownames(cnt) %in% panel, rownames(meta)]
cat("shared panel genes:", nrow(cnt), "\n")

biopsy <- paste(meta$patient, meta$condition, meta$timepoint, sep = "__")
bcnt   <- t(rowsum(t(cnt), biopsy))
bmeta  <- meta %>% mutate(biopsy = biopsy) %>%
  group_by(biopsy, patient, condition, timepoint) %>%
  summarise(n_cells = sum(n_cells), .groups = "drop") %>%
  filter(condition == "Vit", n_cells >= MIN_CELLS, patient %in% names(RESPONSE), !patient %in% EXCLUDE) %>%
  mutate(response = factor(RESPONSE[patient], c("NR", "R")),
         timepoint = factor(timepoint, c("Wk0", "Wk12", "Wk24"))) %>%
  column_to_rownames("biopsy") %>% as.data.frame()

fit <- function(cd, design) {
  dds <- DESeqDataSetFromMatrix(bcnt[, rownames(cd)], cd, design)
  dds <- dds[rowSums(counts(dds)) >= 10, ]
  dds <- estimateSizeFactors(dds, type = "poscounts")
  DESeq(dds, quiet = TRUE)
}
save_res <- function(res, name) {
  df <- as.data.frame(res) %>% rownames_to_column("gene") %>% arrange(pvalue)
  write.csv(df, file.path(TAB, paste0("q3_", name, ".csv")), row.names = FALSE)
  sig <- df %>% filter(padj < ALPHA)
  cat(sprintf("\n== %s: %d genes padj < %.1f (%d up, %d down) ==\n", name, nrow(sig), ALPHA,
              sum(sig$log2FoldChange > 0), sum(sig$log2FoldChange < 0)))
  if (nrow(sig)) print(sig %>% select(gene, baseMean, log2FoldChange, padj) %>%
                         mutate(across(where(is.numeric), ~ signif(.x, 3))), row.names = FALSE)
  df
}
drop_biopsy <- function(cd, ids) cd[!paste(cd$patient, cd$timepoint, sep = "__") %in% ids, ]

## M1: baseline R vs NR. SID07 Wk0 dropped (failed slide 0064532, ~100 transcripts/cell) --------
cd1 <- drop_biopsy(bmeta, "SID07__Wk0") %>% filter(timepoint == "Wk0")
cat("\nM1 baseline:", sum(cd1$response == "R"), "R vs", sum(cd1$response == "NR"), "NR\n")
m1 <- save_res(results(fit(cd1, ~ response), name = "response_R_vs_NR"), "M1_baseline_R_vs_NR")

## M2: all patients, Wk24 / Wk12 vs Wk0, paired by patient. SID07 Wk0 KEPT (see methods) --------
cd2 <- bmeta %>% group_by(patient) %>% filter(n() >= 2) %>% ungroup() %>% as.data.frame()
rownames(cd2) <- paste(cd2$patient, cd2$condition, cd2$timepoint, sep = "__")
cd2$patient <- factor(cd2$patient)
cat("\nM2 time:", n_distinct(cd2$patient), "patients,", nrow(cd2), "biopsies\n")
d2 <- fit(cd2, ~ patient + timepoint)
m2 <- save_res(results(d2, name = "timepoint_Wk24_vs_Wk0"), "M2_all_Wk24_vs_Wk0")
invisible(save_res(results(d2, name = "timepoint_Wk12_vs_Wk0"), "M2_all_Wk12_vs_Wk0"))

## M3: time course within NR and within R (custom design matrix; NR is the reference) -----------
cd3 <- drop_biopsy(bmeta, "SID07__Wk0") %>% group_by(patient) %>% filter(n() >= 2) %>% ungroup() %>%
  as.data.frame()
rownames(cd3) <- paste(cd3$patient, cd3$condition, cd3$timepoint, sep = "__")
cd3$patient <- factor(cd3$patient)
isR <- as.numeric(cd3$response == "R")
X <- cbind(model.matrix(~ patient + timepoint, cd3),
           Wk12_R = (cd3$timepoint == "Wk12") * isR,
           Wk24_R = (cd3$timepoint == "Wk24") * isR)
colnames(X)[1] <- "Intercept"
stopifnot(qr(X)$rank == ncol(X))
cat("\nM3 within-group time:", sum(tapply(isR, cd3$patient, max)), "R and",
    sum(1 - tapply(isR, cd3$patient, max)), "NR patients\n")
d3 <- fit(cd3, X)
cv <- setNames(rep(0, length(resultsNames(d3))), resultsNames(d3))
cv[c("timepointWk24", "Wk24_R")] <- 1
m3_nr <- save_res(results(d3, name = "timepointWk24"), "M3_NR_Wk24_vs_Wk0")
m3_r  <- save_res(results(d3, contrast = cv),          "M3_R_Wk24_vs_Wk0")
m3_ix <- save_res(results(d3, name = "Wk24_R"),        "M3_R_vs_NR_difference_in_change")

## M0: baseline lesional vs nonlesional, paired by patient (positive diagnostic control) ------------
cd0 <- meta %>% mutate(biopsy = biopsy) %>%
  group_by(biopsy, patient, condition, timepoint) %>% summarise(n_cells = sum(n_cells), .groups = "drop") %>%
  filter(timepoint == "Wk0", n_cells >= MIN_CELLS, patient %in% names(RESPONSE), !patient %in% EXCLUDE,
         patient != "SID07") %>%                       # SID07 Wk0 failed slide (both tissues)
  group_by(patient) %>% filter(n_distinct(condition) == 2) %>% ungroup() %>%
  mutate(condition = factor(condition, c("NL", "Vit")), patient = factor(patient)) %>%
  column_to_rownames("biopsy") %>% as.data.frame()
cat("\nM0 baseline lesional vs nonlesional:", nlevels(droplevels(cd0$patient)), "patient pairs\n")
m0 <- save_res(results(fit(cd0, ~ patient + condition), name = "condition_Vit_vs_NL"), "M0_baseline_Vit_vs_NL")
