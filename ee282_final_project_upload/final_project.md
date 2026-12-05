# Baseline Melanocytes and CD8⁺ T-Cell Dynamics Distinguish nbUVB Responders in Vitiligo

## Introduction

Vitiligo is an autoimmune disease in which CD8⁺ T cells destroy epidermal melanocytes, leaving depigmented patches of skin (Rodrigues et al. 2017; Frisoli et al. 2020). Narrowband UVB (nbUVB) phototherapy is a first-line treatment (Mohammad et al. 2017), but responses vary widely, and no tissue biomarker predicts which patients will repigment. Bulk transcriptomic studies have linked response to immune gene signatures (Yang et al. 2021), but bulk profiling cannot show which cells drive these differences. Here I used Xenium spatial transcriptomics on lesional biopsies collected before and during nbUVB (Figure 1) to ask two questions. First, do baseline cell-type composition or gene expression distinguish responders from non-responders? Second, how do lesional CD8⁺ T cells and gene expression change during treatment in each group?

![Figure 1. Study design and responder definition](output/figures/final_project/fig1_study_design.png)

**Figure 1. Study design and responder definition.** Patients with vitiligo received nbUVB for 24 weeks. T-VASI was scored at weeks 0, 6, 12, 18, and 24. Lesional and nonlesional skin biopsies were collected at weeks 0, 12, and 24. The waterfall plot shows the percent change in T-VASI from baseline to week 24. Patients with at least a 50% reduction (dashed line) were classified as responders. SID04 (purple, †) was excluded from analysis.

## Methods

### Cohort and samples

Data come from a prospective study of adults with vitiligo treated with narrowband UVB (nbUVB) for 24 weeks (Figure 1). Disease extent was scored with the total Vitiligo Area Scoring Index (T-VASI; Komen et al. 2015). Patients whose T-VASI fell by at least 50% from baseline to week 24 were classified as responders (R); all others were non-responders (NR). Four-millimeter punch biopsies of lesional skin (weeks 0, 12, and 24) and matched nonlesional skin were profiled on the 10x Genomics Xenium platform (Janesick et al. 2023). Thirteen patients had Xenium data: 115 sections, 74 biopsies, and 384,034 cells after quality control. SID04 was excluded a priori because the biopsy came from the scalp and the T-VASI score was flagged for a motion artifact. That left 7 responders and 5 non-responders. The week-0 biopsy of responder SID07 failed quality control (low transcript capture), so baseline comparisons include 6 responders and 5 non-responders.

### Segmentation, clustering, and cell-type annotation

These steps were completed on the HPC3 cluster before this project. Nuclei were segmented from DAPI with Cellpose (Stringer et al. 2021) and expanded by 5 µm in Xenium Ranger. Cells with 20–5,000 transcripts and more than 5 genes were kept (mean 268 transcripts per cell). In Scanpy (Wolf et al. 2018), counts were normalized and log-transformed. The data were then reduced to 30 principal components, corrected for patient with Harmony (Korsunsky et al. 2019), and clustered with the Leiden algorithm (Traag et al. 2019). Cell types were assigned by marker scoring. To prevent false calls from transcripts diffusing out of neighboring cells, rare types also needed raw marker counts. For example, a melanocyte needed at least 3 transcripts of *MLANA*, *DCT*, *TYR*, or *TYRP1*.

### Cell-type composition

For each baseline lesional biopsy, I calculated the percentage of cells belonging to each of 22 cell types. I compared responders with non-responders, focusing on melanocytes, CD8⁺ T cells, regulatory T cells (Treg), and tissue-resident memory T (TRM) cells. Because responder biopsies were larger, I also compared total cell counts between groups. To follow changes during treatment, I fit a linear mixed-effects model for each of these four cell types with *lme4* and *lmerTest* (Bates et al. 2015; Kuznetsova et al. 2017). Each model included timepoint, response group, and their interaction, plus a random intercept for each patient to account for repeated biopsies. For each patient, I also plotted the change in CD8⁺ T-cell proportion from week 0, highlighting a representative responder (SID02) and non-responder (SID14).

### Differential expression

Pseudobulk counts were analyzed with DESeq2 (Love et al. 2014). Genes with fewer than 10 total counts were removed, and size factors were estimated with `poscounts`.

