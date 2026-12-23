* 00_setup.do - installs the user-written packages: ftools, reghdfe and rdrobust
* Run it once, from the folder of the repository.
version 15
clear all
set more off
ssc install ftools, replace
ssc install reghdfe, replace
* version 9.2.0 of rdrobust, which runs in Stata 15; later versions need Stata 16. If Stata cannot open the address, download
* the files of that folder and write the path of the copy in from()
net install rdrobust, from("https://raw.githubusercontent.com/rdpackages/rdrobust/60c61fe/stata") replace
which reghdfe
which rdrobust
