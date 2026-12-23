* 10_text_numbers.do - numbers quoted in the text that no table reports, in output/text_numbers.csv
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"
res_open str60 number double(value se p)

* ---------------------------------------------------------------- contests at the podium boundary
load_pairs 3
gen byte near = margin != 0 & abs(mpct) <= 2
gen byte tied = margin == 0
gen byte all = 1
foreach s in all near tied {
    quietly bysort `s' cid: gen byte one = `s' & _n == 1
    quietly count if one
    local n_`s' = r(N)
    drop one
}
post res ("Contests with a 3rd and a 4th place") (`n_all') (.) (.)
post res ("Contests within 2% (Table 1)") (`n_near') (.) (.)
post res ("Contests within 2%, % of all contests") (100 * `n_near' / `n_all') (.) (.)
post res ("Tied contests") (`n_tied') (.) (.)
quietly levelsof federation if near
post res ("Federations within 2%") (`: word count `r(levels)'') (.) (.)
quietly count if near & podium
local all = r(N)
quietly count if near & podium & abs(margin / 2.5 - round(margin / 2.5)) < 0.002
post res ("Margins that are multiples of 2.5 kg, %") (100 * r(N) / `all') (.) (.)

* tied contests: bodyweight of the two lifters
preserve
keep if tied
bysort cid (podium): keep if _N == 2
by cid: gen double gap_bw = bodyweight[1] - bodyweight[2]
keep if podium
quietly count
local all = r(N)
quietly count if gap_bw > 0
post res ("Tied contests: lighter lifter on the podium, %") (100 * r(N) / `all') (.) (.)
quietly count if gap_bw == 0
post res ("Tied contests: same bodyweight, %") (100 * r(N) / `all') (.) (.)
gen double abs_bw = abs(gap_bw)
quietly summarize abs_bw, detail
post res ("Tied contests: median difference in bodyweight (kg)") (r(p50)) (.) (.)
restore

* confidence interval and size of the main estimate, and p-value of the pooled estimate
podreg ret365 if near, column(5) rv(mpct)
post res ("Main estimate, % of the return rate of the 4th place") (100 * r(b) / r(base)) (.) (.)
post res ("Main estimate, lower limit of the 95% interval") (r(b) - 1.96 * r(se)) (.) (.)
post res ("Main estimate, upper limit of the 95% interval") (r(b) + 1.96 * r(se)) (.) (.)
podreg ret365 if near | tied, column(5) rv(mpct)
post res ("Pooled estimate") (r(b)) (r(se)) (2 * normal(-abs(r(b) / r(se))))
* same jump in tied and untied contests
gen byte podium_tied = podium * tied
gen byte used = (near | tied) & !missing(ret365)
bysort cid: egen byte both = total(used)
quietly reghdfe ret365 podium podium_tied c.mpct c.mpct#c.podium $CONTROLS if used & both == 2, absorb(cid) vce(cluster id cid) ///
    keepsingletons
post res ("Tied minus untied contests") (_b[podium_tied]) (_se[podium_tied]) (2 * normal(-abs(_b[podium_tied] / _se[podium_tied])))
* previous-meet DOTS in the main specification
podreg ret365 if near, column(5) rv(mpct)
post res ("10 points of previous-meet DOTS, main specification") (10 * _b[pdots]) (10 * _se[pdots]) (.)

* ---------------------------------------------------------------- entries, attempts and activity
load_podium
gen byte near = margin != 0 & abs(mpct) <= 2
gen byte tied = margin == 0
gen byte several = 100 * (n_entries > 1)
foreach s in near tied {
    foreach d in 1 0 {
        quietly summarize several if `s' & podium == `d', meanonly
        post res ("Another entry at the meet, `=cond(`d', "3rd", "4th")' place, `s', %") (r(mean)) (.) (.)
    }
}
bysort cid (podium): gen byte both = _N == 2 & near & event == "SBD":event & !missing(deadlift3[1], deadlift3[_N], ///
    best3deadlift[1], best3deadlift[_N]) & deadlift3[1] != 0 & deadlift3[_N] != 0
gen byte earlier = (deadlift1 > 0 & !missing(deadlift1)) | (deadlift2 > 0 & !missing(deadlift2))
by cid: replace both = both & earlier[1] & earlier[_N]
quietly count if both & podium
post res ("Full-power contests with attempt records") (r(N)) (.) (.)
podreg prev12 if near, column(5) rv(mpct) unadjusted
post res ("Competed in the 12 months before, 4th place, %") (r(base)) (.) (.)
* meets implied by the higher return rate alone
quietly summarize n_meets if near & !missing(ret365) & !podium, meanonly
local meets = r(mean)
podreg ret365 if near, column(5) rv(mpct)
post res ("Meets implied by the higher return rate") (r(b) / r(base) * `meets') (.) (.)
* pooled estimate in contests without other entries
bysort cid: egen byte single = total(n_entries == 1)
podreg ret365 if (near | tied) & single == 2, column(5) rv(mpct)
post res ("Pooled estimate, contests without other entries") (r(b)) (r(se)) (2 * normal(-abs(r(b) / r(se))))
res_close text_numbers
