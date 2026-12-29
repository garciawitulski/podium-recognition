# Missing the Podium: Symbolic Recognition and Persistence in Amateur Competition

Christian García-Witulski · Pontificia Universidad Católica Argentina

Replication files for the article. [Stata analysis](stata) · [Figures](R) · [Estimates](output) · [Tables](tables) · [Data](data)

## Contents

| Folder | What it holds |
| --- | --- |
| [`stata/`](stata) | Analysis in Stata: data construction, main estimates, validity of the design, robustness, dynamics, the following year, heterogeneity and the boundaries between places. |
| [`R/`](R) | Figures drawn in R from the estimates of the Stata steps. |
| [`data/`](data) | The two files that the analysis reads, built from the OpenPowerlifting release. |
| [`output/`](output) | Estimates of the Stata steps, one CSV file per table or figure. |
| [`tables/`](tables), [`figures/`](figures) | Tables in LaTeX and figures as PDF and PNG, as written by the code. |

## Stata analysis

The analysis runs in Stata 15 or later. Set the working directory to the folder of the repository and run

```stata
do stata/00_setup.do
global SKIP_BUILD 1
do stata/00_master.do
```

`00_setup.do` installs `ftools` and `reghdfe`, and `stata/ado/` holds version 9.2.0 of `rdrobust`, which runs in Stata 15. `00_master.do` runs the steps in order from the files in `data/`; each step writes its log to `logs/`, its estimates to `output/` and its tables to `tables/`. The run takes about six minutes in Stata/MP with four cores.

To rebuild `data/` as well, save the [OpenPowerlifting release of 28 November 2026](https://openpowerlifting.gitlab.io/opl-csv/bulk-csv.html) as `data/raw/openpowerlifting-latest.zip` and run `do stata/00_master.do` without the second line, which adds about seven minutes.

## Figures

The figures need the R packages `ggplot2` and `patchwork`. From the folder of the repository, run

```sh
Rscript R/figures.R
```

## Tables and figures of the article

| Article | Code |
| --- | --- |
| Tables 1 and 2 | `stata/02_main.do` |
| Table 3 and Appendix Table A.1 | `stata/03_validity.do` |
| Table 4, Figure 3 and Appendix Table A.2 | `stata/04_robustness.do` |
| Figure 4 and Appendix Table A.3 | `stata/05_dynamics.do` |
| Tables 5 and 6 | `stata/06_next_year.do` |
| Appendix Tables A.4 and A.5 | `stata/07_heterogeneity.do` |
| Tables 7 and 8 and Figure 5 | `stata/08_boundaries.do` |
| Figures 1 and 2 and Appendix Figure A.1 | `stata/09_figure_data.do` |
| Other numbers in the text | `stata/10_text_numbers.do` and `output/release_counts.csv` |

`R/figures.R` draws all the figures.

## Data

`data/pairs.zip` holds the lifters at adjacent places of the same contest, from 1st and 2nd to 6th and 7th place. `data/podium.zip` holds the lifters placed 3rd and 4th in contests that were tied or decided by up to 3% of the total, with what they do in the following year. Every variable has a label. Lifters are identified by a number that replaces their name.

The files use data from the OpenPowerlifting project, https://www.openpowerlifting.org, which contributes its data to the public domain. A copy of the data is available at https://gitlab.com/openpowerlifting/opl-data.
