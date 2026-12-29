* 05_dynamics.do - Table A.3 and the estimates of Figure 4: the effect month by month
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
load_podium
* contests with three years of follow-up
keep if margin != 0 & abs(mpct) <= 2 & date <= $END - 1096
gen byte never = 100 * missing(gap)
gen double days = min(gap, 730)

* ---------------------------------------------------------------- Figure 4: months 1 to 36
res_open byte month double(estimate se n base_4th)
forvalues m = 1/36 {
    gen byte back = 100 * (gap <= 30.4375 * `m')
    podreg back, column(5) rv(mpct)
    post res (`m') (r(b)) (r(se)) (r(n)) (r(base))
    foreach s in b se n base {
        local `s'`m' = r(`s')
    }
    drop back
}
res_close fig4_dynamics

* ---------------------------------------------------------------- Table A.3
tab_open tableA3_dynamics lcc "Dynamics of the effect of reaching the podium" tab:dyn
tab_row " & Estimate & Observations"
tab_text "\midrule"
res_open str60 outcome double(estimate se n base_4th)
foreach m in 1 3 6 12 24 36 {
    local label "Competes again within `m' month`=cond(`m' > 1, "s", "")' (pp)"
    post res ("`label'") (`b`m'') (`se`m'') (`n`m'') (`base`m'')
    tab_est "`label'" `b`m'' `se`m'' `n`m''
}
podreg never, column(5) rv(mpct)
post res ("Never competes again in the data (pp)") (r(b)) (r(se)) (r(n)) (r(base))
tab_est "Never competes again in the data (pp)" `r(b)' `r(se)' `r(n)'
podreg days, column(5) rv(mpct)
post res ("Days to the next meet, censored at 730") (r(b)) (r(se)) (r(n)) (r(base))
tab_est "Days to the next meet, censored at 730" `r(b)' `r(se)' `r(n)'
res_close tableA3_dynamics
tab_close "Column (5) of Table~\ref{tab:main}, Panel A, on contests held at least three years before the date of the release, so that every horizon uses the same contests. Competing again within @k@ months counts any appearance in the archive. Never competing again means no later appearance in the archive. Days to the next meet are censored at 730 for lifters who do not return within two years. $SENOTE"
