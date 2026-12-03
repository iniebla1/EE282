# Homework 4

All analyses use the *Drosophila melanogaster* genome from the current FlyBase release (**r6.69**), downloaded from
<https://s3ftp.flybase.org/genomes/Drosophila_melanogaster/current/>.
On 2026-12-03 the `current/` directory still listed `dmel-all-chromosome-r6.69.fasta.gz`, with the same MD5 (`bfa02cd8cead5a2be98b5b416aea89b4`) as the file used in Homework 3.

## Scripts

| Script | Purpose |
|---|---|
| [`code/scripts/hw4_genome_summary.sh`](code/scripts/hw4_genome_summary.sh) | Download and verify the genome FASTA, split it at 100 kb, and summarize each partition |
| [`code/scripts/hw4_genome_plots.sh`](code/scripts/hw4_genome_plots.sh) | Get the length and GC% of each sequence, then make the three plots for each partition |
| [`code/scripts/hw4_histograms.R`](code/scripts/hw4_histograms.R) | Length and GC% histograms (called by `hw4_genome_plots.sh`) |

## Software environment

The tools come from the Homework 3 conda environment (`bioawk`, `ucsc-fasize` from bioconda). The histograms use R with `ggplot2`, and the cumulative plots use the class `plotCDF` utility.

```bash
conda activate ee282
bash code/scripts/hw4_genome_summary.sh   # Part 1
bash code/scripts/hw4_genome_plots.sh     # Part 2
```

Both scripts are run from the repository root. The downloaded and partitioned FASTA files go to `data/raw/` and `data/processed/`, and the figures go to `output/figures/`.

---

## Part 1: Summarize Partitions of a Genome Assembly

**File:** `dmel-all-chromosome-r6.69.fasta.gz`
**Script:** [`code/scripts/hw4_genome_summary.sh`](code/scripts/hw4_genome_summary.sh)

### Partitioning the genome

`bioawk -c fastx` reads each FASTA record as named fields (`$name`, `$seq`). Each record is written out again as FASTA to one of two files, depending on whether its length is at most 100,000 bp:

```bash
bioawk -c fastx 'length($seq) <= 100000 { print ">"$name"\n"$seq }' "$RAW/$FILE" > "$PROC/dmel_le100kb.fasta"
bioawk -c fastx 'length($seq) >  100000 { print ">"$name"\n"$seq }' "$RAW/$FILE" > "$PROC/dmel_gt100kb.fasta"
```

### Calculating the summaries

As in Homework 3, `faSize` reports the totals for each partition on its first line, and `awk` pulls out the three values:

```bash
for part in le100kb gt100kb; do
    faSize "$PROC/dmel_${part}.fasta" | awk 'NR==1 {
        printf "Total number of nucleotides: %s\n", $1
        printf "Total number of Ns:          %s\n", substr($3, 2)
        printf "Total number of sequences:   %s\n", $(NF-4)
    }'
done
```

### Results

| Summary | ≤ 100 kb | > 100 kb |
|---|---:|---:|
| Total number of nucleotides | **6,178,042** | **137,547,960** |
| Total number of Ns | **662,593** | **490,385** |
| Total number of sequences | **1,863** | **7** |

**Check:** each row adds up to the whole-genome totals from Homework 3: 6,178,042 + 137,547,960 = 143,726,002 nucleotides; 662,593 + 490,385 = 1,152,978 Ns; 1,863 + 7 = 1,870 sequences.

The 7 sequences over 100 kb are the assembled chromosome arms (2L, 2R, 3L, 3R, 4, X, Y). They contain **95.7%** of the nucleotides, and only **0.36%** of their bases are N. The 1,863 small sequences are unplaced or unlocalized scaffolds that make up only 4.3% of the genome but contain **57%** of all Ns: **10.7%** of their bases are N. This fits small scaffolds coming mostly from repetitive, hard-to-assemble regions such as heterochromatin.

---

## Part 2: Plots for Each Partition

**Script:** [`code/scripts/hw4_genome_plots.sh`](code/scripts/hw4_genome_plots.sh)

### Sequence length and GC content in one pass

One `bioawk` pass over each partition records each sequence's length and GC content (lengths and GC% computed together, as the hint suggests):

```bash
bioawk -c fastx '{
    s = toupper($seq)
    n = gsub(/N/, "", s)           # number of Ns (removed from s)
    gcn = gsub(/[GC]/, "", s)      # number of G + C
    acgt = length($seq) - n
    printf "%s\t%d\t%d\t%s\t%.4f\n", $name, length($seq), n,
           (acgt > 0 ? sprintf("%.4f", 100 * gcn / acgt) : "NA"), 100 * gc($seq)
}' "$PROC/dmel_${part}.fasta" > "$PROC/hw4_${part}_len_gc.tsv"
```

**Why not just use `gc()`?** A quick test shows that `bioawk`'s `gc()` divides by the **full sequence length, including Ns**:

```bash
$ printf ">a\nGGCCAATT\n>b\nGGCCNNNN\n" | bioawk -c fastx '{print $name, gc($seq)}'
a   0.5
b   0.5      # real GC of the non-N bases is 100%
```

Sequences with many gaps would therefore look AT-rich. For **87** of the small scaffolds, `gc()` differs from the true GC% by more than 5 percentage points. For example, `2Cen_mapped_Scaffold_43_D1668` is 44% N, and `gc()` gives 22.5% where the true value is 40.5%. The plots therefore use **GC / (A + C + G + T)**. The `gc()` value is kept in the last column of the table for comparison.

The histograms are drawn by [`code/scripts/hw4_histograms.R`](code/scripts/hw4_histograms.R) with `ggplot2`:

