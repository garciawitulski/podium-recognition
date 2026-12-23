* run_step.do - runs one step with its own log in logs/: do stata/run_step.do 02_main
args step
capture log close _all
log using "$ROOT/logs/`step'.log", text replace name(step)
display as text "started " c(current_date) " " c(current_time)
do "$ROOT/stata/`step'.do"
display as text "finished " c(current_date) " " c(current_time)
log close step
