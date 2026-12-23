* 08_boundaries.do - Table 11 (jump at each boundary between places), Table 12 (value of the medal) and the estimates of Figure 5
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
local boundary1 "1st/2nd"
local boundary2 "2nd/3rd"
local boundary3 "3rd/4th"
local boundary4 "4th/5th"
local boundary5 "5th/6th"
local boundary6 "6th/7th"
local kind1 "winning"
local kind2 "medal colour"
local kind3 "medal"
local kind4 "rank only"
local kind5 "rank only"
local kind6 "rank only"

* ---------------------------------------------------------------- Table 11
* each boundary, in all contests and in contests with at least seven ranked lifters
res_open byte k str10 boundary str20 changes str10 sample double(estimate se n contests base)
forvalues k = 1/6 {
    load_pairs `k'
    keep if margin != 0 & abs(mpct) <= 2
    podreg ret365, column(5) rv(mpct)
    post res (`k') ("`boundary`k''") ("`kind`k''") ("all") (r(b)) (r(se)) (r(n)) (r(contests)) (r(base))
    foreach s in b se n contests {
        local `s'`k' = r(`s')
    }
    podreg ret365 if n_c >= 7, column(5) rv(mpct)
    post res (`k') ("`boundary`k''") ("`kind`k''") ("seven") (r(b)) (r(se)) (r(n)) (r(contests)) (r(base))
}
res_close table11_boundaries

* the six boundaries in one regression; each contrast is three times the difference in the table and is divided by three
local contrast1 "d4 + d5 + d6"
local contrast2 "3 * d3 - d4 - d5 - d6"
local contrast3 "3 * d2 - d4 - d5 - d6"
local contrast4 "3 * d1 - d4 - d5 - d6"
local name1 "Mean jump at 4th/5th, 5th/6th and 6th/7th"
local name2 "Medal (3rd/4th) minus rank-only mean"
local name3 "Medal colour (2nd/3rd) minus rank-only mean"
local name4 "Winning (1st/2nd) minus rank-only mean"
res_open str10 sample str60 contrast double(estimate se p n)
foreach s in all seven {
    quietly use "$ROOT/data/pairs.dta", clear
    derive
    keep if margin != 0 & abs(mpct) <= 2 & !missing(ret365)
    if "`s'" == "seven" keep if n_c >= 7
    bysort k cid: keep if _N == 2
    egen long contest = group(k cid)
    local terms
    forvalues k = 1/6 {
        gen double d`k' = (k == `k') * podium
        gen double m`k' = (k == `k') * mpct
        gen double dm`k' = d`k' * mpct
        local terms `terms' d`k' m`k' dm`k'
    }
    quietly reghdfe ret365 `terms' $CONTROLS, absorb(contest) vce(cluster id cid) keepsingletons
    local n_`s' = _N
    forvalues i = 1/4 {
        quietly lincom `contrast`i''
        local cb`i'_`s' = r(estimate) / 3
        local cse`i'_`s' = r(se) / 3
        post res ("`s'") ("`name`i''") (`cb`i'_`s'') (`cse`i'_`s'') (.) (_N)
    }
    quietly test (d4 = d5) (d4 = d6)
    local p_`s' = chi2tail(r(df), r(df) * r(F))
    post res ("`s'") ("Equal jumps at the rank-only boundaries") (.) (.) (`p_`s'') (_N)
}
res_close table11_contrasts

tab_open table11_boundaries lccc "The jump in competing again at each boundary between adjacent places" tab:bound
tab_row " & Estimate & Contests & Observations"
tab_text "\midrule"
tab_row "\multicolumn{4}{l}{\textit{Panel A. Jump at each boundary between adjacent places}}"
forvalues k = 1/6 {
    cells `b`k'' `se`k''
    local err "`r(se)'"
    tab_row "\quad `boundary`k'' (`kind`k'') & `r(b)' & `=strtrim(string(`contests`k'', "%12.0fc"))' & `=strtrim(string(`n`k'', "%12.0fc"))'"
    tab_row " & `err' & &"
}
tab_text "\addlinespace"
tab_row "\multicolumn{4}{l}{\textit{Panel B. Differences from the mean jump at the rank-only boundaries}}"
forvalues i = 1/4 {
    cells `cb`i'_all' `cse`i'_all'
    local err "`r(se)'"
    tab_row "\quad `name`i'' & `r(b)' & & `=strtrim(string(`n_all', "%12.0fc"))'"
    tab_row " & `err' & &"
}
tab_close "Panel A reports the coefficient on the upper place of column (5) of Table~\ref{tab:main}, Panel A, estimated separately at each boundary within 2\% of the lower-placed total. At the 1st/2nd boundary, runners-up who won another division of the same meet are dropped, as lifters placed 4th who reached the podium in another division are dropped at the 3rd/4th boundary. Panel B stacks the six boundaries with boundary-specific slopes and upper-place indicators, common controls and fixed effects for each contest and boundary, and reports linear combinations of the six jumps; the test that the three rank-only jumps are equal has @p=`=strtrim(string(`p_all', "%9.3f"))'@. Percentage points. $SENOTE"

* ---------------------------------------------------------------- Table 12
* the jump and one slope in the margin common to both sides; their ratio is in % of the 4th-placed total
load_pairs 3
gen byte near = margin != 0 & abs(mpct) <= 2 & !missing(ret365)
bysort cid: egen byte both = total(near)
quietly summarize total if near & both == 2 & !podium, detail
local median = r(p50)
tab_open table12_medal_value lcccc "The value of the medal in units of the margin" tab:value
tab_row " & Jump at the cutoff & Slope in the margin & Ratio (\% of total) & Contests"
tab_text "\midrule"
res_open byte h double(jump jump_se slope slope_se ratio ratio_se n contests median_total_4th kg kg_low kg_high)
foreach h in 2 4 6 8 10 {
    podreg ret365 if margin != 0 & abs(mpct) <= `h', column(5) rv(mpct) common
    local jump = r(b)
    local jump_se = r(se)
    local n = r(n)
    local contests = r(contests)
    local slope = _b[mpct]
    local slope_se = _se[mpct]
    quietly nlcom _b[podium] / _b[mpct]
    matrix B = r(b)
    matrix V = r(V)
    local ratio = B[1, 1]
    local ratio_se = sqrt(V[1, 1])
    post res (`h') (`jump') (`jump_se') (`slope') (`slope_se') (`ratio') (`ratio_se') (`n') (`contests') (`median') ///
        (`ratio' / 100 * `median') ((`ratio' - 1.96 * `ratio_se') / 100 * `median') ///
        ((`ratio' + 1.96 * `ratio_se') / 100 * `median')
    cells `jump' `jump_se'
    local c1 "`r(b)'"
    local s1 "`r(se)'"
    cells `slope' `slope_se'
    tab_row "Within `h'\% & `c1' & `r(b)' & @`=strtrim(string(`ratio', "%9.2f"))'@ & `=strtrim(string(`contests', "%12.0fc"))'"
    cells `slope' `slope_se'
    tab_row " & `s1' & `r(se)' & @(`=strtrim(string(`ratio_se', "%9.2f"))')@ &"
}
res_close table12_medal_value
tab_close "Each row estimates column (5) of Table~\ref{tab:main}, Panel A, with one slope in the margin common to both sides of the cutoff, within the stated bandwidth. With contest fixed effects, the jump is the difference in competing again between the two lifters of a contest that the margin does not explain, and the slope is the change in competing again for each percentage point of the 4th-place total by which a lifter finished further ahead. The ratio of the two, in per cent of the 4th-place total, is the margin that would raise competing again as much as the medal, with its standard error by the delta method in parentheses. Jump and slope in percentage points. $SENOTE"

* ---------------------------------------------------------------- Figure 5b: gap between the two lifters of a contest by margin
keep if abs(mpct) <= 10 & !missing(ret365)
bysort cid (podium): keep if _N == 2
by cid: gen double gap_ret = ret365[2] - ret365[1]
keep if podium
res_open str10 part double(x y low high n)
quietly summarize gap_ret if margin == 0
post res ("tied") (0) (r(mean)) (r(mean) - 1.96 * r(sd) / sqrt(r(N))) (r(mean) + 1.96 * r(sd) / sqrt(r(N))) (r(N))
drop if margin == 0
* ten bins with equal numbers of contests
sort mpct cid
gen byte bin = max(1, ceil(10 * (_n - 1) / (_N - 1)))
forvalues b = 1/10 {
    quietly summarize mpct if bin == `b', meanonly
    local x = r(mean)
    quietly summarize gap_ret if bin == `b', meanonly
    post res ("bin") (`x') (r(mean)) (.) (.) (r(N))
}
* linear fit with a heteroskedasticity-robust 95% band
quietly regress gap_ret mpct, vce(robust)
forvalues i = 0/50 {
    local x = `i' / 5
    fitted `x'
    post res ("line") (`x') (r(y)) (r(low)) (r(high)) (e(N))
}
res_close fig5_gap_by_margin
