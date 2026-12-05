#!/usr/bin/env python3
"""EE282 final project: crop presentation panels (study design, Xenium images) into report figures.

Source: the lab's slide deck exported to PDF (pages 2-5). Xenium images were exported from
Xenium Explorer (DAPI-segmented cells; melanocyte transcripts DCT/MLANA/TYR/TYRP1 in green,
CD8 T-cell transcripts CD8A/CD3E/CD3D in red).

Usage: python3 code/scripts/fp_05_slide_figures.py [SLIDES_PDF]
Output: output/figures/final_project/fig1_study_design.png
        output/figures/final_project/fig2_xenium_NL_vs_LE.png
        output/figures/final_project/fig5a_xenium_SID02_SID14.png
"""
import os
import sys
from pathlib import Path

import fitz  # PyMuPDF
from PIL import Image, ImageDraw, ImageFont

PDF = Path(sys.argv[1] if len(sys.argv) > 1 else
           Path.home() / "Downloads/Prospective_Study_of_Vitiligo_Phototherapy_with_Spatial_Transcriptomics.pdf")
OUT = Path(os.environ.get("REPO", ".")) / "output/figures/final_project"
OUT.mkdir(parents=True, exist_ok=True)
DPI = 200  # pages render at 2666 x 1500 px


def page(n):
    pix = fitz.open(PDF)[n - 1].get_pixmap(dpi=DPI)
    return Image.frombytes("RGB", (pix.width, pix.height), pix.samples)


# crop boxes (left, top, right, bottom) in pixels at 200 dpi, chosen by eye to drop slide titles
design = page(2).crop((0, 125, 2666, 1500))
design.save(OUT / "fig1_study_design.png")

nl_le = page(3).crop((0, 84, 2666, 1500))
nl_le.save(OUT / "fig2_xenium_NL_vs_LE.png")

sid02 = page(4).crop((0, 250, 770, 1485))   # Xenium images only, Wk0 (top) and Wk24 (bottom)
# SID14: the slide title overlaps the "Vitiligo Week 0" label, so crop below it and redraw the label
sid14_img = page(5).crop((0, 142, 856, 1500))
sid14 = Image.new("RGB", (sid14_img.width, sid14_img.height + 60), "white")
sid14.paste(sid14_img, (0, 60))
font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 48)
ImageDraw.Draw(sid14).text((112, 4), "Vitiligo Week 0", fill="black", font=font)
h = max(sid02.height, sid14.height)
sid02 = sid02.resize((round(sid02.width * h / sid02.height), h), Image.LANCZOS)
sid14 = sid14.resize((round(sid14.width * h / sid14.height), h), Image.LANCZOS)
gap = 40
both = Image.new("RGB", (sid02.width + gap + sid14.width, h), "white")
both.paste(sid02, (0, 0))
both.paste(sid14, (sid02.width + gap, 0))
both.save(OUT / "fig5a_xenium_SID02_SID14.png")

for f in ["fig1_study_design.png", "fig2_xenium_NL_vs_LE.png", "fig5a_xenium_SID02_SID14.png"]:
    print("wrote", OUT / f, Image.open(OUT / f).size)
