* 01_build.do - reads the OpenPowerlifting release and builds the two files that every other step uses
* Input : data/raw/openpowerlifting-latest.zip (release of 28 November 2026)
* Output: data/pairs.dta    lifters at adjacent places of the same contest, from 1st-2nd to 6th-7th
*         data/podium.dta   lifters placed 3rd and 4th within 3% of the cutoff or tied, with what they do in the next year
*         output/release_counts.csv
* A contest is one official ranking: federation, date, meet, sex, event, equipment, division and weight class.
version 15
clear all
set more off
do "$ROOT/stata/_programs.do"

* ---------------------------------------------------------------- 1. entries of the release
local here `"`c(pwd)'"'
quietly cd "$WORK"
unzipfile "$OPL", replace
local folder : dir "$WORK" dirs "openpowerlifting-*"
local folder : word 1 of `folder'
local csv : dir "$WORK/`folder'" files "openpowerlifting-*.csv"
local csv : word 1 of `csv'
quietly cd `"`here'"'
import delimited using "$WORK/`folder'/`csv'", varnames(1) case(preserve) encoding("utf-8") bindquote(strict) ///
    stringcols(1/4 6/8 10 27 32/42) numericcols(5 9 11/26 28/31) asdouble clear
gen long row = _n
keep row Name Sex Event Equipment Age Division BodyweightKg WeightClassKg Squat1Kg Squat2Kg Squat3Kg Bench1Kg Bench2Kg ///
    Bench3Kg Deadlift1Kg Deadlift2Kg Deadlift3Kg Best3DeadliftKg TotalKg Place Dots Tested Federation ParentFederation ///
    Date MeetCountry MeetState MeetName
rename *Kg *
rename *, lower
gen int day = date(date, "YMD")
drop date
rename day date
format date %td

* place in the ranking of the contest; other codes mark lifters who are not ranked
gen int rank = real(place) if regexm(place, "^[0-9]+$")
drop place
rename rank place
gen byte is_tested = tested == "Yes"
drop tested
rename is_tested tested

* lifter identifiers in random order, which replace the names
set seed 20261217
bysort name (row): gen double u = runiform() if _n == 1
by name: replace u = u[1]
egen long id = group(u name)
drop u name

* meet, and meets whose name marks a national or international championship
egen long meet = group(federation date meetname), missing
gen byte national = regexm(lower(meetname), ///
    "national|world|international|european|continental|pan am|panam|commonwealth|asian|african|oceania|arnold")
drop meetname

* contest: ranked entries with a total, grouped by the ranking they belong to
gen byte ranked = !missing(place) & total > 0 & !missing(total)
egen long cid = group(federation date meet sex event equipment division weightclass) if ranked

