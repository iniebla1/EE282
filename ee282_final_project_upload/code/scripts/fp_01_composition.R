#!/usr/bin/env Rscript
# EE282 final project - Question 1: does baseline cellular composition predict nbUVB response?
#
# Input : data/raw/final_project/pseudobulk_metadata_biopsy_x_celltype.csv
#           one row per patient x condition (Vit = lesional, NL = nonlesional) x timepoint x cell type,
#           n_cells = number of segmented cells with that label (sections of one biopsy already summed)
#         data/raw/final_project/tvasi_response.csv  (study ID, response group, % change in T-VASI)
# Output: output/tables/final_project/q1_*.csv, output/figures/final_project/fig3_composition.png
#
# Tests
#   1. baseline (Wk0) lesional R vs NR, every cell type: propeller (logit proportions, moderated t-test)
#   3. melanocyte % vs % change in T-VASI: Spearman correlation (continuous outcome, no threshold)
#   4. biopsy size (total cells) R vs NR: Wilcoxon rank-sum - the known confounder
#   5. Wk0 -> Wk12 -> Wk24 trajectories: lmer(logit(prop) ~ timepoint * response + (1 | patient))
suppressPackageStartupMessages({
  library(speckle); library(limma); library(lme4); library(lmerTest)
  library(dplyr); library(tidyr); library(ggplot2); library(patchwork)
})

repo <- Sys.getenv("REPO", ".")
IN   <- file.path(repo, "data/raw/final_project")
TAB  <- file.path(repo, "output/tables/final_project");  dir.create(TAB, recursive = TRUE, showWarnings = FALSE)
FIG  <- file.path(repo, "output/figures/final_project"); dir.create(FIG, recursive = TRUE, showWarnings = FALSE)

EXCLUDE_PATIENTS <- "SID04"        # scalp biopsy, flagged on the T-VASI waterfall (motion artefact)
DROP_BIOPSIES    <- "SID07__Wk0"   # failed slide 0064532 (~100 transcripts/cell): both its sections
FOCUS <- c("Melanocyte", "CD8_T", "CD4_Treg", "TRM")
COLS  <- c(R = "#2a78b5", NR = "#d1603d")

meta <- read.csv(file.path(IN, "pseudobulk_metadata_biopsy_x_celltype.csv"))
clin <- read.csv(file.path(IN, "tvasi_response.csv"))

counts <- meta %>%
  filter(!patient %in% EXCLUDE_PATIENTS,
         !paste(patient, timepoint, sep = "__") %in% DROP_BIOPSIES) %>%
  group_by(patient, condition, timepoint, cell_type = cell_type_pred_merged) %>%
  summarise(n = sum(n_cells), .groups = "drop") %>%
  complete(nesting(patient, condition, timepoint), cell_type, fill = list(n = 0)) %>%
  left_join(clin %>% select(patient, response), by = "patient") %>%
  group_by(patient, condition, timepoint) %>%
  mutate(total = sum(n), prop = n / total) %>%
  ungroup()

# propeller works from one label per cell; rebuild those vectors from the counts
run_propeller <- function(df, group_col, design = NULL) {
  df <- df %>% filter(n > 0)
  cl <- rep(df$cell_type, df$n)
  sm <- rep(df$sample,    df$n)
  tp <- getTransformedProps(clusters = cl, sample = sm, transform = "logit")
  if (is.null(design)) {
    grp <- df %>% distinct(sample, g = .data[[group_col]])
    grp <- factor(grp$g[match(colnames(tp$Proportions), grp$sample)])
    design <- model.matrix(~ 0 + grp)
  } else design <- design[colnames(tp$Proportions), , drop = FALSE]
  list(tp = tp, design = design)
}

## 1. baseline lesional, R vs NR ---------------------------------------------------------------
base <- counts %>% filter(condition == "Vit", timepoint == "Wk0") %>% mutate(sample = patient)
p    <- run_propeller(base, "response")
# design columns are grpNR, grpR -> contrast R - NR (positive = higher in responders)
res_rnr <- propeller.ttest(p$tp, p$design, contrasts = c(-1, 1), robust = TRUE, trend = FALSE, sort = TRUE)
res_rnr$cell_type <- rownames(res_rnr)
write.csv(res_rnr, file.path(TAB, "q1_baseline_R_vs_NR_propeller.csv"), row.names = FALSE)
cat("\n== Q1.1 baseline lesional composition, R vs NR (propeller) ==\n")
cat("patients:", paste(sort(unique(base$patient)), collapse = " "), "\n")
print(table(distinct(base, patient, response)$response))
print(res_rnr %>% select(PropMean.grpNR, PropMean.grpR, PropRatio, Tstatistic, P.Value, FDR) %>% signif(3))

## 3. melanocyte % vs clinical improvement -------------------------------------------------------
mel <- base %>% filter(cell_type == "Melanocyte") %>%
  left_join(clin %>% select(patient, pct_tvasi_change), by = "patient") %>%
  mutate(mel_pct = 100 * prop, improvement = -pct_tvasi_change)
ok  <- !is.na(mel$improvement)
ct_mel <- cor.test(mel$mel_pct[ok], mel$improvement[ok], method = "spearman", exact = FALSE)
w_mel  <- wilcox.test(mel_pct ~ response, data = mel, exact = FALSE)
ct_size_mel <- cor.test(mel$mel_pct, mel$total, method = "spearman", exact = FALSE)
cat(sprintf("\n== Q1.3 melanocyte %%: Spearman vs T-VASI improvement rho = %.2f, p = %.4f (n = %d)\n",
            ct_mel$estimate, ct_mel$p.value, sum(ok)))