```r
# length: log10 x-axis
ggplot(d, aes(length)) + geom_histogram(bins = cfg$len_bins) + scale_x_log10()
# GC%
ggplot(d, aes(gc)) + geom_histogram(binwidth = cfg$gc_binwidth)
```

| Partition | Length bins | GC% bin width | Why |
|---|---|---|---|
| ≤ 100 kb (n = 1,863) | 40 (log10 scale) | 1% | Enough sequences for fine bins; the log scale spreads out 544 bp to 89 kb |
| > 100 kb (n = 7) | 15 (log10 scale) | 0.5% | Only 7 values, so the bins have to be narrow enough to separate the arms |

### 1. Sequence length distribution

| ≤ 100 kb | > 100 kb |
|---|---|
| ![](output/figures/hw4_le100kb_length_hist.png) | ![](output/figures/hw4_gt100kb_length_hist.png) |

**≤ 100 kb:** lengths range from 544 bp to 88,768 bp, with a median of 1,567 bp. Most scaffolds are short, around 1–3 kb, with a long right tail. A small secondary group sits at about 12–15 kb. Even on a log scale the distribution is right-skewed: there are many tiny fragments and only a few scaffolds longer than 20 kb.

**> 100 kb:** the 7 sequences fall into three groups. **Five large arms** are 23–32 Mb (2L, X, 2R, 3L, 3R). **Y** is about 3.7 Mb and **4** is about 1.3 Mb. The large gap between the two partitions (89 kb → 1.3 Mb) shows that the 100 kb cutoff cleanly separates the chromosome-arm assemblies from the leftover scaffolds.

### 2. Sequence GC% distribution

| ≤ 100 kb | > 100 kb |
|---|---|
| ![](output/figures/hw4_le100kb_gc_hist.png) | ![](output/figures/hw4_gt100kb_gc_hist.png) |

**≤ 100 kb:** GC% varies widely, from 3.8% to 63.4% (median 37.6%). The tallest bar is at about 30%, and there are smaller groups at about 55% and 61%. This wide spread is what you'd expect from scaffolds made mostly of repeats (satellite DNA and transposable elements), where one repeat type can push a whole scaffold toward low or high GC.

**> 100 kb:** the GC% values are tightly clustered, from 35.2% to 42.6%. The euchromatic arms (2L, 2R, 3L, 3R, X) are all 41.6–42.6%. The two outliers are the heterochromatin-rich chromosomes: **Y** (39.4%) and the small **chromosome 4** (35.2%), which is known to be AT-rich.

### 3. Cumulative sequence size (largest to smallest)

Sequence lengths are sorted from largest to smallest and passed to the class utility `plotCDF`. This is an R script, copied from `~/bin/plotCDF` on HPC3 to [`code/scripts/plotCDF`](code/scripts/plotCDF). It plots the running total of sequence length against sequence rank, with rank on a log10 axis:

```bash
cut -f2 "$PROC/hw4_${part}_len_gc.tsv" | sort -rn > "$PROC/hw4_${part}_lengths_sorted.txt"
Rscript code/scripts/plotCDF "$PROC/hw4_${part}_lengths_sorted.txt" "$FIG/hw4_${part}_cdf.png"
```

**A limit of `plotCDF`:** the x-axis is fixed at ranks 1–300 (`xticks <- c(1, 3, 10, 30, 100, 300)`). That's fine for the 7 large sequences, but the ≤ 100 kb partition has **1,863** sequences. Its curve gets cut off at about 3.9 Mb, even though the partition totals 6.18 Mb, so about 40% of it isn't shown. [`code/scripts/hw4_plotCDF_fullrange`](code/scripts/hw4_plotCDF_fullrange) is a copy of `plotCDF` with only that line changed, so the axis extends to cover every sequence:

```diff
< xticks <- c(1, 3, 10, 30, 100, 300)
---
> nmax <- max(sapply(dat, nrow))
> xticks <- c(1, 3, 10, 30, 100, 300, 1000, 3000, 10000)
> xticks <- xticks[seq_len(which(xticks >= nmax)[1])]
```

| ≤ 100 kb, full range (`hw4_plotCDF_fullrange`) | > 100 kb (`plotCDF`) |
|---|---|
| ![](output/figures/hw4_le100kb_cdf_fullrange.png) | ![](output/figures/hw4_gt100kb_cdf.png) |

The original `plotCDF` output for ≤ 100 kb, cut off at rank 300, is kept for reference: [`output/figures/hw4_le100kb_cdf.png`](output/figures/hw4_le100kb_cdf.png).

| Cumulative milestone | ≤ 100 kb | > 100 kb |
|---|---|---|
| Largest sequence | 88,768 bp (1.4% of partition) | 32.1 Mb, 3R (23.3%) |
| Half the partition reached at rank | 171 of 1,863 | 3 of 7 |
| N50 | **4,939 bp** | **25.3 Mb** (2R) |
| Top 5 sequences | 6.7% | 96.4% |

**> 100 kb:** the curve rises steeply and levels off almost immediately. The five large arms (3R, 3L, 2R, X, 2L) contain 96.4% of the partition, and the last two sequences (Y and 4) add only a little. This is what a highly contiguous, chromosome-scale assembly looks like: a few very large sequences hold nearly all the bases.

**≤ 100 kb:** the curve rises slowly and steadily across ranks on a log scale, with no sharp jump. No single scaffold contributes much (the largest is 1.4%), and 171 scaffolds are needed to reach half of the 6.18 Mb, giving an N50 of only 4.9 kb. Its y-axis maximum (6.2 Mb) is about 22× smaller than the large partition's (137.5 Mb). Together with the high N content from Part 1, this shows that the small partition is a fragmented collection of leftover, mostly repetitive sequence that the assembly could not place on a chromosome arm.
