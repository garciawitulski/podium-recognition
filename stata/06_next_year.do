* 06_next_year.do - Table 7 (contest size, first podiums and activity) and Table 8 (where lifters compete and how they perform)
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
load_podium
keep if margin != 0 & abs(mpct) <= 2 & !missing(ret365)

* ---------------------------------------------------------------- Table 7
tab_open table7_mechanisms lcc "Mechanisms: contest size, first podiums and activity after the meet" tab:mech
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str60 row double(estimate se n mean_4th)

* thirds of the highest place recorded in the contest
qtile max_place, p(`=1/3')
local t1 = r(q)
qtile max_place, p(`=2/3')
local t2 = r(q)
gen byte size = 1 + (max_place > `t1') + (max_place > `t2')
tab_row "\multicolumn{3}{l}{\textit{Panel A. Competes again within 12 months, by contest size}}"
forvalues g = 1/3 {
    quietly summarize max_place if size == `g', meanonly
    local range "`r(min)'--`r(max)' places"
    podreg ret365 if size == `g', column(5) rv(mpct)
    local b`g' = r(b)
    local se`g' = r(se)
    post res ("`range'") (r(b)) (r(se)) (r(n)) (r(base))
    tab_est "\quad `range'" `r(b)' `r(se)' `r(n)'
}
local b = `b3' - `b1'
local se = sqrt(`se3'^2 + `se1'^2)
post res ("Largest minus smallest third") (`b') (`se') (.) (.)
tab_est "\quad Largest minus smallest third" `b' `se'

tab_row "\multicolumn{3}{l}{\textit{Panel B. Competes again within 12 months, lifters with a previous meet}}"
podgroups ret365 if !pd_m, by(prior_podium)
foreach s in b0 se0 n0 b1 se1 n1 {
    local `s' = r(`s')
}
post res ("No earlier podium (first podium at stake)") (`b0') (`se0') (`n0') (.)
tab_est "\quad No earlier podium (first podium at stake)" `b0' `se0' `n0'
post res ("Earlier podium") (`b1') (`se1') (`n1') (.)
tab_est "\quad Earlier podium" `b1' `se1' `n1'
local b = `b0' - `b1'
local se = sqrt(`se0'^2 + `se1'^2)
post res ("Difference") (`b') (`se') (.) (.)
tab_est "\quad Difference" `b' `se'

tab_row "\multicolumn{3}{l}{\textit{Panel C. Activity over the next 12 months, all lifters (zero if they do not return)}}"
local n_meets "Number of meets"
local same_fed "Competes again in the same federation (pp)"
local other_fed "Competes again in another federation (pp)"
local nat_12 "Competes at a national or international meet (pp)"
foreach v in n_meets same_fed other_fed nat_12 {
    quietly summarize `v' if !podium, meanonly
    local mean = r(mean)
    podreg `v', column(5) rv(mpct)
    post res ("``v''") (r(b)) (r(se)) (r(n)) (`mean')
    tab_est "\quad ``v''" `r(b)' `r(se)' `r(n)' `=cond("`v'" == "n_meets", 3, 2)'
}
res_close table7_mechanisms
tab_close "Each row reports the podium coefficient from column (5) of Table~\ref{tab:main}, Panel A, estimated on the stated sample or outcome. Panel A splits contests into thirds of the highest place recorded in the contest. Panel B keeps contests in which both lifters had at least one previous meet and the same history, either both or neither having reached a podium (3rd place or better) in an earlier contest. Panel C uses outcomes defined for all lifters, equal to zero for those who do not compete again within 365 days; competing in the same or in another federation are not exclusive. National or international meets are identified from meet names. Estimates in percentage points except the number of meets. $SENOTE"

* ---------------------------------------------------------------- Table 8
tab_open table8_next_meet lcccc "Where lifters compete next and how they perform" tab:next
tab_row " & Estimate & Lower & Upper & Observations"
tab_text "\midrule"
res_open str60 outcome double(estimate se lower lower_se upper upper_se n base_4th)
tab_row "\multicolumn{5}{l}{\textit{Panel A. Competes in the next 12 months (all lifters, pp)}}"
local open_12 "Open division (lifters not in one)"
local away_12 "Outside the contest's state or country"
local abroad_12 "Another country"
local cls_12 "Another weight class"
local eqp_12 "Another equipment class"
local ret_same "Same event again"
foreach v in open_12 away_12 abroad_12 cls_12 eqp_12 ret_same {
    local if
    if "`v'" == "open_12" local if "if !open"
    podreg `v' `if', column(5) rv(mpct)
    post res ("``v''") (r(b)) (r(se)) (.) (.) (.) (.) (r(n)) (r(base))
    local n = strtrim(string(r(n), "%12.0fc"))
    cells `r(b)' `r(se)'
    local se "`r(se)'"
    tab_row "\quad ``v'' & `r(b)' & & & `n'"
    tab_row " & `se' & & &"
}
tab_text "\addlinespace"
tab_row "\multicolumn{5}{l}{\textit{Panel B. Next meet in the same event (returners within 12 months)}}"

* continuous outcomes are winsorized at the 1st and 99th percentiles
foreach v in ddots_next dtotal_next jump_next {
    qtile `v', p(0.01)
    local low = r(q)
    qtile `v', p(0.99)
    local high = r(q)
    quietly replace `v' = max(`low', min(`high', `v')) if !missing(`v')
}
* share of the returners placed 3rd who would not have returned without the podium
podreg ret_same, column(4) rv(mpct)
local effect = r(b)
quietly summarize ret_same if !podium, meanonly
local share = `effect' / (r(mean) + `effect')
display as result "share trimmed: " %6.4f `share'
local ddots_next "Change in DOTS score (points)"
local dtotal_next "Change in total, same equipment (\%)"
local bomb_next "No total at the next meet (pp)"
local good_next "Share of successful attempts (pp)"
local jump_next "Third deadlift over best earlier (\%)"
set seed 20261217
foreach v in ddots_next dtotal_next bomb_next good_next jump_next {
    gen byte back = ret_same == 100 & !missing(`v')
    podreg `v' if back, column(4) rv(mpct)
    foreach s in b se n {
        local `s' = r(`s')
    }
    * order of the outcome among returners placed 3rd, with ties in random order
    sort cid podium
    gen double u = runiform()
    bysort back podium (`v' u): gen long order = _n if back & podium
    quietly count if back & podium
    local all = r(N)
    local cut = round(`share' * `all')
    podreg `v' if back & (!podium | order <= `all' - `cut'), column(4) rv(mpct)
    local lower = r(b)
    local lower_se = r(se)
    podreg `v' if back & (!podium | order > `cut'), column(4) rv(mpct)
    local upper = r(b)
    local upper_se = r(se)
    drop back u order
    post res ("``v''") (`b') (`se') (`lower') (`lower_se') (`upper') (`upper_se') (`n') (.)
    cells `b' `se'
    local coef "`r(b)'"
    local err "`r(se)'"
    local n = strtrim(string(`n', "%12.0fc"))
    foreach s in lower upper lower_se upper_se {
        local t_`s' = strtrim(string(``s'', "%9.2f"))
    }
    tab_row "\quad ``v'' & `coef' & @`t_lower'@ & @`t_upper'@ & `n'"
    tab_row " & `err' & @(`t_lower_se')@ & @(`t_upper_se')@ &"
}
post res ("Share trimmed (percent of the returners placed 3rd)") (100 * `share') (.) (.) (.) (.) (.) (.) (.)
res_close table8_next_meet
tab_close "Panel A uses column (5) of Table~\ref{tab:main}, Panel A, with outcomes defined for every lifter with a full year of follow-up, equal to zero for those who do not return. Places come from the state and country of each meet; weight class and equipment are compared with those of the contest. Panel B uses the first later meet in the same event within 365 days and column (4), because contest fixed effects would keep only contests in which both lifters return; continuous outcomes are winsorized at the 1st and 99th percentiles. In Panel B the estimate uses all returners and the lower and upper bounds trim the side with the higher return rate by the share of its returners attributable to the podium and drop either its highest or its lowest outcomes, following \citet{lee2009}. $SENOTE"
