* 02_main.do - Table 1 (lifters in close contests) and Table 2 (effect of reaching the podium)
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
load_pairs 3
gen byte near = margin != 0 & abs(mpct) <= 2
gen byte tied = margin == 0

* ---------------------------------------------------------------- Table 1
gen byte women = 100 * (sex == "F":sex)
gen byte first_meet = 100 * pd_m
gen byte drug_tested = 100 * tested
gen byte equipped = 100 * (equipment != "Raw":equipment)
local women "Women (\%)"
local age "Age (years)"
local bodyweight "Bodyweight (kg)"
local total "Total (kg)"
local prev_dots "Previous-meet DOTS"
local first_meet "First meet (\%)"
local drug_tested "Drug-tested division (\%)"
local equipped "Equipped (\%)"
local n_c "Lifters in the contest"
local ret365 "Competes again within 12 months (\%)"
tab_open table1_descriptives lcccc "Lifters placed 3rd and 4th in close contests" tab:desc
tab_row " & \multicolumn{2}{c}{Margin within 2\%} & \multicolumn{2}{c}{Tied totals}"
tab_text "\cmidrule(lr){2-3}\cmidrule(lr){4-5}"
tab_row " & 3rd place & 4th place & 3rd place & 4th place"
tab_text "\midrule"
res_open str60 row double(third fourth third_tied fourth_tied)
foreach v in women age bodyweight total prev_dots first_meet drug_tested equipped n_c ret365 {
    local values
    local line "``v''"
    foreach s in near tied {
        foreach d in 1 0 {
            quietly summarize `v' if `s' & podium == `d', meanonly
            local values "`values' (`r(mean)')"
            local line "`line' & `=strtrim(string(r(mean), "%12.1fc"))'"
        }
    }
    post res ("``v''") `values'
    tab_row "`line'"
}
tab_text "\midrule"
local values
local line "Lifter-contest observations"
foreach s in near tied {
    foreach d in 1 0 {
        quietly count if `s' & podium == `d'
        local values "`values' (`r(N)')"
        local line "`line' & `=strtrim(string(r(N), "%12.0fc"))'"
    }
}
post res ("Lifter-contest observations") `values'
tab_row "`line'"
local line "Contests"
foreach s in near tied {
    quietly bysort `s' cid: gen byte one = _n == 1 & `s'
    quietly count if one
    local c_`s' = r(N)
    local line "`line' & \multicolumn{2}{c}{`=strtrim(string(r(N), "%12.0fc"))'}"
    drop one
}
post res ("Contests") (`c_near') (`c_near') (`c_tied') (`c_tied')
tab_row "`line'"
res_close table1_descriptives
tab_close "The left columns hold contests in which the 3rd-place total exceeds the 4th-place total by at most 2\% of the 4th-place total, excluding ties; the right columns hold contests in which both totals are equal and the tie-break rule decided the podium. Means; age and previous-meet DOTS are averaged over lifters with the information. DOTS is the body-mass-adjusted score of the lifter's previous meet. Lifters placed 4th who reached a podium in another division of the same meet are excluded. Return rates use contests held at least 365 days before the date of the release."

* ---------------------------------------------------------------- Table 2
local title1 "Panel A. Regression discontinuity, margin in \% of the 4th-place total (@|m|\le 2\%@)"
local title2 "Panel B. Tied totals decided by the tie-break rule"
local title3 "Panel C. Regression discontinuity, margin in kg (@|m|\le 5@ kg)"
local title4 "Panel D. Margin within 2\% and tied totals combined"
local sample1 "near"
local sample2 "tied"
local sample3 "margin != 0 & abs(margin) <= 5"
local sample4 "near | tied"
local margin1 "rv(mpct)"
local margin2 ""
local margin3 "rv(margin)"
local margin4 "rv(mpct)"
tab_open table2_main lccccc "Effect of reaching the podium on competing again within 12 months" tab:main
tab_row " & (1) & (2) & (3) & (4) & (5)"
tab_text "\midrule"
res_open str1 panel byte column double(estimate se n lifters contests base_4th)
forvalues p = 1/4 {
    local l1 "Podium (3rd place)"
    local l2 ""
    local l3 "Observations"
    local l4 "Lifters"
    forvalues c = 1/5 {
        podreg ret365 if `sample`p'', column(`c') `margin`p''
        post res ("`=char(64 + `p')'") (`c') (r(b)) (r(se)) (r(n)) (r(lifters)) (r(contests)) (r(base))
        local n = strtrim(string(r(n), "%12.0fc"))
        local g = strtrim(string(r(lifters), "%12.0fc"))
        cells `r(b)' `r(se)'
        local l1 "`l1' & `r(b)'"
        local l2 "`l2' & `r(se)'"
        local l3 "`l3' & `n'"
        local l4 "`l4' & `g'"
    }
    tab_row "\multicolumn{6}{l}{\textit{`title`p''}}"
    forvalues i = 1/4 {
        tab_row "`l`i''"
    }
    tab_text "\addlinespace"
}
res_close table2_main
tab_text "\midrule"
tab_row "Controls & No & Yes & Yes & Yes & Yes"
tab_row "Federation fixed effects & No & No & Yes & Yes & Yes"
tab_row "Year fixed effects & No & No & No & Yes & Yes"
tab_row "Contest fixed effects & No & No & No & No & Yes"
tab_close "Linear probability models of competing in any meet within 365 days, in percentage points. Each observation is a lifter placed 3rd or 4th in a contest. Panels A and C include the margin and its interaction with the podium indicator, with a uniform kernel within the stated bandwidth. Panel D stacks the contests of Panels A and B, in which the margin terms are zero for tied contests. Column (1) includes only the podium indicator and, in Panels A and C, the margin terms. Column (2) adds age, sex, log bodyweight, previous-meet DOTS, indicators for missing age and for a first meet, event, equipment, drug-tested division and the log number of lifters in the contest. Column (5), the main specification, adds contest fixed effects, which absorb the federation and year fixed effects and the controls that do not vary within a contest, so it compares the two lifters of the same contest and keeps contests in which both have the outcome. $SENOTE"
