* 04_robustness.do - Table 4 (robustness), Table A.2 (contests without other entries) and the estimates of Figure 3
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
load_pairs 3

* ---------------------------------------------------------------- Table 4
* bandwidth that minimises the mean squared error, and robust bias-corrected estimate
gen byte wide = margin != 0 & abs(mpct) <= 10 & !missing(ret365)
quietly rdrobust ret365 mpct if wide, c(0) vce(cluster id)
local hopt = e(h_l)
local rbc = e(tau_bc)
local rbc_se = e(se_tau_rb)
local rbc_n = e(N_h_l) + e(N_h_r)

tab_open table4_robustness lcc "Robustness of the effect of reaching the podium" tab:robust
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str30 block str60 row double(estimate se n)
capture program drop variant
program define variant
    * variant block label b se n
    args block label b se n
    post res ("`block'") ("`label'") (`b') (`se') (`n')
    tab_est "\quad `label'" `b' `se' `n'
end

tab_row "\multicolumn{3}{l}{\textit{Main estimate}}"
podreg ret365 if margin != 0 & abs(mpct) <= 2, column(5) rv(mpct)
variant "Main estimate" "Column (5) of Table~\ref{tab:main}, Panel A" `r(b)' `r(se)' `r(n)'
tab_row "\multicolumn{3}{l}{\textit{Fixed effects}}"
podreg ret365 if margin != 0 & abs(mpct) <= 2, column(4) rv(mpct)
variant "Fixed effects" "Federation and year fixed effects (column 4)" `r(b)' `r(se)' `r(n)'
podreg ret365 if margin != 0 & abs(mpct) <= 2, column(5) rv(mpct) unadjusted
variant "Fixed effects" "Contest fixed effects without controls" `r(b)' `r(se)' `r(n)'

tab_row "\multicolumn{3}{l}{\textit{Bandwidth and kernel}}"
foreach h in 1 3 {
    podreg ret365 if margin != 0 & abs(mpct) <= `h', column(5) rv(mpct)
    variant "Bandwidth and kernel" "Bandwidth `h'\%, uniform kernel" `r(b)' `r(se)' `r(n)'
}
foreach h in 1 2 3 {
    gen double kernel = max(0, 1 - abs(mpct) / `h')
    podreg ret365 if margin != 0 & abs(mpct) <= `h', column(5) rv(mpct) kw(kernel)
    variant "Bandwidth and kernel" "Bandwidth `h'\%, triangular kernel" `r(b)' `r(se)' `r(n)'
    drop kernel
}
gen double kernel = max(0, 1 - abs(mpct) / `hopt')
podreg ret365 if margin != 0 & abs(mpct) <= `hopt', column(5) rv(mpct) kw(kernel)
variant "Bandwidth and kernel" "MSE-optimal bandwidth (`=strtrim(string(`hopt', "%9.2f"))'\%), triangular kernel" `r(b)' `r(se)' `r(n)'
variant "Bandwidth and kernel" "Robust bias-corrected, no controls or fixed effects" `rbc' `rbc_se' `rbc_n'

tab_row "\multicolumn{3}{l}{\textit{Sample}}"
podreg ret365 if margin != 0 & abs(mpct) <= 2 & n_c > 4, column(5) rv(mpct)
variant "Sample" "Excluding contests with exactly four lifters" `r(b)' `r(se)' `r(n)'
tab_row "\multicolumn{3}{l}{\textit{Horizon}}"
podreg ret183 if margin != 0 & abs(mpct) <= 2, column(5) rv(mpct)
variant "Horizon" "Competes again within 6 months" `r(b)' `r(se)' `r(n)'
podreg ret730 if margin != 0 & abs(mpct) <= 2, column(5) rv(mpct)
variant "Horizon" "Competes again within 24 months" `r(b)' `r(se)' `r(n)'
res_close table4_robustness
tab_close "Each row reports the podium coefficient from a variant of column (5) of Table~\ref{tab:main}, Panel A, in percentage points; the second row uses column (4) and the third omits the controls. The robust bias-corrected estimate follows \citet{calonico2014} with a triangular kernel, standard errors clustered by lifter and no covariates or fixed effects. $SENOTE"

* ---------------------------------------------------------------- Figure 3: bandwidths from 0.75% to 4%
res_open double(h estimate se n)
forvalues i = 3/16 {
    local h = `i' / 4
    podreg ret365 if margin != 0 & abs(mpct) <= `h', column(5) rv(mpct)
    post res (`h') (r(b)) (r(se)) (r(n))
}
res_close fig3_bandwidth

* ---------------------------------------------------------------- Table A.2
load_podium
bysort cid: egen byte single = total(n_entries == 1)
gen byte near = margin != 0 & abs(mpct) <= 2 & single == 2
gen byte tied = margin == 0 & single == 2
local title1 "Margin within 2\% of the 4th-place total"
local title2 "Tied totals decided by the tie-break rule"
local title3 "Margin within 2\% and tied totals combined"
local sample1 "near"
local sample2 "tied"
local sample3 "near | tied"
local margin1 "rv(mpct)"
local margin2 ""
local margin3 "rv(mpct)"
tab_open tableA2_single_entry lccccc "Model ladder in contests where neither lifter had another entry at the meet" tab:single
tab_row " & (1) & (2) & (3) & (4) & (5)"
tab_text "\midrule"
res_open str60 sample byte column double(estimate se n contests base_4th)
forvalues p = 1/3 {
    local l1 "Podium (3rd place)"
    local l2 ""
    local l3 "Observations"
    forvalues c = 1/5 {
        podreg ret365 if `sample`p'', column(`c') `margin`p''
        post res ("`title`p''") (`c') (r(b)) (r(se)) (r(n)) (r(contests)) (r(base))
        local n = strtrim(string(r(n), "%12.0fc"))
        cells `r(b)' `r(se)'
        local l1 "`l1' & `r(b)'"
        local l2 "`l2' & `r(se)'"
        local l3 "`l3' & `n'"
    }
    tab_row "\multicolumn{6}{l}{\textit{`title`p''}}"
    forvalues i = 1/3 {
        tab_row "`l`i''"
    }
    tab_text "\addlinespace"
}
res_close tableA2_single_entry
tab_text "\midrule"
tab_row "Controls & No & Yes & Yes & Yes & Yes"
tab_row "Federation fixed effects & No & No & Yes & Yes & Yes"
tab_row "Year fixed effects & No & No & No & Yes & Yes"
tab_row "Contest fixed effects & No & No & No & No & Yes"
tab_close "Same specifications as Table~\ref{tab:main} after keeping contests in which neither the 3rd- nor the 4th-placed lifter had another entry at the meet. $SENOTE"
