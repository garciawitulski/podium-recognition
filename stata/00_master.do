* 00_master.do - runs every step in order
* Run it from the folder of the repository (cd there first), after 00_setup.do. Requires Stata 15 or later.
* Step 01 reads the release from data/raw/ and rebuilds the two files of data/. The other steps read only those files:
* to run them without the release, type   global SKIP_BUILD 1   before this do-file.
* Each step writes its log to logs/, its estimates to output/ and its tables to tables/. R/figures.R draws the figures.
version 15
clear all
set more off
global ROOT "`c(pwd)'"
global ROOT = subinstr("$ROOT", "\", "/", .)
if "$WORK" == "" global WORK "$ROOT/data/derived"
if "$OPL" == "" global OPL "$ROOT/data/raw/openpowerlifting-latest.zip"
foreach d in "$ROOT/logs" "$ROOT/output" "$ROOT/tables" "$WORK" {
    capture mkdir "`d'"
}
if "$SKIP_BUILD" == "1" {
    foreach f in pairs podium {
        capture confirm file "$ROOT/data/`f'.dta"
        if _rc {
            quietly cd "$ROOT/data"
            unzipfile `f'.zip
            quietly cd "$ROOT"
        }
    }
}
else do "$ROOT/stata/run_step.do" 01_build
foreach s in 02_main 03_validity 04_robustness 05_dynamics 06_next_year 07_heterogeneity 08_boundaries 09_figure_data ///
    10_text_numbers {
    do "$ROOT/stata/run_step.do" `s'
}
