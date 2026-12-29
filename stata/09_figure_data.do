* 09_figure_data.do - points and lines of Figures 1 and 2, and shares of Figure A.1
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"

* ---------------------------------------------------------------- Figures 1 and 2
* 12 bins with equal numbers of lifters on each side of the cutoff within 3%, and linear fits within 2% on each side with
* heteroskedasticity-robust 95% bands, at the boundaries 2nd-3rd, 3rd-4th and 4th-5th
res_open byte k str10 part byte upper double(x y low high n)
forvalues k = 2/4 {
    load_pairs `k'
    keep if margin != 0 & abs(mpct) < 3 & !missing(ret365)
    bysort podium (mpct cid): gen byte bin = max(1, ceil(12 * (_n - 1) / (_N - 1)))
    forvalues d = 0/1 {
        forvalues b = 1/12 {
            quietly summarize mpct if podium == `d' & bin == `b', meanonly
            local x = r(mean)
            quietly summarize ret365 if podium == `d' & bin == `b', meanonly
            post res (`k') ("bin") (`d') (`x') (r(mean)) (.) (.) (r(N))
        }
        quietly regress ret365 mpct if podium == `d' & abs(mpct) < 2, vce(robust)
        forvalues i = 0/40 {
            local x = cond(`d', `i' / 20, `i' / 20 - 2)
            fitted `x'
            post res (`k') ("line") (`d') (`x') (r(y)) (r(low)) (r(high)) (e(N))
        }
    }
}
res_close fig1_fig2_points

* ---------------------------------------------------------------- Figure A.1
* one observation per contest: ties and margins in intervals of 2.5 kg up to 15 kg
res_open byte k byte interval str10 label double(share contests)
local label0 "Tie"
local label1 "0-2.5"
local label2 "2.5-5"
local label3 "5-7.5"
local label4 "7.5-10"
local label5 "10-12.5"
local label6 "12.5-15"
forvalues k = 2/4 {
    load_pairs `k'
    keep if podium
    quietly count
    local all = r(N)
    quietly count if margin == 0
    post res (`k') (0) ("`label0'") (100 * r(N) / `all') (`all')
    forvalues i = 1/6 {
        quietly count if margin > 2.5 * (`i' - 1) & margin <= 2.5 * `i'
        post res (`k') (`i') ("`label`i''") (100 * r(N) / `all') (`all')
    }
}
res_close figA1_margins
