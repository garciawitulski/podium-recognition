* 00_setup.do - installs the user-written packages ftools and reghdfe
* Run it once. Version 9.2.0 of rdrobust, the last one that runs in Stata 15, comes with the repository in stata/ado/.
version 15
clear all
set more off
ssc install ftools, replace
ssc install reghdfe, replace
which reghdfe