* codes for the remaining text variables
foreach v in sex event equipment federation {
    encode `v', gen(code) label(`v')
    drop `v'
    rename code `v'
}
gen byte open = strpos(lower(division), "open") > 0
gen byte ipf = parentfederation == "IPF"
foreach v in weightclass meetcountry meetstate {
    egen int code = group(`v')
    drop `v'
    rename code `v'
}
drop division parentfederation
compress
save "$WORK/entries.dta", replace

* counts quoted in the text
quietly count
local rows = r(N)
quietly summarize id, meanonly
local lifters = r(max)
quietly summarize meet, meanonly
local meets = r(max)
quietly count if !missing(deadlift3) & deadlift3 != 0
local thirds = r(N)
quietly count if deadlift3 < 0
local missed = 100 * r(N) / `thirds'
res_open str40 name double value
post res ("rows") (`rows')
post res ("lifters") (`lifters')
post res ("meets") (`meets')
post res ("third_deadlifts_missed_pct") (`missed')
res_close release_counts

* ---------------------------------------------------------------- 2. meet dates of each lifter
use row id date ranked place dots using "$WORK/entries.dta", clear
gen byte unranked = !ranked
gen byte podium_day = place <= 3
gen byte ranked_podium_day = ranked & place <= 3
gen byte ranked_win_day = ranked & place == 1
foreach v in podium_day ranked_podium_day ranked_win_day {
    bysort id date: egen byte m = max(`v')
    replace `v' = m
    drop m
}
* DOTS of the first ranked entry of the date
bysort id date (unranked row): gen int n_entries = _N
by id date: gen byte has_rank = ranked[1]
by id date: gen double dots_day = dots[1] if ranked[1]
by id date: keep if _n == 1
keep id date n_entries has_rank dots_day podium_day ranked_podium_day ranked_win_day
bysort id (date): gen int next_date = date[_n + 1]
by id: gen int prev_date = date[_n - 1]
by id: gen int n_prev = _n - 1
by id: gen byte prior_podium = sum(podium_day) - podium_day > 0
bysort id has_rank (date): gen double prev_dots = dots_day[_n - 1] if has_rank
drop has_rank dots_day podium_day
format next_date prev_date %td
save "$WORK/days.dta", replace

* ---------------------------------------------------------------- 3. ranked entries and their contests
use if ranked & !missing(cid) using "$WORK/entries.dta", clear
drop ranked squat? bench?
merge m:1 id date using "$WORK/days.dta", keep(match) nogenerate
bysort cid (place): gen int n_c = _N
by cid: gen int max_place = place[_N]
by cid: gen byte in_order = place == _n
by cid: egen byte complete = min(in_order)
drop in_order
* expected place: rank of the previous-meet DOTS score among the ranked lifters of the contest
gen double minus_dots = -prev_dots
egen int exp_rank = rank(minus_dots), by(cid) track
drop minus_dots
save "$WORK/ranked.dta", replace

* ---------------------------------------------------------------- 4. pairs of lifters at adjacent places
tempfile pairs
forvalues k = 1/6 {
    use if inlist(place, `k', `k' + 1) using "$WORK/ranked.dta", clear
    * one lifter at each of the two places, and an upper total at least as large as the lower one
    bysort cid place: keep if _N == 1
    bysort cid (place): keep if _N == 2
    by cid: gen double rival_total = total[3 - _n]
    by cid: keep if total[1] >= total[2]
    gen byte k = `k'
    gen byte podium = place == `k'
    * the lower lifter leaves the sample after a podium (3rd-4th) or a win (1st-2nd) in another division of the meet
    if `k' == 3 drop if !podium & ranked_podium_day
    if `k' == 1 drop if !podium & ranked_win_day
    drop if missing(bodyweight)
    keep row k cid id podium total rival_total bodyweight age prev_dots n_c date next_date federation sex event ///
        equipment tested
    if `k' > 1 append using "`pairs'"
    save "`pairs'", replace
}
sort k cid podium
order k cid id podium total rival_total date next_date
save "$WORK/pairs_rows.dta", replace
drop row
label variable k "Boundary between places k and k + 1"
label variable cid "Contest"
label variable id "Lifter"
label variable podium "Upper place of the pair (3rd place when k = 3)"
label variable total "Total (kg)"
label variable rival_total "Total of the other lifter of the pair (kg)"
label variable date "Date of the contest"
label variable next_date "Date of the next appearance in the release"
label variable bodyweight "Bodyweight (kg)"
label variable age "Age (years)"
label variable prev_dots "DOTS score at the previous meet"
label variable n_c "Ranked lifters in the contest"
label variable federation "Federation"
label variable sex "Sex"
label variable event "Event"
label variable equipment "Equipment class"
label variable tested "Drug-tested division"
compress
save "$ROOT/data/pairs.dta", replace

* ---------------------------------------------------------------- 5. what the lifters of the podium boundary do next
* margin between 2nd and 3rd place, in % of the 3rd-placed total
use if k == 2 & podium using "$WORK/pairs_rows.dta", clear
gen double gap23 = 100 * (total - rival_total) / rival_total
keep cid gap23
tempfile second
save "`second'"

use if k == 3 using "$WORK/pairs_rows.dta", clear
keep if abs(100 * (total - rival_total) / cond(podium, rival_total, total)) <= 3
merge 1:1 row using "$WORK/ranked.dta", keep(match) nogenerate keepusing(dots deadlift1 deadlift2 deadlift3 best3deadlift ///
    weightclass meetcountry meetstate national open ipf exp_rank max_place complete n_prev prev_date n_entries prior_podium)
merge m:1 cid using "`second'", keep(master match) nogenerate
gen long obs = _n
gen byte prev12 = 100 * (date - prev_date <= 365)
tempfile base
save "`base'"

* entries of these lifters in the 365 days after the contest
keep id
duplicates drop
tempfile lifters
save "`lifters'"
use row id date federation meet event equipment weightclass meetcountry meetstate national open total dots squat? bench? ///
    deadlift? using "$WORK/entries.dta", clear
merge m:1 id using "`lifters'", keep(match) nogenerate
tempfile later
save "`later'"
use obs id date federation event equipment weightclass meetcountry meetstate total dots using "`base'", clear
foreach v in date federation event equipment weightclass meetcountry meetstate total dots {
    rename `v' `v'0
}
joinby id using "`later'"
keep if date > date0 & date <= date0 + 365

* next entry in the same event: total, successful attempts and third deadlift
preserve
keep if event == event0
gen double minus_total = -total
bysort obs (date minus_total row): keep if _n == 1
gen byte bomb_next = 100 * !(total > 0 & !missing(total))
gen double ddots_next = dots - dots0 if !bomb_next
gen double dtotal_next = 100 * (total - total0) / total0 if !bomb_next & equipment == equipment0
gen byte recorded = 0
gen byte good = 0
foreach v of varlist squat1 squat2 squat3 bench1 bench2 bench3 deadlift1 deadlift2 deadlift3 {
    replace recorded = recorded + (!missing(`v') & `v' != 0)
    replace good = good + (!missing(`v') & `v' > 0)
}
gen double good_next = 100 * good / recorded if recorded > 0
gen double best12 = max(cond(deadlift1 > 0, deadlift1, .), cond(deadlift2 > 0, deadlift2, .))
gen double jump_next = 100 * (abs(deadlift3) - best12) / best12 if deadlift3 != 0
gen byte ret_same = 100
keep obs ret_same bomb_next ddots_next dtotal_next good_next jump_next
tempfile next
save "`next'"
restore

* meets of the year, where they are held and in which category the lifter competes
bysort obs meet: gen byte new_meet = _n == 1
gen byte same_fed = 100 * (federation == federation0)
gen byte other_fed = 100 * (federation != federation0)
gen byte nat_12 = 100 * national
gen byte open_12 = 100 * open
gen byte abroad = meetcountry != meetcountry0 & !missing(meetcountry, meetcountry0)
gen byte abroad_12 = 100 * abroad
gen byte away_12 = 100 * (abroad | (meetcountry == meetcountry0 & !missing(meetcountry) & meetstate != meetstate0 ///
    & !missing(meetstate, meetstate0)))
gen byte cls_12 = 100 * (weightclass != weightclass0 & !missing(weightclass))
gen byte eqp_12 = 100 * (equipment != equipment0)
collapse (sum) n_meets = new_meet (max) same_fed other_fed nat_12 open_12 abroad_12 away_12 cls_12 eqp_12, by(obs)
merge 1:1 obs using "`next'", nogenerate
merge 1:1 obs using "`base'", keep(match using) nogenerate
* zero for lifters who do not return, missing for contests without a full year of follow-up
foreach v in n_meets same_fed other_fed nat_12 open_12 abroad_12 away_12 cls_12 eqp_12 ret_same {
    replace `v' = 0 if missing(`v')
    replace `v' = . if date > $END - 365
}
foreach v in bomb_next ddots_next dtotal_next good_next jump_next {
    replace `v' = . if date > $END - 365
}
drop row obs k prev_date dots weightclass meetcountry meetstate
sort cid podium
order cid id podium total rival_total date next_date
label variable cid "Contest"
label variable id "Lifter"
label variable podium "Placed 3rd"
label variable total "Total (kg)"
label variable rival_total "Total of the other lifter of the pair (kg)"
label variable date "Date of the contest"
label variable next_date "Date of the next appearance in the release"
label variable bodyweight "Bodyweight (kg)"
label variable age "Age (years)"
label variable prev_dots "DOTS score at the previous meet"
label variable n_c "Ranked lifters in the contest"
label variable max_place "Highest place recorded in the contest"
label variable complete "Places of the contest form a complete sequence"
label variable exp_rank "Expected place, from the DOTS scores of the previous meets"
label variable gap23 "Margin between 2nd and 3rd place (% of the 3rd-placed total)"
label variable federation "Federation"
label variable ipf "Federation affiliated to the IPF"
label variable sex "Sex"
label variable event "Event"
label variable equipment "Equipment class"
label variable tested "Drug-tested division"
label variable open "Open division"
label variable national "National or international championship"
label variable n_entries "Entries of the lifter at the meet"
label variable n_prev "Earlier meet dates of the lifter"
label variable prior_podium "Podium at an earlier meet"
label variable prev12 "Competed in the 365 days before the contest (0 or 100)"
label variable deadlift1 "First deadlift attempt (kg, negative if failed)"
label variable deadlift2 "Second deadlift attempt (kg, negative if failed)"
label variable deadlift3 "Third deadlift attempt (kg, negative if failed)"
label variable best3deadlift "Best deadlift (kg)"
label variable n_meets "Meets in the next 365 days"
label variable same_fed "Next 365 days: same federation (0 or 100)"
label variable other_fed "Next 365 days: another federation (0 or 100)"
label variable nat_12 "Next 365 days: national or international championship (0 or 100)"
label variable open_12 "Next 365 days: open division (0 or 100)"
label variable abroad_12 "Next 365 days: another country (0 or 100)"
label variable away_12 "Next 365 days: outside the state or country of the contest (0 or 100)"
label variable cls_12 "Next 365 days: another weight class (0 or 100)"
label variable eqp_12 "Next 365 days: another equipment class (0 or 100)"
label variable ret_same "Next 365 days: same event (0 or 100)"
label variable bomb_next "Next meet in the same event: no total (0 or 100)"
label variable ddots_next "Next meet in the same event: change in DOTS"
label variable dtotal_next "Next meet in the same event: change in total, same equipment (%)"
label variable good_next "Next meet in the same event: successful attempts (%)"
label variable jump_next "Next meet in the same event: third deadlift over the best earlier one (%)"
compress
save "$ROOT/data/podium.dta", replace
describe, short

* the two files are distributed as zip archives
quietly cd "$ROOT/data"
zipfile pairs.dta, saving(pairs.zip, replace)
zipfile podium.dta, saving(podium.zip, replace)
quietly cd `"`here'"'
