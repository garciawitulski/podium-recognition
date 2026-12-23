* _programs.do - programs shared by the do-files of this folder
* Outcomes measured as shares are coded 0 or 100, so their coefficients read as percentage points.

* version 9.2.0 of rdrobust, in stata/ado/
quietly adopath ++ "$ROOT/stata/ado"

* date of the release: an outcome over h days is defined for contests held at least h days before it
global END = td(28nov2026)

* controls of columns (2) to (5)
global CONTROLS agef age_m lbw pdots pd_m lnc i.sex i.event i.equipment i.tested

* text used in the notes of several tables; "@" stands for the dollar sign in every text written to a table
global STARS "@^{*}@ @p<0.10@, @^{**}@ @p<0.05@, @^{***}@ @p<0.01@."
global SENOTE "Standard errors clustered by lifter and by contest (two-way) in parentheses. $STARS"

* ---------------------------------------------------------------- data
* derive: margin, outcomes and controls from the variables stored in data/
capture program drop derive
program define derive
    gen double margin = total - rival_total
    gen double mpct = 100 * margin / cond(podium, rival_total, total)
    gen int gap = next_date - date
    foreach h in 183 365 730 {
        gen byte ret`h' = 100 * (gap <= `h') if date <= $END - `h'
    }
    gen int year = year(date)
    gen byte age_m = missing(age)
    gen double agef = cond(age_m, 0, age)
    gen double lbw = ln(bodyweight)
    gen byte pd_m = missing(prev_dots)
    gen double pdots = cond(pd_m, 0, prev_dots)
    gen double lnc = ln(n_c)
end

* load_pairs k: lifters at places k and k + 1 of the same contest
capture program drop load_pairs
program define load_pairs
    args k
    quietly use if k == `k' using "$ROOT/data/pairs.dta", clear
    derive
end

* load_podium: lifters placed 3rd and 4th, with what they do in the following year
capture program drop load_podium
program define load_podium
    quietly use "$ROOT/data/podium.dta", clear
    derive
end

* ---------------------------------------------------------------- estimation
* podreg y [if], column(#): coefficient on podium, with standard errors clustered by lifter and by contest
*   column 1  podium and, with rv(), the margin on each side of the cutoff
*   column 2  adds the controls (unadjusted leaves them out)
*   column 3  adds federation fixed effects
*   column 4  adds year fixed effects
*   column 5  replaces them with contest fixed effects and keeps contests in which both lifters have the outcome
*   common    one slope in the margin on both sides; kw() kernel weights
capture program drop podreg
program define podreg, rclass
    syntax varname [if], COLumn(integer) [RV(varname) KW(varname) UNADJusted COMmon]
    marksample touse
    local terms podium
    if "`rv'" != "" & "`common'" == "" local terms podium c.`rv' c.`rv'#c.podium
    if "`rv'" != "" & "`common'" != "" local terms podium c.`rv'
    if `column' >= 2 & "`unadjusted'" == "" local terms `terms' $CONTROLS
    if `column' == 5 {
        tempvar both
        quietly bysort cid: egen byte `both' = total(`touse')
        quietly replace `touse' = 0 if `both' != 2
    }
    local fe noabsorb
    if `column' == 3 local fe absorb(federation)
    if `column' == 4 local fe absorb(federation year)
    if `column' == 5 local fe absorb(cid)
    local w
    if "`kw'" != "" local w [aweight = `kw']
    quietly reghdfe `varlist' `terms' if `touse' `w', `fe' vce(cluster id cid) keepsingletons
    return scalar b = _b[podium]
    return scalar se = _se[podium]
    quietly count if `touse'
    return scalar n = r(N)
    quietly summarize `varlist' if `touse' & podium == 0, meanonly
    return scalar base = r(mean)
    tempvar one
    quietly bysort `touse' id: gen byte `one' = _n == 1 & `touse'
    quietly count if `one'
    return scalar lifters = r(N)
    quietly bysort `touse' cid: replace `one' = _n == 1 & `touse'
    quietly count if `one'
    return scalar contests = r(N)
end

