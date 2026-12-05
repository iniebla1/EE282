#!/usr/bin/env bash
# EE282 final project driver: stage inputs, then run every analysis and regenerate every figure.
# Usage (from the repository root): bash code/scripts/final_project.sh [SOURCE_ROOT]
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
cd "$REPO"
export REPO

bash code/scripts/final_project_stage_data.sh "${1:-$HOME/Downloads}"
mkdir -p output/reports
Rscript code/scripts/fp_01_composition.R 2>&1 | tee output/reports/fp_01_composition.log
Rscript code/scripts/fp_02_deseq2.R      2>&1 | tee output/reports/fp_02_deseq2.log
Rscript code/scripts/fp_03_ma_baseline.R 2>&1 | tee output/reports/fp_03_ma_baseline.log
Rscript code/scripts/fp_04_highlight_trends.R 2>&1 | tee output/reports/fp_04_highlight_trends.log
python3 -I code/scripts/fp_05_slide_figures.py 2>&1 | tee output/reports/fp_05_slide_figures.log
echo "done: figures in output/figures/final_project, tables in output/tables/final_project"