| Model | Samples | Design | Contrast |
|---|---|---|---|
| M0. Lesional vs nonlesional | Week 0; 11 patient pairs | `~ patient + condition` | Lesional vs nonlesional |
| M1. Baseline R vs NR | Week 0; 6 R vs 5 NR | `~ response` | R vs NR |
| M2. All patients over time | 12 patients, 34 biopsies | `~ patient + timepoint` | Week 24 (and week 12) vs week 0 |
| M3. Over time within each group | 6 R, 5 NR | `~ patient + timepoint + Wk12:R + Wk24:R` | Week 24 vs week 0 in NR; in R; R vs NR difference |

M0 is a positive control that checks the data recover known vitiligo biology. Patient terms make M0, M2, and M3 paired. In M3, NR is the reference level. The week-24 coefficient is therefore the change in NR, adding `Wk24:R` gives the change in R, and `Wk24:R` alone tests whether the two groups changed differently. *P*-values were adjusted with the Benjamini–Hochberg procedure (Benjamini and Hochberg 1995), and genes with an adjusted *p* (*p*<sub>adj</sub>) below 0.1 were called significant.

### Xenium images

Representative images were exported from Xenium Explorer. Segmented cells are outlined, melanocyte transcripts (*DCT*, *MLANA*, *TYR*, *TYRP1*) are shown in green, and CD8⁺ T-cell transcripts (*CD8A*, *CD3E*, *CD3D*) in red. Distances from CD8⁺ T cells to the epidermis were measured with the Explorer ruler tool and are shown for illustration only.

### Scripts used

All scripts are run from `code/scripts/final_project.sh`.

| Script | Purpose |
|---|---|
| `fp_01_composition.R` | Cell-type composition statistics and Figure 3 |
| `fp_02_deseq2.R` | DESeq2 models M0–M3 |
| `fp_03_ma_baseline.R` | Figure 4 |
| `fp_04_highlight_trends.R` | Figure 5B |
| `fp_05_slide_figures.py` | Figures 1, 2, and 5A, cropped from the lab slide deck |


## Results

### The data recover known vitiligo biology

As a positive control, I compared baseline lesional with nonlesional skin from the same patients (M0). DESeq2 identified 26 genes (*p*<sub>adj</sub> < 0.1). Fourteen were lower in lesions and dominated by the melanocyte program: *DCT* (log2 fold change −4.38), *TYRP1* (−3.99), *MLANA* (−3.20), *TYR* (−2.52), and *PMEL* (−2.50), together with *KIT*, *MITF*, *EDNRB*, *TRPM1*, and *PAX3*. The twelve genes higher in lesions included the cytotoxic and IFN-γ axis (*IFNG*, *GZMB*, *KIR2DL4*), the chemokines *CXCL13* and *CXCL1*, and the plasma-cell genes *MZB1* and *TNFRSF17* (Figure 2). In the Xenium images, nonlesional epidermis has melanocytes along the basal layer, whereas lesional epidermis has none, with CD8⁺ T cells at the dermal–epidermal junction (Figure 2). Melanocyte loss and cytotoxic inflammation are the defining features of vitiligo, so these results support the segmentation, cell typing, and pseudobulk approach.

![Figure 2. Baseline nonlesional vs lesional skin](output/figures/final_project/fig2_xenium_NL_vs_LE.png)

**Figure 2. Baseline nonlesional vs lesional skin.** Xenium images of a nonlesional (left) and lesional (right) biopsy at baseline. Boxed regions are enlarged below; melanocytes are green and CD8⁺ T cells red. Center: MA plot of DESeq2 model M0 (lesional vs nonlesional, 11 patient pairs). Labeled genes have *p*<sub>adj</sub> < 0.1; red marks genes expected from vitiligo biology.

### Baseline melanocytes predict response

Of the 22 cell types, melanocytes differed most between responders and non-responders before treatment (Figure 3A). They made up 0.30% of lesional cells in responders and 0.01% in non-responders (medians), an 18-fold difference in mean proportion (*p* = 0.025). This difference did not survive correction for 22 cell types (FDR = 0.45). CD8⁺ T cells (*p* = 0.47), Tregs (*p* = 0.31), and TRM cells (*p* = 0.31) did not differ at baseline. The four patients with the most melanocytes all responded, and every non-responder had fewer than 0.1%. One responder, SID06, had almost no detectable melanocytes (0.02%), so residual melanocytes are not required for response.

Responder biopsies were about twice as large as non-responder biopsies (median 10,115 vs 5,056 cells; Wilcoxon *p* = 0.009).

![Figure 3. Lesional cell-type composition](output/figures/final_project/fig3_composition.png)

**Figure 3. Lesional cell-type composition.** (A) Baseline proportions of the four prespecified cell types in responders (R) and non-responders (NR); *p*-values are unadjusted. (B) Melanocyte and CD8⁺ T-cell proportions at each visit; thin lines are individual patients and thick lines are group medians.

