#!/usr/bin/env bash
# Stage the inputs for the EE282 final project into data/raw/final_project/.
#
# The inputs are de-identified but unpublished clinical-study data, so they are
# gitignored and never committed to this public repository. They are produced upstream by the
# lab pipeline (Cellpose nucleus segmentation -> xeniumranger -> Harmony/Leiden clustering ->
# pseudobulk export).
#
# Usage: bash code/scripts/final_project_stage_data.sh [SOURCE_ROOT]
#   SOURCE_ROOT defaults to ~/Downloads (where the lab pipeline wrote its outputs).
set -euo pipefail

SRC=${1:-"$HOME/Downloads"}
REPO=$(cd "$(dirname "$0")/../.." && pwd)
DEST="$REPO/data/raw/final_project"
mkdir -p "$DEST"

# 1. pseudobulk counts (gene x patient-condition-timepoint-celltype) + metadata + shared gene panel
PB="$SRC/clustered_study_nucleus/pseudobulk"
cp "$PB/pseudobulk_counts_biopsy_x_celltype.csv.gz" "$DEST/"
cp "$PB/pseudobulk_metadata_biopsy_x_celltype.csv"  "$DEST/"
cp "$PB/panel_genes.txt"                            "$DEST/"

# 2. clinical outcome table (% change in total VASI, Wk0 -> Wk24) is written by hand from the
#    study source sheet; only study ID, response group and % change are kept.
if [[ ! -s "$DEST/tvasi_response.csv" ]]; then
  echo "NOTE: $DEST/tvasi_response.csv is missing; create it (columns: patient,response,pct_tvasi_change)" >&2
fi

# checksums so the analysis inputs can be verified later
( cd "$DEST" && shasum -a 256 *.csv *.csv.gz *.txt > input_sha256.txt )
ls -lh "$DEST"
