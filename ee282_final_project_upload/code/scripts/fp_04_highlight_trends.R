#!/usr/bin/env Rscript
# EE282 final project - Figure 5B: change in lesional CD8 T-cell proportion from Wk0,
# highlighting a representative responder (SID02) and non-responder (SID14). Every other patient
# with a Wk0 biopsy is drawn faintly so the two examples can be judged against the cohort.
# Input : data/raw/final_project/pseudobulk_metadata_biopsy_x_celltype.csv, tvasi_response.csv
# Output: output/figures/final_project/fig5b_CD8_trend_SID02_SID14.png
suppressPackageStartupMessages({ library(dplyr); library(tidyr); library(ggplot2) })

repo <- Sys.getenv("REPO", ".")
IN   <- file.path(repo, "data/raw/final_project")
FIG  <- file.path(repo, "output/figures/final_project")
HIGHLIGHT <- c(SID02 = "SID02 (responder)", SID14 = "SID14 (non-responder)")
COLS <- c(R = "#2a78b5", NR = "#d1603d")
CELL_TYPES <- c(CD8_T = "CD8 T cells")

meta <- read.csv(file.path(IN, "pseudobulk_metadata_biopsy_x_celltype.csv"))
clin <- read.csv(file.path(IN, "tvasi_response.csv"))

d <- meta %>%
  filter(condition == "Vit", patient != "SID04", !(patient == "SID07" & timepoint == "Wk0")) %>%
  group_by(patient, timepoint) %>% mutate(total = sum(n_cells)) %>% ungroup() %>%
  group_by(patient, timepoint, total) %>%
  summarise(across(all_of("n_cells"), ~ 0), .groups = "drop") %>% select(-n_cells) %>%
  crossing(cell_type = names(CELL_TYPES)) %>%
  left_join(meta %>% filter(condition == "Vit") %>%
              select(patient, timepoint, cell_type = cell_type_pred_merged, n = n_cells),
            by = c("patient", "timepoint", "cell_type")) %>%
  mutate(n = coalesce(n, 0L), prop = n / total) %>%
  group_by(patient, cell_type) %>% filter("Wk0" %in% timepoint) %>%
  mutate(delta = prop - prop[timepoint == "Wk0"]) %>% ungroup() %>%
  left_join(clin %>% select(patient, response), by = "patient") %>%
  mutate(timepoint = factor(timepoint, c("Wk0", "Wk12", "Wk24")),
         cell_type = factor(CELL_TYPES[cell_type], CELL_TYPES),
         highlight = patient %in% names(HIGHLIGHT))

print(d %>% filter(highlight) %>% select(patient, cell_type, timepoint, n, total, prop, delta) %>%
        arrange(patient, cell_type, timepoint), n = Inf)

hl <- d %>% filter(highlight) %>% mutate(label = HIGHLIGHT[patient])
p <- ggplot(d, aes(timepoint, delta, group = patient)) +
  geom_hline(yintercept = 0, colour = "grey75") +
  geom_line(data = filter(d, !highlight), aes(colour = response), alpha = 0.25) +
  geom_line(data = hl, aes(colour = response), linewidth = 1.3) +
  geom_point(data = hl, aes(colour = response), size = 2.6) +
  geom_text(data = filter(hl, timepoint == "Wk24"), aes(label = label, colour = response),
            hjust = -0.08, size = 3.3, show.legend = FALSE) +
  facet_wrap(~ cell_type, scales = "free_y") +
  scale_colour_manual(values = COLS, name = NULL,
                      labels = c(NR = "non-responder", R = "responder")) +
  scale_x_discrete(expand = expansion(add = c(0.3, 1.3))) +
  labs(x = NULL, y = expression(Delta * " proportion of lesional cells (vs Wk0)"),
       caption = "Bold: highlighted patients. Faint: all other patients with a Wk0 biopsy.") +
  theme_bw(12) +
  theme(strip.background = element_blank(), strip.text = element_text(face = "bold"),
        legend.position = "bottom")
ggsave(file.path(FIG, "fig5b_CD8_trend_SID02_SID14.png"), p, width = 6.5, height = 4.8, dpi = 200)
cat("wrote", file.path(FIG, "fig5b_CD8_trend_SID02_SID14.png"), "\n")