### Baseline gene expression differences

At baseline, 16 genes differed between responders and non-responders (M1; Figure 4), and 14 of them were higher in responders. They fall into three groups:
- **Pigment genes** (*DCT*, *TYRP1*, *MLANA*, *PMEL*; log2 fold change 2.3–3.8): these mirror the higher melanocyte content of responder lesions.
- **Dermal and extracellular-matrix genes** (*SFRP2*, *MFAP4*, *MMP2*, *FBLN1*, *COL6A2*, *CES1*, *LEPR*): these are expressed mainly by fibroblasts. Responder biopsies were larger and contained proportionally more fibroblasts (median 14.6% vs 10.4%), so these differences may reflect how much dermis was sampled rather than biology.
- **Candidate biomarkers** (*LSAMP*, *ACKR3*, *WNT16*; log2 fold change 1.2–1.6): these are not classic melanocyte or fibroblast markers, but whether they reflect differences in tissue composition was not tested here.

The two genes higher in non-responders were the metallothionein *MT1X* (−1.63) and the sterol regulator *INSIG1* (−1.91).

![Figure 4. Baseline differential expression, responders vs non-responders](output/figures/final_project/fig4_MA_baseline_R_vs_NR.png)

**Figure 4. Baseline differential expression, responders vs non-responders.** MA plot of DESeq2 model M1 (week-0 lesional pseudobulk, 6 R vs 5 NR). Blue points and labels are genes with *p*<sub>adj</sub> < 0.1; positive values are higher in responders.

### Response to treatment

Across all patients, 24 genes changed in lesional skin between week 0 and week 24 (M2), and none changed by week 12. The 16 genes that fell included cytotoxic and IFN-γ-driven genes (*CXCL11*, −2.27; *KLRC1*, −1.71; *IFNG*, −1.16; *TBX21*; *CD8A*, −0.90) and the chemokines *CXCL1*, *CXCL2*, *CXCL3*, *CXCL8*, and *CXCL13*. The eight that rose were mostly dermal collagens (*COL6A1*–*3*, *COL5A2*) and *THBS2*. When the groups were modeled separately (M3), non-responders accounted for most of this change: 69 genes changed in non-responders, including drops in *CXCL11* (−3.74), *CXCL8* (−3.34), *IL6* (−2.81), *FOXP3*, and *CTLA4*. In responders, no gene reached significance, and no gene changed significantly differently between the two groups.

CD8⁺ T-cell proportions followed different paths in the two groups (Figure 3B). In responders, the median fell from 0.64% at week 0 to 0.35% at week 24. In non-responders, it rose from 0.31% to 0.91%. The mixed model found this divergence at week 24 (timepoint × response estimate −1.61 on the logit scale, *p* = 0.053), which is a trend that does not reach conventional significance. SID02 (responder) and SID14 (non-responder) illustrate the two patterns (Figure 5). SID02's CD8⁺ T cells declined steadily (−0.21 percentage points at week 12, −0.33 at week 24), and by week 24 melanocytes had reappeared along the basal epidermis. SID14's CD8⁺ T cells dipped at week 12 (−0.66) and then rose above baseline by week 24 (+0.47), with many CD8⁺ T cells clustered at and within the epidermis. The faint lines in Figure 5B show that the cohort is heterogeneous: at least one responder gained CD8⁺ T cells, and one non-responder lost them.

![Figure 5A. Xenium images of a responder and a non-responder](output/figures/final_project/fig5a_xenium_SID02_SID14.png)

![Figure 5B. Change in CD8 T-cell proportion](output/figures/final_project/fig5b_CD8_trend_SID02_SID14.png)

**Figure 5. CD8⁺ T cells in a responder and a non-responder.** (A) Xenium images of lesional skin at weeks 0 and 24 from SID02 (responder, left) and SID14 (non-responder, right); melanocytes are green and CD8⁺ T cells red, with distances to the epidermis measured manually. (B) Change in lesional CD8⁺ T-cell proportion from week 0. SID02 and SID14 are bold; all other patients with a week-0 biopsy are shown faintly.

## Discussion

Comparing lesional with nonlesional skin recovered the expected features of vitiligo, with pigment genes lost and cytotoxic and IFN-γ genes gained. This supports the use of these data to study treatment response.

