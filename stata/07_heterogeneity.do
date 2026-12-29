* 07_heterogeneity.do - Table A.4 (heterogeneity along nine dimensions) and Table A.5 (prior expectations)
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
load_podium
keep if margin != 0 & abs(mpct) <= 2 & !missing(ret365)

* ---------------------------------------------------------------- Table A.4
gen byte g1 = cond(sex == "M":sex, 1, cond(sex == "F":sex, 2, .))
gen byte g2 = cond(missing(age), ., cond(age < 18, 1, cond(age < 24, 2, cond(age < 40, 3, 4))))
gen byte g3 = cond(n_prev == 0, 1, cond(n_prev == 1, 2, cond(n_prev <= 3, 3, cond(n_prev <= 9, 4, 5))))
gen byte g4 = 1 if !pd_m
foreach q in 0.2 0.4 0.6 0.8 {
    qtile pdots if !pd_m, p(`q')
    quietly replace g4 = g4 + (pdots > r(q)) if !pd_m
}
gen byte g5 = cond(tested, 1, 2)
gen byte g6 = cond(national, 2, 1)
gen byte g7 = cond(ipf, 1, 2)
gen byte g8 = cond(open, 1, 2)
gen byte g9 = cond(gap23 <= 2, 2, 1) if !missing(gap23)
local name1 "Sex"
local name2 "Age"
local name3 "Earlier meets"
local name4 "Previous-meet DOTS quintile"
local name5 "Drug testing"
local name6 "Meet level"
local name7 "Federation"
local name8 "Division"
local name9 "Distance between 3rd and 2nd place"
local g1_1 "Men"
local g1_2 "Women"
local g2_1 "Under 18"
local g2_2 "18 to 23"
local g2_3 "24 to 39"
local g2_4 "40 and over"
local g3_1 "First meet"
local g3_2 "1 earlier meet"
local g3_3 "2 to 3"
local g3_4 "4 to 9"
local g3_5 "10 or more"
local g4_1 "Q1 (weakest)"
local g4_2 "Q2"
local g4_3 "Q3"
local g4_4 "Q4"
local g4_5 "Q5 (strongest)"
local g5_1 "Drug-tested"
local g5_2 "Untested"
local g6_1 "Local or regional"
local g6_2 "National or international"
local g7_1 "IPF affiliate"
local g7_2 "Other federations"
local g8_1 "Open division"
local g8_2 "Other divisions"
local g9_1 "More than 2\% behind second place"
local g9_2 "Within 2\% of second place"
forvalues d = 1/9 {
    podgroups ret365, by(g`d')
    local groups`d' `r(groups)'
    local p`d' = r(p)
    foreach g in `r(groups)' {
        foreach s in b se n {
            local `s'`d'_`g' = r(`s'`g')
        }
    }
}
* Holm and Benjamini-Hochberg adjustments across the nine dimensions
preserve
clear
quietly set obs 9
gen byte d = _n
gen double p = .
forvalues d = 1/9 {
    quietly replace p = `p`d'' in `d'
}
sort p
gen double holm = min(1, (9 - _n + 1) * p)
quietly replace holm = max(holm, holm[_n - 1]) if _n > 1
gsort -p
gen double bh = min(1, p * 9 / (9 - _n + 1))
quietly replace bh = min(bh, bh[_n - 1]) if _n > 1
sort d
forvalues d = 1/9 {
    local holm`d' = holm[`d']
    local bh`d' = bh[`d']
}
restore

capture file close tab
quietly file open tab using "$ROOT/tables/tableA4_heterogeneity.tex", write text replace
res_open str60 dimension str60 group double(estimate se n p_equal p_holm q_bh)
forvalues part = 1/2 {
    tab_text "\begin{table}[!htbp]\centering"
    if `part' == 1 tab_text "\caption{Heterogeneity of the effect of reaching the podium}\label{tab:het}"
    else {
        tab_text "\ContinuedFloat"
        tab_text "\caption{Heterogeneity of the effect of reaching the podium (continued)}"
    }
    tab_text "\begin{threeparttable}"
    file write tab "\begin{tabular*}{\textwidth}{@{\extracolsep{\fill}}lcc}" _n
    tab_text "\toprule"
    tab_row " & Estimate & Observations"
    tab_text "\midrule"
    local dims = cond(`part' == 1, "1 2 3 4", "5 6 7 8 9")
    foreach d of local dims {
        foreach s in p holm bh {
            local t_`s' = strtrim(string(``s'`d'', "%9.3f"))
        }
        tab_row "\multicolumn{3}{l}{\textit{`name`d''} (equality: @p=`t_p'@; Holm @p=`t_holm'@; BH @q=`t_bh'@)}"
        foreach g of local groups`d' {
            post res ("`name`d''") ("`g`d'_`g''") (`b`d'_`g'') (`se`d'_`g'') (`n`d'_`g'') (`p`d'') (`holm`d'') (`bh`d'')
            tab_est "\quad `g`d'_`g''" `b`d'_`g'' `se`d'_`g'' `n`d'_`g''
        }
    }
    tab_text "\bottomrule"
    tab_text "\end{tabular*}"
    if `part' == 2 {
        tab_text "\begin{tablenotes}[flushleft]\footnotesize"
        tab_text "\item \textit{Notes:} Column (5) of Table~\ref{tab:main}, Panel A, with the podium indicator and the margin terms interacted with the groups of each dimension in one regression. Each regression keeps contests in which both lifters belong to the same group, so every coefficient compares two lifters of the same group. The equality test is a joint Wald test that the podium coefficients are equal across the groups of the dimension; Holm and Benjamini--Hochberg adjustments apply across the nine dimensions. Earlier meets count earlier meet dates in the archive. DOTS quintiles use lifters with a previous meet. National or international meets are identified from meet names. Federations are classified by their international parent federation. The distance to second place is the margin between the 2nd- and 3rd-placed totals in per cent of the 3rd-placed total. $SENOTE"
        tab_text "\end{tablenotes}"
    }
    tab_text "\end{threeparttable}"
    tab_text "\end{table}"
}
file close tab
res_close tableA4_heterogeneity

* ---------------------------------------------------------------- Table A.5
* a podium is expected when the previous-meet DOTS score ranks third or better among the ranked lifters of the contest
gen byte expected = exp_rank <= 3 if !missing(prev_dots, exp_rank)
podgroups ret365, by(expected)
local p = r(p)
foreach s in b0 se0 n0 b1 se1 n1 {
    local `s' = r(`s')
}
tab_open tableA5_expectations lcc "The effect of reaching the podium by prior expectations" tab:expect
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str60 group double(estimate se n p_equal)
post res ("Neither lifter expected the podium") (`b0') (`se0') (`n0') (`p')
tab_est "Neither lifter expected the podium" `b0' `se0' `n0'
post res ("Both lifters expected the podium") (`b1') (`se1') (`n1') (`p')
tab_est "Both lifters expected the podium" `b1' `se1' `n1'
tab_row "Difference (@p@-value of equality) & @`=strtrim(string(`b1' - `b0', "%9.2f"))'@ &"
tab_row " & @(`=strtrim(string(`p', "%9.3f"))')@ &"
res_close tableA5_expectations
tab_close "Column (5) of Table~\ref{tab:main}, Panel A, with the podium indicator and the margin terms interacted with the group. All placed lifters of each contest are ranked by their previous-meet DOTS score; the podium is expected when that rank is third or better. The comparison keeps contests in which both lifters had a previous meet and the same expectation. The @p@-value tests the equality of the two podium coefficients. $SENOTE"
