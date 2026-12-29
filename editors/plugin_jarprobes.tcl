

userproc choose_trace_lookup_folder {} {
    if {[catch {package require Tk} tkErr]} {
        error "No folder was specified and Tk is unavailable: $tkErr"
    }
    set folder [tk_chooseDirectory -title "Select folder containing branch probe CSV files"]
    if {$folder eq ""} {
        error "No folder selected"
    }
    return $folder
}

userproc load_trace_lookup_from_csv {{folder ""}} {
    global file_lookup

    if {$folder eq ""} {
        set folder [choose_trace_lookup_folder]
    }
    set folder [file normalize $folder]
    if {![file exists $folder] || ![file isdirectory $folder]} {
        error "Folder not found: $folder"
    }

    array set class_to_file {}
    set tsv_path [file join $folder class_to_file.tsv]
    if {[file exists $tsv_path] && [file isfile $tsv_path]} {
        set fp [open $tsv_path r]
        set cont [read $fp]
        close $fp
        foreach input_line [split $cont "\n"] {
            set input_line [string trim $input_line]
            if {$input_line eq ""} {
                continue
            }
            set fields [split $input_line "\t"]
            if {[llength $fields] < 2} {
                continue
            }
            set class_name [string trim [lindex $fields 0]]
            set loc_file [string trim [lindex $fields 1]]
            if {$class_name eq "" || $loc_file eq ""} {
                continue
            }
            regsub -all {\\} $loc_file {/} loc_file
            set class_to_file($class_name) $loc_file
        }
    }

    set csv_paths [lsort [glob -nocomplain -directory $folder *.csv]]
    foreach csv_path $csv_paths {
        if {[string equal -nocase [file tail $csv_path] "class_to_file.tsv"]} {
            continue
        }

        set fp [open $csv_path r]
        set cont [read $fp]
        close $fp

        set is_first_line 1
        foreach input_line [split $cont "\n"] {
            set input_line [string trim $input_line]
            if {$input_line eq ""} {
                continue
            }
            if {$is_first_line} {
                set is_first_line 0
                if {[string equal -nocase $input_line "id,class,method,where,source,line"]} {
                    continue
                }
            }

            set fields [split $input_line ","]
            if {[llength $fields] < 6} {
                continue
            }

            set tag [string trim [lindex $fields 0]]
            set class_name [string trim [lindex $fields 1]]
            set loc_line [string trim [lindex $fields end]]

            if {$tag eq "" || $class_name eq "" || $loc_line eq ""} {
                continue
            }

            if {[info exists class_to_file($class_name)]} {
                set loc_file $class_to_file($class_name)
            } else {
                set loc_file $class_name
            }

            regsub -all {\\} $loc_file {/} loc_file
            set file_lookup($tag) "$loc_file:$loc_line:"
        }
    }
}