The clearest baseline difference was in melanocytes. Before treatment, responder lesions still contained melanocytes and expressed pigment genes, whereas non-responder lesions had almost none. This fits the view that repigmentation depends on a reservoir of melanocytes that nbUVB can expand (Goldstein et al. 2015). The signal did not survive correction across all cell types, and one responder (SID06) had almost no melanocytes, so residual melanocytes may help response but are not required.

During treatment, CD8⁺ T cells tended to decline in responders and rise in non-responders, as SID02 and SID14 illustrate. Unexpectedly, non-responders also showed most of the gene-expression change, including falling chemokine and IFN-γ genes, while responders showed none. One explanation is that non-responders started with more inflammation to lose, yet CD8⁺ T cells remained in the lesion.

This study has important limitations. With 6 responders and 5 non-responders, it has little power, and the CD8⁺ T-cell trend did not reach significance. Responder biopsies were also about twice as large, so the dermal genes that differed at baseline may reflect how much tissue was sampled. Finally, lesions contained few CD8⁺ T cells, which made their counts noisy. Larger cohorts and independent patients will be needed to test whether baseline melanocytes predict nbUVB response.

## References

Bates D, Mächler M, Bolker B, Walker S. 2015. Fitting linear mixed-effects models using lme4. *J Stat Softw* **67**: 1–48.

Benjamini Y, Hochberg Y. 1995. Controlling the false discovery rate: a practical and powerful approach to multiple testing. *J R Stat Soc Series B Stat Methodol* **57**: 289–300.

Frisoli ML, Essien K, Harris JE. 2020. Vitiligo: mechanisms of pathogenesis and treatment. *Annu Rev Immunol* **38**: 621–648.

Goldstein NB, Koster MI, Hoaglin LG, Spoelstra NS, Kechris KJ, Robinson SE, Robinson WA, Roop DR, Norris DA, Birlea SA. 2015. Narrow band ultraviolet B treatment for human vitiligo is associated with proliferation, migration, and differentiation of melanocyte precursors. *J Invest Dermatol* **135**: 2068–2076.

Janesick A, Shelansky R, Gottscho AD, Wagner F, Williams SR, Rouault M, Beliakoff G, Morrison CA, Oliveira MF, Sicherman JT, et al. 2023. High resolution mapping of the tumor microenvironment using integrated single-cell, spatial and in situ analysis. *Nat Commun* **14**: 8353.

Komen L, da Graça V, Wolkerstorfer A, de Rie MA, Terwee CB, van der Veen JPW. 2015. Vitiligo Area Scoring Index and Vitiligo European Task Force assessment: reliable and responsive instruments to measure the degree of depigmentation in vitiligo. *Br J Dermatol* **172**: 437–443.

Korsunsky I, Millard N, Fan J, Slowikowski K, Zhang F, Wei K, Baglaenko Y, Brenner M, Loh PR, Raychaudhuri S. 2019. Fast, sensitive and accurate integration of single-cell data with Harmony. *Nat Methods* **16**: 1289–1296.

Kuznetsova A, Brockhoff PB, Christensen RHB. 2017. lmerTest package: tests in linear mixed effects models. *J Stat Softw* **82**: 1–26.

Love MI, Huber W, Anders S. 2014. Moderated estimation of fold change and dispersion for RNA-seq data with DESeq2. *Genome Biol* **15**: 550.

Mohammad TF, Al-Jamal M, Hamzavi IH, Harris JE, Leone G, Cabrera R, Lim HW, Pandya AG, Esmat SM. 2017. The Vitiligo Working Group recommendations for narrowband ultraviolet B light phototherapy treatment of vitiligo. *J Am Acad Dermatol* **76**: 879–888.

Rodrigues M, Ezzedine K, Hamzavi I, Pandya AG, Harris JE. 2017. New discoveries in the pathogenesis and classification of vitiligo. *J Am Acad Dermatol* **77**: 1–13.

Stringer C, Wang T, Michaelos M, Pachitariu M. 2021. Cellpose: a generalist algorithm for cellular segmentation. *Nat Methods* **18**: 100–106.

Traag VA, Waltman L, van Eck NJ. 2019. From Louvain to Leiden: guaranteeing well-connected communities. *Sci Rep* **9**: 5233.

Wolf FA, Angerer P, Theis FJ. 2018. SCANPY: large-scale single-cell gene expression data analysis. *Genome Biol* **19**: 15.

Yang Q, Zhang G, Su M, Leung G, Lui H, Zhou P, Wu Y, Zhou J, Xu J, Zhang X, Zhou Y. 2021. Vitiligo skin biomarkers associated with favorable therapeutic response. *Front Immunol* **12**: 613031.
