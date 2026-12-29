* 03_validity.do - Table 3 (validity of the design) and Table A.1 (further checks of the identification)
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"

* ---------------------------------------------------------------- Table 3
tab_open table3_validity lcc "Validity of the regression discontinuity design" tab:valid
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str20 panel str60 row double(estimate se n)
load_pairs 3
gen byte near = margin != 0 & abs(mpct) <= 2
gen byte first_meet = 100 * pd_m
local prev_dots "Previous-meet DOTS (points)"
local age "Age (years)"
local bodyweight "Bodyweight (kg)"
local first_meet "First meet (percentage points)"
tab_row "\multicolumn{3}{l}{\textit{Panel A. Pre-determined characteristics at the cutoff}}"
foreach v in prev_dots age bodyweight first_meet {
    podreg `v' if near, column(5) rv(mpct) unadjusted
    post res ("balance") ("``v''") (r(b)) (r(se)) (r(n))
    tab_est "\quad ``v''" `r(b)' `r(se)' `r(n)'
}
tab_row "\multicolumn{3}{l}{\textit{Panel B. Competes again within 12 months at other cutoffs}}"
local boundary2 "2nd vs 3rd place (both on the podium)"
local boundary3 "3rd vs 4th place (podium boundary)"
local boundary4 "4th vs 5th place (both off the podium)"
forvalues k = 2/4 {
    load_pairs `k'
    podreg ret365 if margin != 0 & abs(mpct) <= 2, column(5) rv(mpct)
    post res ("boundary") ("`boundary`k''") (r(b)) (r(se)) (r(n))
    tab_est "\quad `boundary`k''" `r(b)' `r(se)' `r(n)'
}
tab_row "\multicolumn{3}{l}{\textit{Panel C. Excluding the closest contests}}"
load_pairs 3
podreg ret365 if abs(margin) > 2.5 & abs(mpct) <= 2, column(5) rv(mpct)
post res ("closest excluded") ("Margins of 2.5 kg or less excluded") (r(b)) (r(se)) (r(n))
tab_est "\quad Margins of 2.5 kg or less excluded" `r(b)' `r(se)' `r(n)'
res_close table3_validity
tab_close "Panel A regresses each pre-determined characteristic on the podium indicator with the margin terms and contest fixed effects, without other covariates, within 2\% of the cutoff; previous-meet DOTS excludes first meets and age excludes lifters without a recorded age, so each row keeps contests in which both lifters have the characteristic. Panel B repeats column (5) of Table~\ref{tab:main}, Panel A, at the boundaries between 2nd and 3rd place and between 4th and 5th place, where the podium does not change; estimates in percentage points. Panel C drops contests decided by 2.5 kg or less. $SENOTE"

* ---------------------------------------------------------------- Table A.1
tab_open tableA1_identification lcc "Further checks of the identification" tab:ident "\small"
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str40 block str60 row double(estimate se p n)