cat(sprintf("   R vs NR Wilcoxon p = %.3f; median R %.2f%% vs NR %.2f%%\n", w_mel$p.value,
            median(mel$mel_pct[mel$response == "R"]), median(mel$mel_pct[mel$response == "NR"])))
cat(sprintf("   melanocyte %% vs biopsy cell count: rho = %.2f, p = %.3f\n", ct_size_mel$estimate, ct_size_mel$p.value))

## 4. biopsy size confounder ---------------------------------------------------------------------
size <- distinct(base, patient, response, total)
w_size <- wilcox.test(total ~ response, data = size, exact = TRUE)
cat(sprintf("\n== Q1.4 lesional biopsy size: median R %d vs NR %d cells, Wilcoxon exact p = %.4f\n",
            as.integer(median(size$total[size$response == "R"])),
            as.integer(median(size$total[size$response == "NR"])), w_size$p.value))
write.csv(mel %>% select(patient, response, total_cells = total, melanocytes = n, mel_pct, improvement),
          file.path(TAB, "q1_melanocyte_per_patient.csv"), row.names = FALSE)

## 5. trajectories over treatment ---------------------------------------------------------------
traj <- counts %>% filter(condition == "Vit") %>%
  mutate(cell_type = cell_type) %>%   # CD8_T alone, same definition as the baseline test
  group_by(patient, response, timepoint, cell_type) %>%
  summarise(n = sum(n), total = first(total), .groups = "drop") %>%
  mutate(prop = n / total,
         logit = qlogis((n + 0.5) / (total + 1)),   # 0.5 offset: several biopsies have 0 cells of a type
         timepoint = factor(timepoint, c("Wk0", "Wk12", "Wk24")),
         response  = factor(response, c("NR", "R")))
lmm_out <- list()
for (ct in FOCUS) {
  d <- filter(traj, cell_type == ct)
  m <- lmer(logit ~ timepoint * response + (1 | patient), data = d)
  co <- as.data.frame(coef(summary(m)))
  co$term <- rownames(co); co$cell_type <- ct
  lmm_out[[ct]] <- co
  cat("\n== Q1.5 lmer logit(", ct, ") ~ timepoint * response + (1|patient) ==\n")
  print(signif(coef(summary(m))[, c("Estimate", "Std. Error", "df", "Pr(>|t|)")], 3))
}
write.csv(bind_rows(lmm_out), file.path(TAB, "q1_trajectory_lmm.csv"), row.names = FALSE)

## Figure 1 ---------------------------------------------------------------------------------------
lab_p <- function(ct) sprintf("p = %.2g", res_rnr[ct, "P.Value"])
fa <- base %>% filter(cell_type %in% FOCUS) %>%
  mutate(cell_type = factor(cell_type, FOCUS), pct = 100 * prop) %>%
  ggplot(aes(response, pct, colour = response)) +
  geom_boxplot(outlier.shape = NA, width = 0.55, colour = "grey55") +
  geom_point(position = position_jitter(width = 0.12, height = 0, seed = 1), size = 2) +
  facet_wrap(~ cell_type, scales = "free_y", nrow = 1,
             labeller = as_labeller(setNames(paste0(FOCUS, "\n", sapply(FOCUS, lab_p)), FOCUS))) +
  scale_colour_manual(values = COLS, guide = "none") +
  labs(title = "A  Baseline lesional composition", x = NULL, y = "% of cells in biopsy") +
  theme_bw(11) + theme(strip.background = element_blank())

fb <- ggplot(mel[ok, ], aes(mel_pct, improvement, colour = response)) +
  geom_hline(yintercept = 50, linetype = 2, colour = "grey60") +
  geom_point(size = 2.6) +
  scale_colour_manual(values = COLS, name = NULL) +
  labs(title = "B  Melanocytes vs clinical response",
       subtitle = sprintf("Spearman rho = %.2f, p = %.3f, n = %d", ct_mel$estimate, ct_mel$p.value, sum(ok)),
       x = "baseline melanocytes (% of lesional cells)", y = "T-VASI improvement at Wk24 (%)") +
  theme_bw(11)

fc <- traj %>% filter(cell_type %in% c("Melanocyte", "CD8_T")) %>%
  mutate(pct = 100 * prop, cell_type = factor(cell_type, c("Melanocyte", "CD8_T"))) %>%
  ggplot(aes(timepoint, pct, group = patient, colour = response)) +
  geom_line(alpha = 0.5) + geom_point(size = 1.6) +
  stat_summary(aes(group = response), fun = median, geom = "line", linewidth = 1.4) +
  facet_wrap(~ cell_type, scales = "free_y") +
  scale_colour_manual(values = COLS, name = NULL) +
  labs(title = "B  Lesional composition during nbUVB (thick line = group median)",
       x = NULL, y = "% of cells in biopsy") +
  theme_bw(11) + theme(strip.background = element_blank())

fig <- fa / fc + plot_layout(heights = c(1, 1.1))
ggsave(file.path(FIG, "fig3_composition.png"), fig, width = 11, height = 8.5, dpi = 200)
cat("\nwrote", file.path(FIG, "fig3_composition.png"), "\n")
