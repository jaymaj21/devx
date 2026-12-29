#!/usr/bin/env tclsh

# Top-level launcher for hltdiff tests now stored under hltdiff_tests/.
set base [file dirname [info script]]
source [file join $base hltdiff_tests run_hltdiff_tests.tcl]