* difference in discontinuities: the boundaries 2nd-3rd, 3rd-4th and 4th-5th in one regression
quietly use if inrange(k, 2, 4) using "$ROOT/data/pairs.dta", clear
derive
keep if margin != 0 & abs(mpct) <= 2 & !missing(ret365)
bysort k cid: keep if _N == 2
egen long contest = group(k cid)
local terms
forvalues k = 2/4 {
    gen double d`k' = (k == `k') * podium
    gen double m`k' = (k == `k') * mpct
    gen double dm`k' = d`k' * mpct
    local terms `terms' d`k' m`k' dm`k'
}
quietly reghdfe ret365 `terms' $CONTROLS, absorb(contest) vce(cluster id cid) keepsingletons
local n = _N
local diff1 "d3 - d2"
local diff2 "d3 - d4"
local diff3 "d3 - 0.5 * d2 - 0.5 * d4"
local name1 "Podium boundary minus 2nd/3rd boundary"
local name2 "Podium boundary minus 4th/5th boundary"
local name3 "Podium boundary minus mean of placebo boundaries"
tab_row "\multicolumn{3}{l}{\textit{Difference in discontinuities (stacked boundaries)}}"
forvalues i = 1/3 {
    quietly lincom `diff`i''
    local b = r(estimate)
    local se = r(se)
    post res ("difference in discontinuities") ("`name`i''") (`b') (`se') (.) (`n')
    tab_est "\quad `name`i''" `b' `se' `n'
}

load_podium
gen byte near = margin != 0 & abs(mpct) <= 2
tab_row "\multicolumn{3}{l}{\textit{Placebo outcome}}"
podreg prev12 if near, column(5) rv(mpct) unadjusted
post res ("placebo outcome") ("Competed in the 12 months before the contest") (r(b)) (r(se)) (.) (r(n))
tab_est "\quad Competed in the 12 months before the contest" `r(b)' `r(se)' `r(n)'

* contests in which neither lifter had another entry at the meet, and contests whose places run 1, 2, 3...
bysort cid: egen byte single = total(near & n_entries == 1)
tab_row "\multicolumn{3}{l}{\textit{Sample}}"
podreg ret365 if near & single == 2, column(5) rv(mpct)
post res ("sample") ("Both lifters with a single entry at the meet") (r(b)) (r(se)) (.) (r(n))
tab_est "\quad Both lifters with a single entry at the meet" `r(b)' `r(se)' `r(n)'
podreg ret365 if near & complete, column(5) rv(mpct)
post res ("sample") ("Contests with a complete sequence of places") (r(b)) (r(se)) (.) (r(n))
tab_est "\quad Contests with a complete sequence of places" `r(b)' `r(se)' `r(n)'

* final attempts: the total that the 4th-placed lifter would have reached with a missed third deadlift, and the total of the
* 3rd-placed lifter without the third deadlift. Differences below 5 grams are rounding in the conversion of pounds
gen double best12 = max(cond(deadlift1 > 0, deadlift1, .), cond(deadlift2 > 0, deadlift2, .))
gen byte attempts = event == "SBD":event & !missing(deadlift3, best12, best3deadlift) & deadlift3 != 0
gen double total_if = cond(deadlift3 < 0, total - best3deadlift + max(best3deadlift, abs(deadlift3)), total)
gen double total_without = cond(deadlift3 > 0 & abs(deadlift3 - best3deadlift) < 0.005, total - best3deadlift + best12, total)
bysort cid (podium): gen byte both = _N == 2 & near & attempts[1] & attempts[_N]
by cid: gen byte missed_4th = both & deadlift3[1] < 0 & total_if[1] > total[2] + 0.005
by cid: gen byte needed_3rd = both & deadlift3[2] > 0 & total_without[2] < total[1] - 0.005
gen byte final = missed_4th | needed_3rd
tab_row "\multicolumn{3}{l}{\textit{Final attempts (full-power contests with attempt data)}}"
local sample1 "both & final"
local sample2 "both & !final"
local sample3 "missed_4th"
local name1 "Order decided by a final deadlift attempt"
local name2 "Order settled before the final deadlift attempts"
local name3 "4th place missed a podium-winning final deadlift"
forvalues i = 1/3 {
    podreg ret365 if near & `sample`i'', column(5) rv(mpct)
    post res ("final attempts") ("`name`i''") (r(b)) (r(se)) (.) (r(n))
    tab_est "\quad `name`i''" `r(b)' `r(se)' `r(n)'
}

* local randomization: 20,000 random reassignments of the podium within contests
bysort cid (podium): gen double diff = ret365[2] - ret365[1] if _n == 1 & _N == 2
set seed 20261217
sort cid podium
tab_row "\multicolumn{3}{l}{\textit{Local randomization (difference in means within contests, pp)}}"
tab_row " & Difference & Contests"
local window1 "margin != 0 & abs(mpct) <= 0.25"
local window2 "margin != 0 & abs(mpct) <= 0.5"
local window3 "margin != 0 & abs(mpct) <= 1"
local window4 "margin == 0"
local name1 "Margin within 0.25\%"
local name2 "Margin within 0.5\%"
local name3 "Margin within 1.0\%"
local name4 "Tied totals"
forvalues i = 1/4 {
    gen byte in_window = `window`i'' & !missing(diff)
    mata: randomization("diff", "in_window", 20000)
    local b = r(diff)
    local p = r(p)
    local n = r(n)
    drop in_window
    post res ("local randomization") ("`name`i''") (`b') (.) (`p') (`n')
    tab_row "\quad `name`i'' & @`=strtrim(string(`b', "%9.2f"))'@ & `=strtrim(string(`n', "%12.0fc"))'"
    if `p' < 0.0005 tab_row " & [@<@0.001] &"
    else tab_row " & [`=strtrim(string(`p', "%9.3f"))'] &"
}

* standard error of the main estimate with other clusters
podreg ret365 if near, column(5) rv(mpct)
local se_both = r(se)
gen byte used = near & !missing(ret365)
bysort cid: egen byte both_used = total(used)
foreach c in id cid {
    quietly reghdfe ret365 podium c.mpct c.mpct#c.podium $CONTROLS if used & both_used == 2, absorb(cid) vce(cluster `c') ///
        keepsingletons
    local se_`c' = _se[podium]
}
tab_row "\multicolumn{3}{l}{\textit{Standard error of the main estimate by clustering level}}"
tab_row "\quad Lifter only & @(`=strtrim(string(`se_id', "%9.2f"))')@ &"
tab_row "\quad Contest only & @(`=strtrim(string(`se_cid', "%9.2f"))')@ &"
tab_row "\quad Lifter and contest (two-way, main) & @(`=strtrim(string(`se_both', "%9.2f"))')@ &"
post res ("clustering") ("Lifter only") (.) (`se_id') (.) (.)
post res ("clustering") ("Contest only") (.) (`se_cid') (.) (.)
post res ("clustering") ("Lifter and contest") (.) (`se_both') (.) (.)
res_close tableA1_identification
tab_close "Rows report the podium coefficient of column (5) of Table~\ref{tab:main}, Panel A, or its variant. The difference in discontinuities stacks the pairs at the boundaries between 2nd and 3rd, 3rd and 4th, and 4th and 5th place within 2\%, with boundary-specific slopes and podium indicators, common controls and fixed effects for each contest and boundary. The placebo outcome omits the controls. A final deadlift decides the order when the lifter placed 4th missed a third attempt that would have taken the podium or the lifter placed 3rd needed a successful third attempt to stay ahead. Local randomization compares the two lifters of each contest and reports in brackets the two-sided randomization @p@-value from 20,000 random reassignments of the podium within contests \citep{cattaneo2015}. $SENOTE"