* podgroups y [if], by(g): one podium coefficient per group of g, in one regression with contest fixed effects and margin
*   terms by group. It keeps contests in which both lifters belong to the same group. r(p) tests that the coefficients
*   are equal (Wald test).
capture program drop podgroups
program define podgroups, rclass
    syntax varname [if], BY(varname)
    marksample touse
    markout `touse' `by'
    tempvar both lo hi
    quietly bysort cid: egen byte `both' = total(`touse')
    quietly bysort cid: egen double `lo' = min(cond(`touse', `by', .))
    quietly bysort cid: egen double `hi' = max(cond(`touse', `by', .))
    quietly replace `touse' = 0 if `both' != 2 | `lo' != `hi'
    quietly levelsof `by' if `touse', local(groups)
    local terms
    foreach g of local groups {
        tempvar d`g' m`g' dm`g'
        quietly gen double `d`g'' = (`by' == `g') * podium
        quietly gen double `m`g'' = (`by' == `g') * mpct
        quietly gen double `dm`g'' = `d`g'' * mpct
        local terms `terms' `d`g'' `m`g'' `dm`g''
    }
    quietly reghdfe `varlist' `terms' $CONTROLS if `touse', absorb(cid) vce(cluster id cid) keepsingletons
    local first : word 1 of `groups'
    local equal
    foreach g of local groups {
        return scalar b`g' = _b[`d`g'']
        return scalar se`g' = _se[`d`g'']
        if `g' != `first' local equal `equal' (`d`g'' = `d`first'')
    }
    quietly test `equal'
    return scalar p = chi2tail(r(df), r(df) * r(F))
    foreach g of local groups {
        quietly count if `touse' & `by' == `g'
        return scalar n`g' = r(N)
    }
    return local groups `groups'
end

* ---------------------------------------------------------------- Mata functions
capture mata: mata drop quantile_of()
capture mata: mata drop randomization()
mata:
// quantile p of a variable, with linear interpolation between order statistics
void quantile_of(string scalar v, string scalar touse, real scalar p)
{
    real colvector x
    real scalar h, j
    x = sort(st_data(., v, touse), 1)
    h = (rows(x) - 1) * p + 1
    j = min((floor(h), rows(x) - 1))
    st_numscalar("r(q)", x[j] + (h - j) * (x[j + 1] - x[j]))
}
// randomization test: each draw flips the sign of the difference of every contest with probability one half
void randomization(string scalar v, string scalar touse, real scalar draws)
{
    real colvector d, z
    real scalar i, hits
    d = st_data(., v, touse)
    z = select(d, d :!= 0)
    hits = 0
    for (i = 1; i <= draws; i++) {
        hits = hits + (abs(sum(z :* (2 * (runiform(rows(z), 1) :< 0.5) :- 1))) >= abs(sum(d)) - 1e-6)
    }
    st_numscalar("r(diff)", sum(d) / rows(d))
    st_numscalar("r(p)", hits / draws)
    st_numscalar("r(n)", rows(d))
}
end

* qtile v [if], p(#): quantile returned in r(q)
capture program drop qtile
program define qtile, rclass
    syntax varname [if], P(real)
    marksample touse
    mata: quantile_of("`varlist'", "`touse'", `p')
    return scalar q = r(q)
end

* fitted x: value at x of the last linear regression on mpct, with its 95% band
capture program drop fitted
program define fitted, rclass
    args x
    tempname V
    matrix `V' = e(V)
    local y = _b[_cons] + (`x') * _b[mpct]
    local se = sqrt(`V'[2, 2] + 2 * (`x') * `V'[1, 2] + (`x')^2 * `V'[1, 1])
    return scalar y = `y'
    return scalar low = `y' - 1.96 * `se'
    return scalar high = `y' + 1.96 * `se'
end

* ---------------------------------------------------------------- estimates saved as csv
* res_open var types and names; then post res (...) ...; then res_close name writes output/name.csv
capture program drop res_open
program define res_open
    capture postclose res
    quietly postfile res `0' using "$WORK/_estimates.dta", replace
end
capture program drop res_close
program define res_close
    args name
    postclose res
    preserve
    quietly use "$WORK/_estimates.dta", clear
    quietly export delimited using "$ROOT/output/`name'.csv", replace
    restore
end

* ---------------------------------------------------------------- tables in LaTeX
* tab_text writes a line and tab_row a row, with its end
capture program drop tab_text
program define tab_text
    file write tab (subinstr(`"`1'"', "@", char(36), .)) _n
end
capture program drop tab_row
program define tab_row
    file write tab (strrtrim(subinstr(`"`1'"', "@", char(36), .)) + " " + char(92) + char(92)) _n
end

* tab_open name columns caption label [size]: starts the float and the tabular
capture program drop tab_open
program define tab_open
    args name columns caption label size
    capture file close tab
    quietly file open tab using "$ROOT/tables/`name'.tex", write text replace
    tab_text "\begin{table}[!htbp]\centering"
    if `"`size'"' != "" tab_text "`size'"
    tab_text "\caption{`caption'}\label{`label'}"
    tab_text "\begin{threeparttable}"
    tab_text "\begin{tabular}{`columns'}"
    tab_text "\toprule"
end

* tab_close notes: ends the tabular and the float
capture program drop tab_close
program define tab_close
    args notes
    tab_text "\bottomrule"
    tab_text "\end{tabular}"
    tab_text "\begin{tablenotes}[flushleft]\footnotesize"
    tab_text "\item \textit{Notes:} `notes'"
    tab_text "\end{tablenotes}"
    tab_text "\end{threeparttable}"
    tab_text "\end{table}"
    file close tab
end

* cells b se [decimals]: r(b) is the coefficient with stars and r(se) the standard error in parentheses
capture program drop cells
program define cells, rclass
    args b se dec
    if "`dec'" == "" local dec 2
    local p = 2 * normal(-abs((`b') / (`se')))
    local star = cond(`p' < 0.01, "^{***}", cond(`p' < 0.05, "^{**}", cond(`p' < 0.10, "^{*}", "")))
    return local b = "@" + strtrim(string(`b', "%12.`dec'f")) + "`star'@"
    return local se = "@(" + strtrim(string(`se', "%12.`dec'f")) + ")@"
end

* tab_est label b se [n] [decimals]: one estimate, with the number of observations, and its standard error below
capture program drop tab_est
program define tab_est
    args label b se n dec
    local count
    if "`n'" != "" & "`n'" != "." local count = strtrim(string(`n', "%15.0fc"))
    cells `b' `se' `dec'
    local coef `"`r(b)'"'
    local err `"`r(se)'"'
    tab_row "`label' & `coef' & `count'"
    tab_row " & `err' &"
end
