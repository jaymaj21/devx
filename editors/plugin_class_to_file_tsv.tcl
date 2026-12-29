#!/usr/bin/env tclsh

userproc choose_java_root_folder {} {
    if {[catch {package require Tk} tkErr]} {
        error "No folder was specified and Tk is unavailable: $tkErr"
    }
    set folder [tk_chooseDirectory -title "Select Java source root folder"]
    if {$folder eq ""} {
        error "No folder selected"
    }
    return $folder
}

userproc normalize_slashes {path} {
    return [string map {\\ /} $path]
}

userproc relative_to_current_dir {path} {
    set cwd [file normalize [pwd]]
    set target [file normalize $path]

    set cwdNorm [normalize_slashes $cwd]
    set targetNorm [normalize_slashes $target]

    if {![regexp {^([A-Za-z]:)} $cwdNorm -> cwdDrive]} {
        set cwdDrive ""
    }
    if {![regexp {^([A-Za-z]:)} $targetNorm -> targetDrive]} {
        set targetDrive ""
    }

    if {![string equal -nocase $cwdDrive $targetDrive]} {
        return $targetNorm
    }

    set cwdParts [file split $cwdNorm]
    set targetParts [file split $targetNorm]

    set i 0
    set maxCommon [expr {[llength $cwdParts] < [llength $targetParts] ? [llength $cwdParts] : [llength $targetParts]}]
    while {$i < $maxCommon && [string equal -nocase [lindex $cwdParts $i] [lindex $targetParts $i]]} {
        incr i
    }

    set relParts {}
    set upCount [expr {[llength $cwdParts] - $i}]
    while {$upCount > 0} {
        lappend relParts ..
        incr upCount -1
    }
    foreach part [lrange $targetParts $i end] {
        lappend relParts $part
    }

    if {[llength $relParts] == 0} {
        return .
    }
    return [normalize_slashes [eval file join $relParts]]
}

userproc find_java_files_recursive {folder} {
    set results {}
    foreach entry [glob -nocomplain -directory $folder *] {
        if {[file isdirectory $entry]} {
            foreach child [find_java_files_recursive $entry] {
                lappend results $child
            }
        } elseif {[string equal -nocase [file extension $entry] ".java"]} {
            lappend results $entry
        }
    }
    return $results
}

userproc extract_java_package {javaFile} {
    set fp [open $javaFile r]
    set packageName ""
    while {[gets $fp line] >= 0} {
        set trimmed [string trim $line]
        if {[regexp {^package[ \t]+([A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*)*)[ \t]*;} $trimmed -> packageName]} {
            break
        }
    }
    close $fp
    return $packageName
}

userproc write_class_to_file_tsv {{folder ""} {outfile "class_to_file.tsv"}} {
    if {$folder eq ""} {
        set folder [choose_java_root_folder]
    }

    set root [file normalize $folder]
    if {![file exists $root] || ![file isdirectory $root]} {
        error "Folder not found: $folder"
    }

    set outfile [file normalize $outfile]
    file mkdir [file dirname $outfile]

    set javaFiles [lsort [find_java_files_recursive $root]]
    set fp [open $outfile w]
    set err [catch {
        foreach javaFile $javaFiles {
            set classStem [file rootname [file tail $javaFile]]
            set packageName [extract_java_package $javaFile]
            if {$packageName eq ""} {
                set fqcn $classStem
            } else {
                set fqcn "${packageName}.${classStem}"
            }
            set relPath [relative_to_current_dir $javaFile]
            puts $fp "$fqcn\t$relPath"
        }
    } errMsg]
    close $fp
    if {$err} {
        error $errMsg
    }
}
