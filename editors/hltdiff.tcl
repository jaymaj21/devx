
set tmpdir "/JMWrap";
package require Thread;
set spectral_version "0.0.2"
set regroot {HKEY_CURRENT_USER\Software\tcltktools}

# In standalone/test contexts this command may be absent.
if {[info commands cmd_to_editor] eq ""} {
    proc cmd_to_editor {} { return 0 }
}


# The following block is used in freewrap mode of execution
catch {
    set tmpdir [pwd]
    if {[file exists "/tmp"]} {set tmpdir "/tmp"}
    catch {set tmpdir $::env(TRASH_FOLDER)} ;# very old Macintosh. Mac OS X doesn't have this.
    catch {set tmpdir $::env(TMP)}
    catch {set tmpdir $::env(TEMP)}
    puts stderr "TEMP folder is $tmpdir";
    append env(PATH) ";" "$tmpdir\\wbin"
    regsub -all {\\} $tmpdir {/} tmpdir
    package require zvfs
    
    file copy -force /JMWrap/JMWrap.zip $tmpdir
    
    if {![file exists "$tmpdir/spectral_${spectral_version}.txt"]} {
        zvfs::mount $tmpdir/JMWrap.zip /JMWrap
        #set flist {HtmlClipboard agrep ansi2knr basename bc bison bunzip2 bzip2 bzip2recover cat chgrp chmod chown cksum cmp comm compress cp csplit cut date dc dd df diff diff3 dircolors dirname du echo egrep env expand expr factor fgrep find flex fmt fold fsplit gawk gclip gplay grep gsar gunzip gzip head id indent install join jwhois less lesskey ln logname ls m4 make makedepend makemsg man md5sum mkdir mkfifo mknod mv mvdir nl od paste patch pathchk pclip pr printenv printf ptx pwd recode rm rman rmdir sdiff sed seq sha1sum shar sleep sort split stego su sum sync tac tail tar tee test touch tr tsort type uname unexpand uniq unrar unshar unzip uudecode uuencode wc wget which whoami xargs yes zcat zip zsh};
        #foreach file $flist { file copy -force "/JMWrap/wbin/${file}.exe" $tmpdir; }
        file copy -force "/JMWrap/wbin/unzip.exe" $tmpdir
        exec $tmpdir/unzip.exe -o "${tmpdir}/JMWrap.zip" -d "${tmpdir}/"
        set fp [open "$tmpdir/spectral_${spectral_version}.txt" w];
        puts $fp $spectral_version;
        close $fp;
        set exes [glob "${tmpdir}/wbin/*.exe"];
        puts stderr $exes;

    }
    
} msg;
puts stderr $msg;


catch {
  source "/JMWrap/config.cfg"
} msg;


console show;

catch {
        foreach util {HtmlClipboard agrep ansi2knr basename bc bison bunzip2 bzip2 bzip2recover cat chgrp chmod chown cksum cmp comm compress cp csplit cut date dc dd df diff diff3 dircolors dirname du echo egrep env expand factor fgrep find flex fmt fold fsplit gawk gclip gplay grep gsar gunzip gzip head id indent install jwhois less lesskey ln logname ls m4 make makedepend makemsg man md5sum mkdir mkfifo mknod mv mvdir nl od paste patch pathchk pclip pr printenv printf ptx recode rm rman rmdir sdiff sed seq sha1sum shar sleep sort  stego su sum sync tac tail tar tee test touch tr tsort type uname unexpand uniq unrar unshar unzip uudecode uuencode wc wget which whoami xargs yes zcat zip} { 
            proc $util {args} "
                eval \"exec $util \$args\"
            "
         }
     }

    catch {
        namespace eval totk {
            
            proc initialize args {info procs}
            proc finalize args {}
            proc clear args {}
            proc flush {handle} {
                flush $handle
            }
            proc write {handle data} {
                if {$data == ""} return;
                set target .status;
                if {[cmd_to_editor]} { set target .t}

                if {[winfo exists $target]} {
                    catch {$target insert end $data}
                } elseif {[winfo exists .t]} {
                    catch {.t insert end $data}
                } else {
                    catch {puts -nonewline stderr $data}
                }
            }
            namespace export *
            namespace ensemble create
        }
        
        chan push stdout totk 
    } 

#!/bin/sh
#-*-tcl-*-
# the next line restarts using wish \
exec wish "$0" -- ${1+"$@"}

###############################################################################
#
# TkDiff -- A graphical front-end to diff for Unix and Windows.
# Copyright (C) 1994-1998 by John M. Klassa.
# Copyright (C) 1999-2001 by AccuRev Inc.
# Copyright (C) 2002-2005 by John M. Klassa.
#
# TkDiff Home Page: http://tkdiff.sourceforge.net
#
# Usage:  see "tkdiff -h" or "tkdiff --help"
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 2 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.        See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
###############################################################################

package require Tk 8.0
# Use the same exact-file/identity and verified sibling-temp replacement
# contract as the main Spectral editor. Missing helper must not allow
# an unguarded HLT merge.
source [file join [file dirname [file normalize [info script]]] spectral_tk_source_guard.tcl]

# Change to t for trace info on stderr
set g(debug) f

# get this out of the way -- we want to draw the whole user interface
# behind the scenes, then pop up in all of its well-laid-out glory
set screenWidth [winfo vrootwidth .]
set screenHeight [winfo vrootheight .]
wm withdraw .

# set a couple o' globals that we might need sooner than later
set g(name) "TkDiff"
set g(version) "4.2"
set g(started) 0

# FIXME - move to preferences
option add "*TearOff" false 100
option add "*BorderWidth" 1 100
option add "*ToolTip.background" LightGoldenrod1
option add "*ToolTip.foreground" black

# determine the windowing platform, since there are different ways to
# do this for different versions of tcl
if {[catch {tk windowingsystem} g(windowingSystem)]} {
    if {"$::tcl_platform(platform)" == "windows"} {
        set g(windowingSystem) "win32"
    } elseif {"$::tcl_platform(platform)" == "unix"} {
        set g(windowingSystem) "x11"
    } elseif {"$::tcl_platform(platform)" == "macintosh"} {
        set g(windowingSystem) "classic"
    } else {
        # this should never happen, but just to be sure...
        set g(windowingSystem) "x11"
    }
}

# determine the name of the temporary directory and the name of
# the rc file, both of which are dependent on the platform.
# This is overridden by the preference in .tkdiffrc except for the very first
# time you run
switch -- $::tcl_platform(platform) {
windows {
        if {[info exists ::env(TEMP)]} {
            set opts(tmpdir) [file nativename $::env(TEMP)]
        } else {
            set opts(tmpdir) C:/temp
        }
        set basercfile "_tkdiff.rc"
        # Native look for toolbar
        set opts(fancyButtons) 1
        set opts(relief) flat
    }
default {
        if {[info exists ::env(TMPDIR)] && $g(windowingSystem) != "aqua"} {
            # MacOS X sets TMPDIR to something like /var/folders/uC/uCFr1z6qESSEYkTuOsevX++++yw/-Tmp-/
            # don't let it do that
            set opts(tmpdir) $::env(TMPDIR)
        } else {
            set opts(tmpdir) /tmp
        }
        set basercfile ".tkdiffrc"
        # Native look for toolbar
        set opts(fancyButtons) 0
        set opts(relief) raised
    }
}

# compute preferences file location. Note that TKDIFFRC can hold either
# a directory or a file, though we document it as being a file name
if {[info exists ::env(TKDIFFRC)]} {
    set rcfile $::env(TKDIFFRC)
    if {[file isdirectory $rcfile]} {
        set rcfile [file join $rcfile $basercfile]
    }
} elseif {[info exists ::env(HOME)]} {
    set rcfile [file join $::env(HOME) $basercfile]
} else {
    set rcfile [file join "/" $basercfile]
}

# Where should we start?  MacOSX apps want to start in / which is obnoxious
if {[pwd] == "/"} {
    if {[info exists ::env(HOME)]} {
       catch {cd $::env(HOME)}
    }
}

# Try to find a pleasing native look for each platform.
# Fonts.
set sysfont [font actual system]
#debug-info "system font: $sysfont"

# See what the native menu font is
. configure -menu .native
menu .native
set menufont [lindex [.native configure -font] 3]
destroy .native

# Find out what the tk default is
label .testlbl -text "LABEL"
set w(background) [lindex [.testlbl cget -background] 0]
set w(foreground) [lindex [.testlbl cget -foreground] 0]
set labelfont [lindex [.testlbl configure -font] 3]
destroy .testlbl

text .testtext
set textfont [lindex [.testtext configure -font] 3]
destroy .testtext

entry .testent
set w(selcolor) [lindex [.testent configure -selectbackground] 4]
set entryfont [lindex [.testent configure -font] 3]
destroy .testent

#debug-info "menufont $menufont"
#debug-info "labelfont $labelfont"
#debug-info "textfont $textfont"
#debug-info "entryfont $entryfont"

set fs [lindex $textfont 1]
if {$fs == ""} {
  # This happens on Windows in tk8.5
  # You get {TkDefaultFont} instead of {fixed 12} or whatever
  # Then when you add "bold" to it you have a bad spec
  set fa [font actual $textfont]
  #puts " actual font: $fa"
  set fm [lindex $fa 1]
  set fs [lindex $fa 3]
  set textfont [list $fm $fs]
}
set font [list $textfont]
set bold [list [concat $textfont bold]]
#debug-info "font: $font"
#debug-info "bold: $bold\n"
option add *Label.font $labelfont userDefault
option add *Button.font $labelfont userDefault
option add *Menu.font $menufont userDefault
option add *Entry.font $entryfont userDefault

# This makes tk_messageBox use our font.  The default tends to be terrible
# no matter what platform
option add *Dialog.msg.font $labelfont userDefault

# Initialize arrays
array set g {
    ancfileset      0
    conflictset     0
    ancfile         ""
    changefile      "tkdiff-change-bars.out"
    destroy         ""
    ignore_event,1  0
    ignore_event,2  0
    ignore_hevent,1 0
    ignore_hevent,2 0
    initOK          0
    mapborder       0
    mapheight       0
    mergefile       ""
    returnValue     0
    showmerge       0
    started         0
    mergefileset    0
    tempfiles       ""
    thumbMinHeight  10
    thumbHeight     10
    thumbDeltaY     0
}

array set finfo {
    f,1          ""
    f,2          ""
    pth,1        ""
    pth,2        ""
    revs,1       ""
    revs,2       ""
    lbl,1        ""
    lbl,2        ""
    userlbl,1    ""
    userlbl,2    ""
    title        {}
    tmp,1        0
    tmp,2        0
}
set uniq 0

# These options may be changed at runtime
array set opts {
    autocenter        1
    autoselect        0
    colorcbs          0
    customCode        {}
    diffcmd           "diff"
    ignoreblanksopt   "-b"
    ignoreblanks      0
    editor            ""
    filetypes         {{{All Files} *} {{Text Files} .txt} {{TclFiles} .tcl}}
    geometry          "80x30"
    showcbs           1
    showln            1
    showmap           1
    showlineview      0
    showinline1       0
    showinline2       1
    syncscroll        1
    toolbarIcons      1
    tagcbs            0
    tagln             0
    tagtext           1
    tabstops          8
}

# reporting options
array set report {
    doSideLeft                0
    doLineNumbersLeft         1
    doChangeMarkersLeft       1
    doTextLeft                1
    doSideRight               1
    doLineNumbersRight        1
    doChangeMarkersRight      1
    doTextRight               1
    filename                  "tkdiff.out"
}

if {[string first "color" [winfo visual .]] >= 0} {
    # We have color
    # (but, let's not go crazy...)

    set colordel Tomato
    set colorins PaleGreen
    set colorchg DodgerBlue

    array set opts [subst {
        textopt    "-background white -foreground black -font $font"
        currtag    "-background #ffbf00 -foreground black -font $bold -relief solid -borderwidth 1"
        difftag    "-background gray"
        deltag     "-background $colordel -font $bold"
        instag     "-background $colorins -font $bold"
        chgtag     "-background LightSteelBlue"
        overlaptag "-background yellow"
        bytetag    "-background blue -foreground white"
        inlinetag  "-background $colorchg -font $bold"
        -          "-background $colordel -foreground $colorins"
        +          "-background $colorins -foreground $colordel"
        !          "-background $colorchg -foreground $colorchg"
        ?          "-background yellow -foreground yellow"
        mapins     "$colorins"
        mapdel     "$colordel"
        mapchg     "$colorchg"
    }]

} else {
    # Assume only black and white
    set bg "black"
    array set opts [subst {
        textopt    "-background white -foreground black -font $font"
        currtag    "-background black -foreground white -font $bold -relief solid -borderwidth 1"
        difftag    "-background white -foreground black -font $bold"
        deltag     "-background black -foreground white"
        instag     "-background black -foreground white"
        chgtag     "-background black -foreground white"
        overlaptag "-background black -foreground white"
        bytetag    "-underline 1"
        inlinetag  "-underline 1"
        -          "-background black -foreground white"
        +          "-background black -foreground white"
        !          "-background black -foreground white"
        ?          "-background black -foreground white"
        mapins     "black"
        mapdel     "black"
        mapchg     "black"
    }]
}

# make sure wrapping is turned off. This might piss off a few people,
# but it would screw up the display to have things wrap
set opts(textopt) "$opts(textopt) -wrap none"

# This proc is used in the rc file
proc define {name value} {
    global opts
    set opts($name) $value
}

# Source the rc file, which may override some of the defaults
# Any errors will be reported. Before doing so, we need to define the
# "define" proc, which lets the rc file have a slightly more human-friendly
# interface. Old-style .rc files should still load just fine for now, though
# it ought to be noted new .rc files won't be able to be processed by older
# versions of TkDiff. That shouldn't be a problem.
if {[file exists $rcfile]} {
    if {[catch {source $rcfile} error]} {
        set startupError [join [list "There was an error in processing your \
          startup file." "\n$g(name) will still run, but some of your \
          preferences" "\nmay not be in effect." "\n\nFile: $rcfile" \
          "\nError: $error"] " "]
    }
}

# a hack to handle older preferences files...
# if the user has a diffopt defined in their rc file, we'll magically
# convert that to diffcmd...
if {[info exists opts(diffopt)]} {
    if {[catch {set opts(diffcmd) [linsert $opts(diffopt) 0 diff]} msg]} {
        set opts(diffcmd) [list diff]
        set startupError "Old diffopt preference is not a literal Tcl list: $msg. Default diff selected; review General preferences."
    }
}

# Work-around for bad font approximations,
# as suggested by Don Libes (libes@nist.gov).
catch {tk scaling [expr {100.0 / 72}]}

###############################################################################
#
# HERE BEGIN THE PROCS
###############################################################################

###############################################################################
# Exit with proper code
###############################################################################
proc do-exit {{returncode {}}} {
    debug-info "do-exit ($returncode)"
    global g

    if {$returncode eq "" && ![merge-confirm-exit]} {return}
    # we don't particularly care if del-tmp fails.
    catch {del-tmp}
    if {$returncode == ""} {
        set returncode $g(returnValue)
    }
    # exit with an appropriate return value
    exit $returncode
}

###############################################################################
# Modal error dialog.
###############################################################################
proc do-error {msg} {
    debug-info "do-error ($msg)"
    global g

    tk_messageBox -message "$msg" -title "$g(name): Error" -icon error -type ok
}

###############################################################################
# Throw up a modal error dialog or print a message to stderr.  For
# Unix we print to stderr and exit if the main window hasn't been
# created, otherwise put up a dialog and throw an exception.
###############################################################################
proc fatal-error {msg} {
    debug-info "fatal-error ($msg)"
    global g tcl_platform

    if {$g(started)} {
        tk_messageBox -title "Error" -icon error -type ok -message $msg
        do-exit 2
    } else {
        puts stderr $msg
        del-tmp
        do-exit 2
    }
}

###############################################################################
# Return the name of a temporary file
###############################################################################
proc tmpfile {n {suffix ""}} {
    #debug-info "tmpfile ($n)"
    global g opts
    global uniq
    set uniq [expr ($uniq + 1) ]
    set tmpdir [file nativename $opts(tmpdir)]
    if {$suffix ni {"" .hlt}} {error "Unsupported comparison temp suffix."}
    set tmpfile [file join $tmpdir "[pid]-$n-$uniq$suffix"]
    set access [list RDWR CREAT EXCL TRUNC]
    set perm 0600
    if {[catch {open $tmpfile $access $perm} fid ]} {
        # something went wrong
        error "Failed creating temporary file: $fid"
    }
    close $fid
    lappend g(tempfiles) $tmpfile
    debug-info "temp file $tmpfile"
    return $tmpfile
}

###############################################################################
# Execute a command.
# Returns "$stdout $stderr $exitcode" if exit code != 0
###############################################################################
# Literal local child-process boundary. Tcl exec itself interprets
# pipeline/redirection/background tokens even when given argv by list
# expansion, so reject those words too. The executable and its normal
# options remain a trusted local preference, never received scripts.
proc hlt:validateArgv {argv} {
    if {[catch {set n [llength $argv]}] || !$n || $n>1024 ||
        [lindex $argv 0] eq "" || [string match -* [lindex $argv 0]]} {
        error "Comparison command must be a nonempty Tcl argument list."
    }
    foreach word $argv {
        if {[string first \x00 $word]>=0 || [string length $word]>32768 ||
            $word eq "&" || [regexp {^(\||<|>|2>)} $word]} {
            error "Process pipelines, redirections and background operators are not comparison arguments."
        }
    }
    return $argv
}

proc hlt:ownedCapture {dir name} {
    set ch [file tempfile path [file join $dir "spectral-$name-XXXXXX"]]
    set path [file normalize $path]
    try {
        file lstat $path info
        if {[file dirname $path] ne $dir || $info(type) ne "file"} {
            error "Could not create a regular owned comparison capture."
        }
        fconfigure $ch -encoding binary -translation binary
        return [list $ch $path [list $info(dev) $info(ino)]]
    } on error {msg opts} {
        catch {close $ch}
        catch {file delete $path}
        return -options $opts $msg
    }
}
proc hlt:readCapture {record limit} {
    lassign $record ch path identity
    file lstat $path info
    if {$info(type) ne "file" || [list $info(dev) $info(ino)] ne $identity ||
        $info(size)>$limit} {error "Comparison process output exceeded its capture limit or identity changed."}
    seek $ch 0 start
    set bytes [read $ch [expr {$limit+1}]]
    file lstat $path afterInfo
    if {[string length $bytes]>$limit || [string length $bytes]!=$info(size) || ![eof $ch] ||
        $afterInfo(type) ne "file" || [list $afterInfo(dev) $afterInfo(ino)] ne $identity ||
        $afterInfo(size)!=$info(size) || $afterInfo(mtime)!=$info(mtime) || $afterInfo(ctime)!=$info(ctime)} {
        error "Comparison process output was incomplete or too large."
    }
    return $bytes
}
proc hlt:releaseCapture {record} {
    if {$record eq ""} return
    lassign $record ch path identity
    catch {close $ch}
    if {![catch {file lstat $path info}] && $info(type) eq "file" &&
        [list $info(dev) $info(ino)] eq $identity} {catch {file delete $path}}
}
proc hlt:run-command-argv {argv {outLimit 134217728} {errLimit 1048576}} {
    global opts
    hlt:validateArgv $argv
    foreach limit [list $outLimit $errLimit] {
        if {![string is integer -strict $limit] || $limit<0 || $limit>134217728} {error "Invalid child output read limit."}
    }
    set dir [file normalize $opts(tmpdir)]
    if {![file isdirectory $dir]} {error "Comparison temporary directory does not exist."}
    set outRecord "";set errRecord ""
    try {
        set outRecord [hlt:ownedCapture $dir diff-out]
        set errRecord [hlt:ownedCapture $dir diff-err]
        # Only our two fixed channel redirects are recognized by exec.
        # No shell, string-to-script conversion, or dynamic evaluation.
        set failed [catch {exec -- {*}$argv >@ [lindex $outRecord 0] 2>@ [lindex $errRecord 0]} message options]
        set stdout [hlt:readCapture $outRecord $outLimit]
        set stderr [hlt:readCapture $errRecord $errLimit]
        set status 0
        if {$failed} {
            set code [dict get $options -errorcode]
            if {[lindex $code 0] eq "CHILDSTATUS"} {
                set status [lindex $code 2]
            } else {
                set status -1
                if {$stderr eq ""} {set stderr [encoding convertto utf-8 $message]}
            }
        }
        return [list $stdout $stderr $status]
    } finally {
        hlt:releaseCapture $outRecord
        hlt:releaseCapture $errRecord
    }
}
proc hlt:diffArgv {left right} {
    global opts
    # Tcl lists preserve executable paths and arguments including spaces.
    # Absolute operands cannot be mistaken for exec redirection/options.
    set argv $opts(diffcmd)
    hlt:validateArgv $argv
    if {$opts(ignoreblanks)} {set argv [concat $argv $opts(ignoreblanksopt)]}
    lappend argv [file normalize $left] [file normalize $right]
    return [hlt:validateArgv $argv]
}
proc hlt:diffLineCount {path} {
    # GNU normal diff counts LF-delimited records, including one final
    # unterminated line. Count actual effective operands, not Tk indices.
    # Limit input size as well as read-back size; this is not a child
    # process CPU/time/disk sandbox.
    set limit 134217728
    file stat $path info
    if {$info(type) ne "file" || $info(size)>$limit} {
        error "Comparison operand is not a bounded regular file (128 MiB maximum)."
    }
    if {$::tcl_platform(platform) eq "unix"} {set ch [open $path {RDONLY NONBLOCK}]} else {set ch [open $path rb]}
    set total 0;set lines 0;set last ""
    try {
        fconfigure $ch -encoding binary -translation binary
        while {1} {
            set chunk [read $ch 65536]
            set size [string length $chunk]
            if {!$size} {
                if {![eof $ch]} {error "Comparison input could not be read completely."}
                break
            }
            incr total $size
            if {$total>$limit} {error "Comparison input exceeds 128 MiB."}
            incr lines [regexp -all {\n} $chunk]
            if {$lines>2000000} {error "Comparison input exceeds two million LF-delimited records."}
            set last [string index $chunk end]
        }
    } finally {close $ch}
    if {$total!=$info(size)} {error "Comparison input changed while counting lines."}
    if {$total && $last ne "\n"} {incr lines}
    if {$lines>2000000} {error "Comparison input exceeds two million LF-delimited records."}
    return $lines
}

proc hlt:normalDiffHeaders {stdout status leftLines rightLines} {
    if {$status==0} {
        if {$stdout ne ""} {error "A successful identical-file diff returned unexpected output."}
        return {}
    }
    if {$status!=1} {error "Comparison did not produce normal diff status 0 or 1."}
    set result {};set current {};set oldSeen 0;set newSeen 0;set separator 0;set lastLeft -1;set lastRight -1
    set lines [split $stdout "\n"]
    if {[lindex $lines end] eq ""} {set lines [lrange $lines 0 end-1]}
    foreach raw $lines {
        # diff's Windows output may have a CR before the protocol LF.
        set line [string trimright $raw "\r"]
        if {[regexp {\A(0|[1-9][0-9]{0,8})(?:,(0|[1-9][0-9]{0,8}))?([acd])(0|[1-9][0-9]{0,8})(?:,(0|[1-9][0-9]{0,8}))?\Z} $line -> a z op c y]} {
            if {$current ne ""} {
                lassign $current oldCount newCount previousOp
                if {$oldSeen!=$oldCount || $newSeen!=$newCount || ($previousOp eq "c" && !$separator)} {
                    error "Normal diff output has incomplete hunk contents."
                }
            }
            if {$z eq ""} {set z $a}
            if {$y eq ""} {set y $c}
            if {$a>$z || $c>$y || $z>$leftLines || $y>$rightLines ||
                ($op eq "a" && ($a!=$z || $c<1)) ||
                ($op eq "d" && ($c!=$y || $a<1)) ||
                ($op eq "c" && ($a<1 || $c<1)) ||
                $a<$lastLeft || $c<$lastRight ||
                ($a==$lastLeft && $c==$lastRight)} {
                error "Normal diff hunk is outside its reviewed operands or out of order."
            }
            set oldCount [expr {$op eq "a" ? 0 : $z-$a+1}]
            set newCount [expr {$op eq "d" ? 0 : $y-$c+1}]
            set current [list $oldCount $newCount $op]
            set oldSeen 0;set newSeen 0;set separator 0
            set lastLeft $z;set lastRight $y
            lappend result $line
            if {[llength $result]>250000} {error "Comparison exceeds 250000 normal diff hunks."}
            continue
        }
        if {$current eq ""} {error "Expected normal diff hunk headers, not unified, binary or diagnostic output."}
        lassign $current oldCount newCount op
        if {[string first "< " $line]==0 && !$separator && $oldSeen<$oldCount} {
            incr oldSeen
        } elseif {$line eq "---" && $op eq "c" && !$separator && $oldSeen==$oldCount} {
            set separator 1
        } elseif {[string first "> " $line]==0 && ($op eq "a" || $separator) && $newSeen<$newCount} {
            incr newSeen
        } elseif {[string first "\\ " $line]==0 && ($oldSeen || $newSeen)} {
            # GNU diff's missing-final-newline annotation is not code.
            continue
        } else {error "Unexpected normal diff hunk content."}
    }
    if {$current eq ""} {error "Diff reported differences but no normal diff hunks."}
    lassign $current oldCount newCount op
    if {$oldSeen!=$oldCount || $newSeen!=$newCount || ($op eq "c" && !$separator)} {
        error "Normal diff output ended before its hunk was complete."
    }
    return $result
}
proc hlt:runNormalDiff {left right} {
    set argv [hlt:diffArgv $left $right]
    set leftLines [hlt:diffLineCount [lindex $argv end-1]]
    set rightLines [hlt:diffLineCount [lindex $argv end]]
    show-info "Executing local comparison: $argv"
    lassign [hlt:run-command-argv $argv] stdout stderr status
    if {$status ni {0 1} || $stderr ne ""} {
        set diagnostic [encoding convertfrom [encoding system] $stderr]
        error "Comparison process did not complete normally (status $status). $diagnostic"
    }
    return [list $status [hlt:normalDiffHeaders $stdout $status $leftLines $rightLines]]
}
proc hlt:recordAncestorHeaders {side headers} {
    global g
    if {$side ni {l r}} {error "Unknown ancestor comparison side."}
    set g(diff3$side) {}
    foreach line $headers {
        regexp {^([0-9]+)(?:,([0-9]+))?} $line -> s e
        if {$e eq ""} {set e $s}
        lappend g(diff3$side) $s
        for {set i $s} {$i<=$e} {incr i} {set g(diff3${side}$i) 1}
    }
}

###############################################################################
# Return the smallest of two values
###############################################################################
proc min {a b} {
    return [expr {$a < $b ? $a : $b}]
}

###############################################################################
# Return the largest of two values
###############################################################################
proc max {a b} {
    return [expr {$a > $b ? $a : $b}]
}

###############################################################################
# Toggle change bars
###############################################################################
proc do-show-changebars {{show {}}} {
    global opts
    global w

    if {$show != {}} {
        set opts(showcbs) $show
    }

    if {$opts(showcbs)} {
        grid $w(LeftCB) -row 0 -column 2 -sticky ns
        grid $w(RightCB) -row 0 -column 1 -sticky ns
    } else {
        grid forget $w(LeftCB)
        grid forget $w(RightCB)
    }
}

###############################################################################
# Toggle ignore white spaces
###############################################################################
proc do-show-ignoreblanks {{showIgn {}}} {
    global opts
    global finfo

    if {$showIgn != {}} {
        set opts(ignoreblanks) $showIgn
    }
    if {$finfo(pth,1) != {} && $finfo(pth,2) != {}} {
        recompute-diff
    }
}

###############################################################################
# Toggle line numbers.
###############################################################################
proc do-show-linenumbers {{showLn {}}} {
    global opts
    global w

    if {$showLn != {}} {
        set opts(showln) $showLn
    }

    if {$opts(showln)} {
        grid $w(LeftInfo) -row 0 -column 1 -sticky nsew
        grid $w(RightInfo) -row 0 -column 0 -sticky nsew
    } else {
        grid forget $w(LeftInfo)
        grid forget $w(RightInfo)
    }
}

###############################################################################
# Show line numbers in info windows
###############################################################################
proc draw-line-numbers {} {
    debug-info "draw-line-numbers ()"
    global g
    global w

    $w(LeftInfo) configure -state normal
    $w(RightInfo) configure -state normal
    $w(LeftCB) configure -state normal
    $w(RightCB) configure -state normal

    set lines(Left) [lindex [split [$w(LeftText) index end-1lines] .] 0]
    set lines(Right) [lindex [split [$w(RightText) index end-1lines] .] 0]

    # Smallest line count
    set minlines [min $lines(Left) $lines(Right)]

    # cache all the blank lines for the info and cb windows, and do
    # one big insert after we're done. This seems to be much quicker
    # than inserting them in the widgets one line at a time.
    set linestuff {}
    set cbstuff {}
    for {set i 1} {$i < $minlines} {incr i} {
        append linestuff "$i\n"
        append cbstuff " \n" ;# for now, just put in place holders...
    }

    $w(LeftInfo) insert end $linestuff
    $w(RightInfo) insert end $linestuff
    $w(LeftCB) insert end $cbstuff
    $w(RightCB) insert end $cbstuff

    # Insert remaining line numbers. We'll cache the stuff to be
    # inserted so we can do just one call in to the widget. This
    # should be much faster, relatively speaking, then inserting
    # data one line at a time.
    foreach mod {Left Right} {
        set linestuff {}
        set cbstuff {}
        for {set i $minlines} {$i < $lines($mod)} {incr i} {
            append linestuff "$i\n"
            append cbstuff " \n" ;# for now, just put in place holders...
        }
        $w(${mod}Info) insert end $linestuff
        $w(${mod}CB) insert end $cbstuff
    }

    $w(LeftCB) configure -state disabled
    $w(RightCB) configure -state disabled

    $w(LeftInfo) configure -state disabled
    $w(RightInfo) configure -state disabled
}

###############################################################################
# Pop up a window for file merge.
###############################################################################
proc popup-merge {{writeproc merge-write-file}} {
    debug-info "popup-merge ($writeproc)"
    global g
    global w
    global opts

    if {$g(mergefileset)} {
        return [$writeproc]
    }

    set path [tk_getSaveFile -defaultextension "" \
      -filetypes $opts(filetypes) \
      -initialfile [file nativename $g(mergefile)]]

    if {[string length $path] > 0} {
        if {$writeproc eq "merge-write-file"} {
            if {[catch {hlt:verifyReviewInputs;hlt:bindMergeTarget $path} msg]} {
                do-error "Cannot select merge output: $msg"
                return 0
            }
        }
        set g(mergefile) $path
        return [$writeproc]
    }
    return 0
}

###############################################################################
# Split a file containing CVS conflict markers into two temporary files
#    name        Name of file containing conflict markers
# Returns the names of the two temporary files and the names of the
# files that were merged
###############################################################################
proc split-conflictfile {name} {
    debug-info "conflicts ($name)"
    global g opts

    set first ${name}.1
    set second ${name}.2

    set temp1 [tmpfile 1]
    set temp2 [tmpfile 2]

    if {[catch {set input [open $name r]}]} {
        fatal-error "Couldn't open file '$name'"
    }
    set first [open $temp1 w]
    set second [open $temp2 w]

    set firstname ""
    set secondname ""
    set output 3

    set firstMatch ""
    set secondMatch ""
    set thirdMatch ""

    while {[gets $input line] >= 0} {
        if {$firstMatch == ""} {
            if {[regexp {^<<<<<<<* +(.*)} $line]} {
                set firstMatch {^<<<<<<<* +(.*)}
                set secondMatch {^=======*}
                set thirdMatch {^>>>>>>>* +(.*)}
            } elseif {[regexp {^>>>>>>>* +(.*)} $line]} {
                set firstMatch {^>>>>>>>* +(.*)}
                set secondMatch {^<<<<<<<* +(.*)}
                set thirdMatch {^=======*}
            }
        }
        if {$firstMatch != ""} {
            if {[regexp $firstMatch $line]} {
                set output 2
                if {$secondname == ""} {
                    regexp $firstMatch $line all secondname
                }
            } elseif {[regexp $secondMatch $line]} {
                set output 1
                if {$firstname == ""} {
                    regexp $secondMatch $line all firstname
                }
            } elseif {[regexp $thirdMatch $line]} {
                set output 3
                if {$firstname == ""} {
                    regexp $thirdMatch $line all firstname
                }
            } else {
                if {$output & 1} {
                    puts $first $line
                }
                if {$output & 2} {
                    puts $second $line
                }
            }
        } else {
            puts $first $line
            puts $second $line
        }
    }
    close $input
    close $first
    close $second

    if {$firstname == ""} {
        set firstname "old"
    }
    if {$secondname == ""} {
        set secondname "new"
    }

    return "{$temp1} {$temp2} {$firstname} {$secondname}"
}

###############################################################################
# Get a revision of a file
#   f            file name
#   index   index in finfo array
#   r            revision, "" for head revision
###############################################################################
# Literal revision retrieval with exact protected, locally owned output.
proc hlt:vcsExecutable {name} {
    if {$::tcl_platform(platform) eq "windows"} {return "$name.exe"}
    return $name
}
proc hlt:vcsRevision {revision} {
    if {[string length $revision]>4096 || [regexp {[\x00-\x1f\x7f]} $revision] ||
        [string match -* $revision]} {error "Invalid revision operand."}
    if {$revision ne ""} {hlt:validateArgv [list revision $revision]}
    return $revision
}
proc hlt:vcsOperand {path} {
    if {$path eq "" || [regexp {[\x00-\x1f\x7f]} $path]} {error "Invalid file operand."}
    if {[file pathtype $path] eq "relative"} {return "./$path"}
    if {[file pathtype $path] eq "volumerelative"} {return [file normalize $path]}
    return $path
}
proc hlt:findRepository {dirname} {
    set dirname [file normalize $dirname]
    while {1} {
        foreach {backend marker} {git .git svn .svn hg .hg} {
            set path [file join $dirname $marker]
            if {[file isdirectory $path] || ($backend eq "git" && [file isfile $path])} {
                return [list $backend $dirname]
            }
        }
        set parent [file dirname $dirname]
        if {$parent eq $dirname} {return {}}
        set dirname $parent
    }
}
proc hlt:repoRelativePath {root file} {
    set root [file normalize $root]
    set full [file normalize $file]
    set prefix "[string trimright $root /]/"
    set lead [string range $full 0 [expr {[string length $prefix]-1}]]
    set same [expr {$::tcl_platform(platform) eq "windows" ? [string equal -nocase $prefix $lead] : $prefix eq $lead}]
    if {!$same || [string length $full]<=[string length $prefix]} {
        error "Revision input is not inside its local repository."
    }
    return [string range $full [string length $prefix] end]
}
proc hlt:run-in-directory {argv directory} {
    if {$directory eq ""} {return [hlt:run-command-argv $argv]}
    set original [pwd]
    try {cd $directory;return [hlt:run-command-argv $argv]} finally {cd $original}
}
proc hlt:bkRoot {directory} {
    set cmd [hlt:vcsExecutable bk]
    if {[auto_execok $cmd] eq ""} {return 0}
    if {[catch {lassign [hlt:run-in-directory [list $cmd root] $directory] stdout stderr status}]} {return 0}
    return [expr {$status==0}]
}
proc hlt:revisionSpec {file revision} {
    set r [hlt:vcsRevision $revision]
    set rev [expr {$r eq "" ? "HEAD" : "r$r"}]
    if {[regexp {\A[A-Za-z][A-Za-z0-9+.-]*://} $file]} {
        # URL support is the existing explicit SVN user choice only;
        # local repository detection never probes an unrelated cwd/URL.
        if {![regexp -nocase {\A(?:svn|svn\+ssh|https?|file)://} $file] ||
            [regexp {[\x00-\x1f\x7f]} $file]} {error "Unsupported revision URL."}
        set argv [list [hlt:vcsExecutable svn] cat]
        if {$r ne ""} {lappend argv -r $r}
        lappend argv -- $file
        return [dict create backend svn argv $argv directory "" label $file]
    }
    # Perforce depot paths are VCS objects, not native UNC paths.
    # Do not normalize or probe them as local filesystem names.
    if {[string first "//" $file]==0 && ([info exists ::env(P4CLIENT)] || [info exists ::env(P4CONFIG)])} {
        if {[regexp {[\x00-\x1f\x7f]} $file]} {error "Invalid Perforce depot operand."}
        set p4file $file
        if {$r ne ""} {append p4file "#$r"}
        set argv [list [hlt:vcsExecutable p4] print -q $p4file]
        hlt:validateArgv $argv
        return [dict create backend p4 argv $argv directory "" label "$file (Perforce $rev)"]
    }
    set full [file normalize $file]
    set directory [file dirname $full]
    set tail [file tail $full]
    set operand [hlt:vcsOperand $file]
    set repo [hlt:findRepository $directory]
    set workdir "";set argv {};set backend "";set label ""
    if {[file isdirectory [file join $directory CVS]]} {
        set backend cvs;set workdir $directory
        set argv [list [hlt:vcsExecutable cvs] update -p]
        if {$r ne ""} {lappend argv -r $r}
        lappend argv "./$tail"
        set label "$file (CVS $rev)"
    } elseif {$repo ne ""} {
        lassign $repo backend root
        switch -- $backend {
            git {
                if {[string first ":" $r]>=0} {error "Git revision may not contain a blob path separator."}
                set rel [hlt:repoRelativePath $root $full]
                set object [expr {$r eq "" || $r eq "BASE" ? ":$rel" : "${r}:$rel"}]
                set argv [list [hlt:vcsExecutable git] -C $root --no-pager show --no-ext-diff --no-textconv $object --]
                set label "$file (GIT [expr {$r eq "" || $r eq "BASE" ? "BASE" : $rev}])"
            }
            svn {
                set argv [list [hlt:vcsExecutable svn] cat]
                if {$r ne ""} {lappend argv -r $r}
                # SVN interprets @ as a peg revision delimiter. Empty
                # peg forces the actual local filename to stay literal.
                set svnfile $full
                if {[string first @ $svnfile]>=0} {append svnfile @}
                lappend argv -- $svnfile
                set label "$file (SVN [expr {$r eq "" || $r eq "BASE" ? "BASE" : $rev}])"
            }
            hg {
                set rel [hlt:repoRelativePath $root $full]
                set argv [list [hlt:vcsExecutable hg] --cwd $root cat]
                if {$r ne "" && $r ne "PARENT"} {lappend argv -r $r}
                lappend argv -- $rel
                set label "$file (HG [expr {$r eq "" || $r eq "PARENT" ? "PARENT" : $rev}])"
            }
        }
    } elseif {[hlt:bkRoot $directory]} {
        set backend bk;set workdir $directory
        set argv [list [hlt:vcsExecutable bk] get -p]
        if {$r ne ""} {lappend argv "-r$r"}
        lappend argv "./$tail"
        set label "$file (bitkeeper $rev)"
    } elseif {[file isdirectory [file join $directory SCCS]]} {
        set backend sccs;set workdir $directory
        set argv [list [hlt:vcsExecutable sccs] get -p]
        if {$r ne ""} {lappend argv "-r$r"}
        lappend argv "./$tail"
        set label "$file (SCCS $rev)"
    } elseif {[file isdirectory [file join $directory RCS]] || [file exists [file join $directory "$tail,v"]]} {
        set backend rcs;set workdir $directory
        set argv [list [hlt:vcsExecutable co] "-p$r" "./$tail"]
        set label "$file (RCS $rev)"
    } elseif {[file exists [file join $directory vcs.cfg]] || [info exists ::env(VCSCFG)]} {
        set backend pvcs
        set argv [list [hlt:vcsExecutable get] -p]
        if {$r ne ""} {lappend argv "-r$r"}
        lappend argv $operand
        set label "$file (PVCS $rev)"
    } elseif {[info exists ::env(P4CLIENT)] || [info exists ::env(P4CONFIG)]} {
        set backend p4;set p4file $operand
        if {$r ne ""} {append p4file "#$r"}
        set argv [list [hlt:vcsExecutable p4] print -q $p4file]
        set label "$file (Perforce $rev)"
    } elseif {[info exists ::env(ACCUREV_BIN)]} {
        set backend accurev
        set argv [list [hlt:vcsExecutable accurev] cat]
        if {$r ne ""} {lappend argv -v $r}
        lappend argv $operand
        set label "$file ([expr {$r eq "" ? "HEAD" : $r}])"
    } elseif {[info exists ::env(CLEARCASE_ROOT)]} {
        if {$r ne ""} {error "ClearCase explicit revision retrieval is not supported; predecessor comparison only."}
        set backend clearcase
        set argv [list [hlt:vcsExecutable cleartool] ls -s $operand]
        set label "$file (ClearCase predecessor)"
    } else {error "File is not part of a supported revision control system."}
    hlt:validateArgv $argv
    return [dict create backend $backend argv $argv directory $workdir label $label]
}
proc hlt:normalizePvcsBytes {bytes} {
    # PVCS historically emits CR-CR-LF. Do not drop blank lines or
    # synthesize final newline as the old line-loop filter did.
    return [string map [list "\r\r\n" "\r\n"] $bytes]
}
proc hlt:writeRevisionCapture {spec expected} {
    global g
    set path [dict get $expected path]
    set owned 0
    foreach allocated $g(tempfiles) {
        if {[file normalize $allocated] eq $path} {set owned 1;break}
    }
    if {!$owned || ![dict get $expected exists] || [dict get $expected bytes] ne ""} {
        error "Revision output must be an empty owned comparison temp file."
    }
    if {![::spectral_tk_source_guard::same $expected [::spectral_tk_source_guard::rawSnapshot $path 0 134217728]]} {
        error "Revision output changed before retrieval."
    }
    lassign [hlt:run-in-directory [dict get $spec argv] [dict get $spec directory]] stdout stderr status
    if {$status!=0} {
        error "Revision retrieval failed (status $status): [encoding convertfrom [encoding system] $stderr]"
    }
    if {$stderr ne ""} {
        # Legacy VCS tools can report progress on stderr with success.
        # Preserve exact stdout, not stderr/progress mixed into a file.
        debug-info "Revision retrieval diagnostic: [encoding convertfrom [encoding system] $stderr]"
    }
    if {[dict get $spec backend] eq "pvcs"} {set stdout [hlt:normalizePvcsBytes $stdout]}
    ::spectral_tk_source_guard::replaceRaw $expected $stdout 134217728
    return $path
}
proc hlt:clearcasePredecessor {spec file} {
    set argv [dict get $spec argv]
    lassign [hlt:run-command-argv $argv] stdout stderr status
    if {$status!=0} {error "ClearCase ls failed."}
    set listing [string trim [encoding convertfrom [encoding system] $stdout]]
    if {![regexp {\A(.+)/([^/]+)\Z} $listing -> path checkedout]} {error "Cannot parse ClearCase path and revision."}
    lassign [hlt:run-command-argv [list [lindex $argv 0] lshistory -last 50 [hlt:vcsOperand $file]]] stdout stderr status
    if {$status!=0} {error "ClearCase history failed."}
    set exact ""
    if {$checkedout eq "CHECKEDOUT" || $checkedout eq "0"} {
        if {$checkedout eq "0"} {set path [file dirname $path]}
    } elseif {[regexp {\A[1-9][0-9]{0,8}\Z} $checkedout]} {
        set exact "$path/[expr {$checkedout-1}]"
    } else {error "Invalid ClearCase predecessor revision."}
    set prefix "$path/"
    foreach line [split [encoding convertfrom [encoding system] $stdout] "\n"] {
        if {![regexp {create version "([^"]+)"} $line -> version]} continue
        if {$exact ne ""} {
            if {$version eq $exact} {return $version}
        } elseif {[string first $prefix $version]==0 &&
            [string first "/" [string range $version [string length $prefix] end]]<0} {
            return $version
        }
    }
    error "Cannot find a literal ClearCase predecessor path."
}
proc get-file-rev {f index {r ""}} {
    global finfo
    if {[catch {
        set spec [hlt:revisionSpec $f $r]
        if {[dict get $spec backend] eq "clearcase"} {
            set path [hlt:clearcasePredecessor $spec $f]
        } else {
            # Historical HLT captures retain known document type.
            set suffix [expr {[regexp -nocase {\.hlt$} $f] ? ".hlt" : ""}]
            set temp [tmpfile $index $suffix]
            set expected [::spectral_tk_source_guard::rawSnapshot $temp 0 134217728]
            set path [hlt:writeRevisionCapture $spec $expected]
        }
        set provenance [dict create physical [file normalize $path] locator $f revision $r backend [dict get $spec backend]]
        set label [dict get $spec label]
        if {[info exists finfo(userlbl,$index)] && $finfo(userlbl,$index) ne ""} {
            set label $finfo(userlbl,$index)
        }
    } msg]} {
        do-error "Cannot retrieve revision of '$f': $msg"
        return 1
    }
    # Bind only after exact successful retrieval. Existing comparison
    # identity stays unchanged if the child or verified output failed.
    set finfo(pth,$index) $path
    set finfo(tmp,$index) 1
    set finfo(revision,$index) $provenance
    set finfo(lbl,$index) $label
    return 0
}

###############################################################################
# Setup ordinary file
#   f            file name
#   index   index in finfo array
###############################################################################
proc get-file {f index} {
    debug-info "get-file ($f $index)"
    global finfo

    #set finfo(f,$index) $f
    if {[file exists $f] != 1} {
        fatal-error "File '$f' does not exist"
        return 1
    }
    if {[file isdirectory $f]} {
        fatal-error "'$f' is a directory"
        return 1
    }

    # Header above each file - use filename unless
    # user has specified one with -L
    set finfo(lbl,$index) "$f"
    if {$finfo(userlbl,$index) != {}} {
        set finfo(lbl,$index) $finfo(userlbl,$index)
        debug-info "  User label: $finfo(lbl,$index)"
    }
    set finfo(pth,$index) "$f"
    set finfo(tmp,$index) 0
    unset -nocomplain finfo(revision,$index)
    return 0
}

###############################################################################
# Read the commandline
###############################################################################
proc commandline {} {
    debug-info "commandline"
    global argv
    global argc
    debug-info "  argv: $argv"
    global finfo
    global opts
    global g

    set g(initOK) 0
    set argindex 0
    set revs 0
    set pths 0
    set lbls 0

    # Loop through argv, storing revision args in rev and file args in
    # finfo. revs and pths are counters.
    while {$argindex < $argc} {
        set arg [lindex $argv $argindex]
        switch -regexp -- $arg {
        "^-h" -
        "^--help" {
                do-usage cline
                exit 0
            }
        "^-a$" {
                incr argindex
                set g(ancfile) [lindex $argv $argindex]
            }
        "^-a.*" {
                set g(ancfile) [string range $arg 2 end]
            }
        "^-v$" -
        "^-r$" {
                incr argindex
                incr revs
                set finfo(revs,$revs) [lindex $argv $argindex]
            }
        "^-v.*" -
        "^-r.*" {
                incr revs
                set finfo(revs,$revs) [string range $arg 2 end]
            }
        "^-L$" {
                incr argindex
                incr lbls
                set finfo(userlbl,$lbls) [lindex $argv $argindex]
            }
        "^-L.*" {
                incr lbls
                set finfo(userlbl,$lbls) [string range $arg 2 end]
            }
        "^-conflict$" {
                set g(conflictset) 1
            }
        "^-o$" {
                incr argindex
                set g(mergefile) [lindex $argv $argindex]
            }
        "^-o.*" {
                set g(mergefile) [string range $arg 2 end]
            }
        "^-u$"  {
                # Ignore flag from "svn diff --diff-cmd=tkdiff"
            }
        "^-d$"  {
                set g(debug) t
            }
        "^-psn" {
                # Ignore the Carbon Process Serial Number
                set argv [lreplace $argv $argindex $argindex]
                incr argc -1
                incr argindex
            }
        "^-" {
                lappend opts(diffcmd) $arg
            }
        default {
                incr pths
                set finfo(pth,$pths) $arg
                set finfo(f,$pths) $arg
            }
        }
        incr argindex
    }

    # Add our counters to the global array
    # Now check how many revision and file args we have.
    #debug-info " $pths files, $revs revisions"
    # Maybe adjustment is needed
    if {$revs == 1 && $pths == 0} {
       # tkdiff -r FILE; same as tkdiff FILE
       set finfo(pths,1) $finfo(revs,1)
       set finfo(f,1) $finfo(revs,1)
       incr pths 1
       incr revs -1
       unset finfo(revs,1)
    } elseif {$revs == 2 && $pths == 0} {
       # tkdiff -rREV -r FILE; same as tkdiff -rREV FILE
       set finfo(pths,1) $finfo(revs,2)
       set finfo(f,1) $finfo(revs,2)
       incr pths 1
       incr revs -1
       unset finfo(revs,2)
    }
    # What have we got now?
    debug-info " $pths files, $revs revisions"
    if {$revs == 0 && $pths == 0} {
        # Return "empty" flag, and we'll do a pop-up
        return 1
    } elseif {$revs > 1 && $pths != 1} {
        puts stderr "Error: you specified $pths file(s) and $revs revision(s)"
        do-usage cline
        exit 1
    }

    if {$g(mergefile) != ""} {
      set g(mergefileset) 1
    }
    return 0
}

###############################################################################
# Process the arguments, whether from the command line or from the dialog
###############################################################################
proc assemble-args {} {
    debug-info "assemble-args ()"
    global finfo
    global opts
    global g

    if {$g(ancfile) != ""} {
        set g(ancfileset) 1
    }
    #debug-info " conflict: $g(conflictset)"
    #debug-info " ancestor: $g(ancfileset) $g(ancfile)"
    #debug-info " mergefile set: $g(mergefileset) $g(mergefile)"
    #debug-info " diff command: $opts(diffcmd) "

    # Count up how many files and revs we got from the GUI or commandline
    set pths 0
    foreach p [array names finfo f,*] {
        if {$finfo($p) != ""} {
            incr pths
        }
    }
    set revs 0
    foreach r [array names finfo revs,*] {
        if {$finfo($r) != ""} {
            incr revs
        }
    }

    debug-info " $pths files, $revs revisions"
    if {$revs == 0 && $pths == 0} {
        return
    }
    if {$g(conflictset)} {
        if {$revs == 0 && $pths == 1} {
            ############################################################
            # tkdiff -conflict FILE
            ############################################################
            set files [split-conflictfile "$finfo(f,1)"]
            if {[get-file [lindex "$files" 0] 1]} {return}
            if {[get-file [lindex "$files" 1] 2]} {return}
            # A conflict file may come from merge, cvs, or vmrg.  The
            # names of the files/revisions depend on how it was made and
            # are taken from the <<<<<<< and >>>>>>> lines inside it.
            set finfo(lbl,1) [lindex "$files" 2]
            set finfo(lbl,2) [lindex "$files" 3]
        } else {
            fatal-error "Usage: tkdiff -conflict FILE"
        }
    } else {
        if {$revs == 2 && $pths == 1} {
            ############################################################
            #  tkdiff -rREV1 -rREV2 FILE
            ############################################################
            set f $finfo(f,1)
            if {[get-file-rev "$f" 1 "$finfo(revs,1)"]} {return 1}
            if {[get-file-rev "$f" 2 "$finfo(revs,2)"]} {return 1}

        } elseif {$revs == 1 && $pths == 1} {
            ############################################################
            #  tkdiff -rREV FILE
            ############################################################
            set f $finfo(f,1)
            if {[get-file-rev "$f" 1 "$finfo(revs,1)"]} {return 1}
            if {[get-file "$f" 2]} {return}

        } elseif {$revs == 0 && $pths == 2} {
            ############################################################
            #  tkdiff FILE1 FILE2
            ############################################################
            set f1 $finfo(f,1)
            set f2 $finfo(f,2)
            if {[file isdirectory $f1] && [file isdirectory $f2]} {
                fatal-error "Cannot diff two directories"
            }

            if {[file isdirectory $f1]} {
                set f1 [file join $f1 [file tail $f2]]
            } elseif {[file isdirectory $f2]} {
                set f2 [file join $f2 [file tail $f1]]
            }

            # Maybe they're Subversion URL paths, not local files
            if {[regexp {://} $f1]} {
                if {[get-file-rev "$f1" 1]} {return 1}
            } else {
                if {[get-file "$f1" 1]} {return}
            }
            if {[regexp {://} $f2]} {
                if {[get-file-rev "$f2" 2]} {return 1}
            } else {
                if {[get-file "$f2" 2]} {return}
            }


        } elseif {$revs == 0 && $pths == 1} {
            ############################################################
            #  tkdiff FILE
            ############################################################
            set f $finfo(f,1)
            if {[get-file-rev "$f" 1]} {return 1}
            if {[get-file "$f" 2]} {return}

        } else {
            if {[winfo exists .toolbar]} {
                do-error "Error: you specified $pths file(s) and $revs revision(s)"
                do-usage gui
                tkwait window .usage

                return 1
            } else {
                puts stderr "Error: you specified $pths file(s) and $revs revision(s)"
                do-usage cline
                exit 1
            }
        }
    }

    set finfo(title) "[file tail $finfo(lbl,1)] vs. [file tail $finfo(lbl,2)]"
    #debug-info " Setting title $finfo(title)"
    set rootname [file rootname $finfo(pth,1)]
    #    set path          [file dirname          $finfo(pth,1)]
    set path [pwd]
    set suffix [file extension $finfo(pth,1)]
    if {[info exists finfo(revision,1)]} {
        # Original locator is display/name provenance, not a local
        # reference resolution path. Use basename for default output.
        set original [file tail [dict get $finfo(revision,1) locator]]
        set rootname [file rootname $original]
        set suffix [file extension $original]
    }
    if {[merge-is-hlt-mode]} {set suffix .hlt}
    if {! $g(mergefileset)} {
        set g(mergefile) [file join $path "${rootname}-merge$suffix"]
    }
    set g(initOK) 1
    #debug-info " $revs revs  $pths files"

    wm title . "$finfo(title) - $g(name) $g(version)"
    return 0
}

###############################################################################
# Set up the display
###############################################################################
proc create-display {} {
    debug-info "create-display ()"

    global g opts bg tk_version
    global w
    global tmpopts

    # these are the four major areas of the GUI:
    # menubar - the menubar (duh)
    # toolbar - the toolbar (duh, again)
    # client  - the area with the text widgets and the graphical map
    # status us         - a bottom status line

    # this block of destroys is only for stand-alone testing of
    # the GUI code, and can be blown away (or not, if we want to
    # be able to call this routine to recreate the display...)
    catch {
        destroy .menubar
        destroy .toolbar
        destroy .client
        destroy .map
        destroy .status
    }

    # create the top level frames and store them in a global
    # array..
    set w(client) .client
    set w(menubar) .menubar
    set w(toolbar) .toolbar
    set w(status) .status

    # other random windows...
    set w(preferences) .pref
    set w(findDialog) .findDialog
    set w(popupMenu) .popupMenu

    # now, simply build all the pieces
    build-menubar
    build-toolbar
    build-client
    build-status
    build-popupMenu

    frame .separator1 -height 2 -borderwidth 2 -relief groove
    frame .separator2 -height 2 -borderwidth 2 -relief groove

    # ... and fit it all together...
    . configure -menu $w(menubar)
    pack $w(toolbar) -side top -fill x -expand n
    pack .separator1 -side top -fill x -expand n

    pack $w(client) -side top -fill both -expand y
    pack .separator2 -side top -fill x -expand n

    pack $w(status) -side bottom -fill x -expand n

    # apply user preferences by calling the proc that gets
    # called when the user presses "Apply" from the preferences
    # window. That proc uses a global variable named "tmpopts"
    # which should have the values from the dialog. Since we
    # aren't using the dialog, we need to populate this array
    # manually
    foreach key [array names opts] {
        set ::tmpopts($key) $opts($key)
    }
    apply 0

    # Make sure temporary files get deleted
    #bind . <Destroy> {del-tmp}

    # other misc. bindings
    common-navigation $w(LeftText) $w(LeftInfo) $w(LeftCB) $w(RightText) \
      $w(RightInfo) $w(RightCB)
    enable-panel-editing

    # normally, keyboard traversal using tab and shift-tab isn't
    # enabled for text widgets, since the default binding for these
    # keys is to actually insert the tab character. Because all of
    # our text widgets are for display only, let's redefine the
    # default binding so the global <Tab> and <Shift-Tab> bindings
    # are used.
    bind Text <Tab> {continue}
    bind Text <Shift-Tab> {continue}

    # if the user toggles scrollbar syncing, we want to make sure
    # they sync up immediately
    trace variable opts(syncscroll) w toggleSyncScroll
    wm deiconify .
    focus -force $w(RightText)
    update idletasks
    # Need this to make the pane-resizing behave
    grid propagate $w(client) f
}

###############################################################################
# Re-enable direct editing for the two main diff panels.
###############################################################################
proc enable-panel-editing {} {
    global w

    foreach widget [list $w(LeftText) $w(RightText)] {
        bind $widget <KeyPress> {continue}
        bind $widget <Alt-KeyPress> {continue}
        bind $widget <<Paste>> {continue}

        foreach event {<c> <n> <p> <f> <l> <q> <r> <Return> <Double-1> <Key-1> \
          <Key-2> <Key-3> <Key-4>} {
            bind $widget $event {continue}
        }
        foreach key {c n p f l} {
            bind $widget <Alt-$key> {continue}
        }
    }
}

###############################################################################
# when the user changes the "sync scrollbars" option, we want to
# sync up the left scrollbar with the right if they turn the option on
###############################################################################
proc toggleSyncScroll {args} {
    global opts
    global w

    if {$opts(syncscroll) == 1} {
        eval vscroll-sync {{}} 2 [$w(RightText) yview]
    }
}

###############################################################################
# show the popup menu, optionally changing some of the entries based on
# where the user clicked
###############################################################################
proc show-popupMenu {x y} {
    global w
    global g

    set window [winfo containing $x $y]
    if {[winfo class $window] == "Text"} {
        $w(popupMenu) entryconfigure "Find..." -state normal
        $w(popupMenu) entryconfigure "Find Nearest*" -state normal
        $w(popupMenu) entryconfigure "Edit*" -state normal

        if {$window == $w(LeftText) || $window == $w(LeftInfo) || $window == \
          $w(LeftCB)} {
            $w(popupMenu) configure -title "File 1"
            set g(activeWindow) $w(LeftText)
        } else {
            $w(popupMenu) configure -title "File 2"
            set g(activeWindow) $w(RightText)
        }

    } else {
        $w(popupMenu) entryconfigure "Find..." -state disabled
        $w(popupMenu) entryconfigure "Find Nearest*" -state disabled
        $w(popupMenu) entryconfigure "Edit*" -state disabled
    }
    tk_popup $w(popupMenu) $x $y
}

###############################################################################
# build the right-click popup menu
###############################################################################
proc build-popupMenu {} {
    debug-info "build-popupMenu ()"
    global w g

    # this routine assumes the other windows already exist...
    menu $w(popupMenu)
    foreach win [list LeftText RightText LeftInfo RightInfo LeftCB RightCB \
      mapCanvas] {
        bind $w($win) <3> {show-popupMenu %X %Y}
    }

    set m $w(popupMenu)
    $m add command -label "First Diff" -underline 0 -command [list popupMenu \
      first] -accelerator "f"
    $m add command -label "Previous Diff" -underline 0 -command \
      [list popupMenu previous] -accelerator "p"
    $m add command -label "Center Current Diff" -underline 0 -command \
      [list popupMenu center] -accelerator "c"
    $m add command -label "Next Diff" -underline 0 -command [list popupMenu \
      next] -accelerator "n"
    $m add command -label "Last Diff" -underline 0 -command [list popupMenu \
      last] -accelerator "l"
    $m add separator
    $m add command -label "Find Nearest Diff" -underline 0 -command \
      [list popupMenu nearest] -accelerator "Double-Click"
    $m add separator
    $m add command -label "Find..." -underline 0 -command [list popupMenu find]
    $m add command -label "Edit" -underline 0 -command [list popupMenu edit]
}

###############################################################################
# handle popup menu commands
###############################################################################
proc popupMenu {command args} {
    debug-info "popupMenu ($command $args)"
    global g
    global w

    switch -- $command {
    center {
            center
        }
    edit {
            do-edit
        }
    find {
            do-find
        }
    first {
            move first
        }
    last {
            move last
        }
    next {
            move 1
        }
    previous {
            move -1
        }
    nearest {
            moveNearest $g(activeWindow) xy [winfo pointerx $g(activeWindow)] \
              [winfo pointery $g(activeWindow)]
        }
    }
}

# Resize the text windows relative to each other.  The 8.4 method works
# much better.
proc pane_drag {win x} {
    global w
    global finfo
    global tk_version

    set relX [expr $x - [winfo rootx $win]]
    set maxX [winfo width $win]
    set frac [expr int((double($relX) / $maxX) * 100)]
    if {$tk_version < 8.4} {
      if {$frac < 15} { set frac 15 }
      if {$frac > 85} { set frac 85 }
      #debug-info "frac $frac"
      set L $frac
      set R [expr 100 - $frac]
      .client.leftlabel configure -width [expr $L * 2]
      .client.rightlabel configure -width [expr $R * 2]
    } else {
      if {$frac < 5} { set frac 5 }
      if {$frac > 95} { set frac 95 }
      #debug-info "frac $frac"
      set L $frac
      set R [expr 100 - $frac]
      grid columnconfigure $win 0 -weight $L
      grid columnconfigure $win 2 -weight $R
    }
    #debug-info " new: $L $R"
}

###############################################################################
# build the main client display (the text widgets, scrollbars, that
# sort of fluff)
###############################################################################
proc build-client {} {
    debug-info "build-client ()"
    global g
    global w
    global opts
    global map
    global tk_version

    frame $w(client) -bd 2 -relief flat

    # set up global variables to reference the widgets, so
    # we don't have to use hardcoded widget paths elsewhere
    # in the code
    #
    # Text  - holds the text of the file
    # Info  - sort-of "invisible" text widget which is kept in sync
    #              with the text widget and holds line numbers
    # CB    - contains changebars or status or something like that...
    # VSB   - vertical scrollbar
    # HSB   - horizontal scrollbar
    # Label - label to hold the name of the file
    set w(LeftText) $w(client).left.text
    set w(LeftInfo) $w(client).left.info
    set w(LeftCB) $w(client).left.changeBars
    set w(LeftVSB) $w(client).left.vsb
    set w(LeftHSB) $w(client).left.hsb
    set w(LeftLabel) $w(client).leftlabel

    set w(RightText) $w(client).right.text
    set w(RightInfo) $w(client).right.info
    set w(RightCB) $w(client).right.changeBars
    set w(RightVSB) $w(client).right.vsb
    set w(RightHSB) $w(client).right.hsb
    set w(RightLabel) $w(client).rightlabel

    set w(BottomText) $w(client).bottomtext

    set w(map) $w(client).map
    set w(mapCanvas) $w(map).canvas

    # these don't need to be global...
    set leftFrame $w(client).left
    set rightFrame $w(client).right

    # we'll create each widget twice; once for the left side
    # and once for the right.
    debug-info " Assigning labels to headers"
    scan $opts(geometry) "%dx%d" width height
    label $w(LeftLabel) -bd 1 -relief flat -textvariable finfo(lbl,1) -width $width
    label $w(RightLabel) -bd 1 -relief flat -textvariable finfo(lbl,2) -width $width

    # this holds the text widgets and the scrollbars. The reason
    # for the frame is purely for aesthetics. It just looks
    # nicer, IMHO, to "embed" the scrollbars within the text
    # widget
    frame $leftFrame -bd 1 -relief sunken

    frame $rightFrame -bd 1 -relief sunken

    scrollbar $w(LeftHSB) -borderwidth 1 -orient horizontal -command \
      [list $w(LeftText) xview]

    scrollbar $w(RightHSB) -borderwidth 1 -orient horizontal -command \
      [list $w(RightText) xview]

    scrollbar $w(LeftVSB) -borderwidth 1 -orient vertical -command \
      [list $w(LeftText) yview]

    scrollbar $w(RightVSB) -borderwidth 1 -orient vertical -command \
      [list $w(RightText) yview]


    text $w(LeftText) -padx 0 -wrap none -width $width -height $height \
      -borderwidth 0 -setgrid 1 -yscrollcommand [list vscroll-sync \
      "$w(LeftInfo) $w(LeftCB)" 1] -xscrollcommand [list hscroll-sync 1]

    text $w(RightText) -padx 0 -wrap none -width $width -height $height \
      -borderwidth 0 -setgrid 1 -yscrollcommand [list vscroll-sync \
      "$w(RightInfo) $w(RightCB)" 2] -xscrollcommand [list hscroll-sync 2]

    text $w(LeftInfo) -height 0 -padx 0 -width 6 -borderwidth 0 -setgrid 1 \
      -yscrollcommand [list vscroll-sync "$w(LeftCB) $w(LeftText)" 1]

    text $w(RightInfo) -height 0 -padx 0 -width 6 -borderwidth 0 -setgrid 1 \
      -yscrollcommand [list vscroll-sync "$w(RightCB) $w(RightText)" 2]

    # each and every line in a text window will have a corresponding line
    # in this widget. And each line in this widget will be composed of
    # a single character (either "+", "-" or "!" for insertion, deletion
    # or change, respectively
    text $w(LeftCB) -height 0 -padx 0 -highlightthickness 0 -wrap none \
      -foreground white -width 1 -borderwidth 0 -yscrollcommand \
      [list vscroll-sync "$w(LeftInfo) $w(LeftText)" 1]

    text $w(RightCB) -height 0 -padx 0 -highlightthickness 0 -wrap none \
      -background white -foreground white -width 1 -borderwidth 0 \
      -yscrollcommand [list vscroll-sync "$w(RightInfo) $w(RightText)" 2]

    # this widget is the two line display showing the current line, so
    # one can compare character by character if necessary.
    text $w(BottomText) -wrap none -borderwidth 1 -height 2 -width 0

    # this is how we highlight bytes that are different...
    # the bottom window (lineview) uses reverse video to highlight
    # diffs, so we need to figure out what reverse video is, and
    # define the tag appropriately
    eval $w(BottomText) tag configure diff $opts(bytetag)

    # Set up text tags for the 'current diff' (the one chosen by the 'next'
    # and 'prev' buttons) and any ol' diff region.  All diff regions are
    # given the 'diff' tag initially...         As 'next' and 'prev' are \
        pressed,
    # to scroll through the differences, one particular diff region is
    # always chosen as the 'current diff', and is set off from the others
    # via the 'diff' tag -- in particular, so that it's obvious which diffs
    # in the left and right-hand text widgets match.

    foreach widget [list $w(LeftText) $w(LeftInfo) $w(LeftCB) $w(RightText) \
      $w(RightInfo) $w(RightCB)] {
        eval "$widget configure $opts(textopt)"
        foreach tag {difftag currtag inlinetag deltag instag chgtag \
          overlaptag + - ! ?} {
            set tname [hltdiff_tag $tag]
            eval "$widget tag configure $tname $opts($tag)"
        }
    }

    # adjust the tag priorities a bit...
    foreach window [list LeftText RightText LeftCB RightCB LeftInfo RightInfo] {
        $w($window) tag raise [hltdiff_tag deltag] [hltdiff_tag currtag]
        $w($window) tag raise [hltdiff_tag chgtag] [hltdiff_tag currtag]
        $w($window) tag raise [hltdiff_tag instag] [hltdiff_tag currtag]
        $w($window) tag raise [hltdiff_tag currtag] [hltdiff_tag difftag]
        $w($window) tag raise [hltdiff_tag inlinetag]
        if {[string match "*Info" $window] || [string match "*CB" $window]} {
            # Keep the navigation cue prominent in gutters.
            $w($window) tag raise [hltdiff_tag currtag]
        }
    }

    # these tags are specific to change bars
    foreach widget [list $w(LeftCB) $w(RightCB)] {
        eval "$widget tag configure [hltdiff_tag +] $opts(+)"
        eval "$widget tag configure [hltdiff_tag -] $opts(-)"
        eval "$widget tag configure [hltdiff_tag !] $opts(!)"
        eval "$widget tag configure [hltdiff_tag ?] $opts(?)"
    }

    # build the map...
    # we want the map to be the same width as a scrollbar, so we'll
    # steal some information from one of the scrollbars we just
    # created...
    set cwidth [winfo reqwidth $w(LeftVSB)]
    set ht [$w(LeftVSB) cget -highlightthickness]
    set cwidth [expr {$cwidth -($ht*2)}]
    set color [$w(LeftVSB) cget -troughcolor]

    set map [frame $w(client).map -bd 1 -relief sunken -takefocus 0 \
      -highlightthickness 0]

    # now for the real map...
    image create photo map

    canvas $w(mapCanvas) -width [expr {$cwidth + 1}] \
      -yscrollcommand map-resize -background $color -borderwidth 0 \
      -relief sunken -highlightthickness 0
    $w(mapCanvas) create image 1 1 -image map -anchor nw
    pack $w(mapCanvas) -side top -fill both -expand y

    # I'm not too pleased with these bindings -- it results in a rather
    # jerky, cpu-intensive maneuver since with each move of the mouse
    # we are finding and tagging the nearest diff. But, what *should*
    # it do?
    #
    # I think what I *want* it to do is update the combobox and status
    # bar so the user can see where in the scheme of things they are,
    # but not actually select anything until they release the mouse.
    bind $w(mapCanvas) <ButtonPress-1> [list handleMapEvent B1-Press %y]
    bind $w(mapCanvas) <Button1-Motion> [list handleMapEvent B1-Motion %y]
    bind $w(mapCanvas) <ButtonRelease-1> [list handleMapEvent B1-Release %y]

    # this is a grip for resizing the sides relative to each other.
    button $w(client).grip -borderwidth 3 -relief raised \
      -cursor sb_h_double_arrow -image resize
    bind $w(client).grip <B1-Motion> {pane_drag $w(client) %X}

    # use grid to manage the widgets in the left side frame
    grid $w(LeftVSB) -row 0 -column 0 -sticky ns
    grid $w(LeftInfo) -row 0 -column 1 -sticky nsew
    grid $w(LeftCB) -row 0 -column 2 -sticky ns
    grid $w(LeftText) -row 0 -column 3 -sticky nsew
    grid $w(LeftHSB) -row 1 -column 1 -sticky ew -columnspan 3

    grid rowconfigure $leftFrame 0 -weight 1
    grid rowconfigure $leftFrame 1 -weight 0

    grid columnconfigure $leftFrame 0 -weight 0
    grid columnconfigure $leftFrame 1 -weight 0
    grid columnconfigure $leftFrame 2 -weight 0
    grid columnconfigure $leftFrame 3 -weight 1

    # likewise for the right...
    grid $w(RightVSB) -row 0 -column 3 -sticky ns
    grid $w(RightInfo) -row 0 -column 0 -sticky nsew
    grid $w(RightCB) -row 0 -column 1 -sticky ns
    grid $w(RightText) -row 0 -column 2 -sticky nsew
    grid $w(RightHSB) -row 1 -column 0 -sticky ew -columnspan 3

    grid rowconfigure $rightFrame 0 -weight 1
    grid rowconfigure $rightFrame 1 -weight 0

    grid columnconfigure $rightFrame 0 -weight 0
    grid columnconfigure $rightFrame 1 -weight 0
    grid columnconfigure $rightFrame 2 -weight 1
    grid columnconfigure $rightFrame 3 -weight 0

    # use grid to manage the labels, frames and map. We're going to
    # toss in an extra row just for the benefit of our dummy frame.
    # the intent is that the dummy frame will match the height of
    # the horizontal scrollbars so the map stops at the right place...
    grid $w(LeftLabel) -row 0 -column 0 -sticky ew
    grid $w(RightLabel) -row 0 -column 2 -sticky ew
    grid $leftFrame -row 1 -column 0 -sticky nsew -rowspan 2
    grid $map -row 1 -column 1 -stick ns
    grid $w(client).grip -row 2 -column 1
    grid $rightFrame -row 1 -column 2 -sticky nsew -rowspan 2

    grid rowconfigure $w(client) 0 -weight 0
    grid rowconfigure $w(client) 1 -weight 1
    grid rowconfigure $w(client) 2 -weight 0
    grid rowconfigure $w(client) 3 -weight 0

    if {$tk_version < 8.4} {
      grid columnconfigure $w(client) 0 -weight 1
      grid columnconfigure $w(client) 2 -weight 1
    } else {
      grid columnconfigure $w(client) 0 -weight 100 -uniform a
      grid columnconfigure $w(client) 2 -weight 100 -uniform a
    }
    grid columnconfigure $w(client) 1 -weight 0

    # this adjusts the variable g(activeWindow) to be whatever text
    # widget has the focus...
    bind $w(LeftText) <1> {set g(activeWindow) $w(LeftText)}
    bind $w(RightText) <1> {set g(activeWindow) $w(RightText)}

    set g(activeWindow) $w(LeftText) ;# establish a default

    rename $w(RightText) $w(RightText)_
    rename $w(LeftText) $w(LeftText)_

    proc $w(RightText) {command args} $::text_widget_proc
    proc $w(LeftText) {command args} $::text_widget_proc
}

###############################################################################
# Functionality: Inline diffs
# Athr: Michael D. Beynon : mdb - beynon@yahoo.com
# Date: 04/08/2003 : mdb - Added inline character diffs.
#       04/16/2003 : mdb - Rewrote longest-common-substring to be faster.
#                        - Added byte-by-byte algorithm.
#
# the recursive version is derived from the Ratcliff/Obershelp pattern
# recognition algorithm (Dr Dobbs July 1988), where we search for a
# longest common substring between two strings.  This match is used as
# an archor, around which we recursively do the same for the two left
# and two right remaining pieces (omitting the anchor).  This
# precisely determines the location of the intraline tags.
#################################################################################
proc longest-common-substring {s1 off1 len1 s2 off2 len2 lcsoff1_ref \
  lcsoff2_ref} {
    upvar $lcsoff1_ref lcsoff1
    upvar $lcsoff2_ref lcsoff2
    set snippet ""

    set snippetlen 0
    set longestlen 0

    # extract just the search regions for efficiency in string searching
    set s1 [string range $s1 $off1 [expr $off1+$len1-1]]
    set s2 [string range $s2 $off2 [expr $off2+$len2-1]]

    set j 0

    while {1} {
        # increase size of matching snippet
        while {$snippetlen < $len2-$j} {
            set tmp "$snippet[string index $s2 [expr $j+$snippetlen]]"
            if {[string first $tmp $s1] == -1} {
                break
            }
            set snippet $tmp
            incr snippetlen
        }
        if {$snippetlen == 0} {
            # nothing starting at this position
            incr j
            if {$snippetlen >= $len2-$j} {
                break
            }
        } else {
            set tmpoff [string first $snippet $s1]
            if {$tmpoff != -1 && $snippetlen > $longestlen} {
                # new longest?
                set longest $snippet
                set longestlen $snippetlen
                set lcsoff1 [expr $off1+$tmpoff]
                set lcsoff2 [expr $off2+$j]
            }
            # drop 1st char of prefix, but keep size the same as longest
            if {$snippetlen >= $len2-$j} {
                break
            }
            set snippet "[string range $snippet 1 end][string index $s2 \
              [expr $j+$snippetlen]]"
            incr j
        }
    }
    return $longestlen
}

proc fid-ratcliff-aux {pos l1 l2 s1 off1 len1 s2 off2 len2} {
    global g

    if {$len1 <= 0 || $len2 <= 0} {
        if {$len1 == 0} {
            set g(scrinline,$pos,$g(scrinline,$pos)) [list r $l2 $off2 \
              [expr $off2+$len2]]
            incr g(scrinline,$pos)
        } elseif {$len2 == 0} {
            set g(scrinline,$pos,$g(scrinline,$pos)) [list l $l1 $off1 \
              [expr $off1+$len1]]
            incr g(scrinline,$pos)
        }
        return 0
    }
    set cnt 0
    set lcsoff1 -1
    set lcsoff2 -1

    set ret [longest-common-substring $s1 $off1 $len1 $s2 $off2 $len2 lcsoff1 \
      lcsoff2]


    if {$ret > 0} {
        set rightoff1 [expr $lcsoff1+$ret]
        set rightoff2 [expr $lcsoff2+$ret]

        incr cnt [expr 2*$ret]
        if {$lcsoff1 > $off1 || $lcsoff2 > $off2} {
            # left
            incr cnt [fid-ratcliff-aux $pos $l1 $l2 $s1 $off1 \
              [expr $lcsoff1-$off1] $s2 $off2 [expr $lcsoff2-$off2]]

        }
        if {$rightoff1<$off1+$len1 || $rightoff2<$off2+$len2} {
            # right
            incr cnt [fid-ratcliff-aux $pos $l1 $l2 $s1 $rightoff1 \
              [expr $off1+$len1-$rightoff1] $s2 $rightoff2 \
              [expr $off2+$len2-$rightoff2]]
        }
    } else {
        set g(scrinline,$pos,$g(scrinline,$pos)) [list r $l2 $off2 \
          [expr $off2+$len2]]
        incr g(scrinline,$pos)
        set g(scrinline,$pos,$g(scrinline,$pos)) [list l $l1 $off1 \
          [expr $off1+$len1]]
        incr g(scrinline,$pos)
    }
    return $cnt
}

proc find-inline-diff-ratcliff {pos l1 l2 s1 s2} {
    global g

    set len1 [string length $s1]
    set len2 [string length $s2]
    if {$len1 == 0 || $len2 == 0} {
        return 0
    }
    return [fid-ratcliff-aux $pos $l1 $l2 $s1 0 $len1 $s2 0 $len2]
}

proc find-inline-diff-byte {pos l1 l2 s1 s2} {
    global g

    set len1 [string length $s1]
    set len2 [string length $s2]
    if {$len1 == 0 || $len2 == 0} {
        return 0
    }

    set cnt 0

    set lenmin [min $len1 $len2]
    set size 0
    for {set i 0} {$i < $lenmin} {incr i} {
        if {$size > 0} {
            # in a diff section
            if {[string index $s1 $i] == [string index $s2 $i]} {
                # end of diff region
                set g(scrinline,$pos,$g(scrinline,$pos)) [list r $l2 \
                  [expr $i-$size] $i]
                incr g(scrinline,$pos)
                set g(scrinline,$pos,$g(scrinline,$pos)) [list l $l1 \
                  [expr $i-$size] $i]
                incr g(scrinline,$pos)
                set size 0
                incr cnt
            } else {
                incr size
            }
        } else {
            if {[string index $s1 $i] != [string index $s2 $i]} {
                set size 1
            }
        }
    }
    if {$size > 0} {
        # end of diff region
        set g(scrinline,$pos,$g(scrinline,$pos)) [list r $l2 [expr $i-$size] \
          $len2]
        incr g(scrinline,$pos)
        set g(scrinline,$pos,$g(scrinline,$pos)) [list l $l1 [expr $i-$size] \
          $len1]
        incr g(scrinline,$pos)
        incr cnt
    }
    return $cnt
}

###############################################################################
# the following code is used as the replacement body for the left and
# right widget procs. The purpose is to catch when the insertion point
# changes so we can update the line comparison window
###############################################################################

set text_widget_proc {
    global w
    set real "[lindex [info level [info level]] 0]_"
    set result [eval $real $command $args]
    if {$command == "mark"} {
        if {[lindex $args 0] == "set" && [lindex $args 1] == "insert"} {
            set i [lindex $args 2]
            set i0 "$i linestart"
            set i1 "$i lineend"
            set left [$w(LeftText)_ get $i0 $i1]
            set right [$w(RightText)_ get $i0 $i1]
            $w(BottomText) delete 1.0 end
            $w(BottomText) insert end "< $left\n> $right"
            # find characters that are different, and underline them
            if {$left != $right} {
                set left [split $left {}]
                set right [split $right {}]
                # n.b. we set c to an offset equal to whatever we have
                # prepended to the data...
                set c 2
                foreach l $left r $right {
                    if {[string compare $l $r] != 0} {
                        $w(BottomText) tag add diff 1.$c "1.$c+1c"
                        $w(BottomText) tag add diff 2.$c "2.$c+1c"
                    }
                    incr c
                }
                $w(BottomText) tag remove diff "1.0 lineend"
                $w(BottomText) tag remove diff "2.0 lineend"
            }
        }
    }
    return $result
}

###############################################################################
# create (if necessary) and show the find dialog
###############################################################################
proc show-find {} {
    debug-info "show-find ()"
    global w g
    global tcl_platform

    if {![winfo exists $w(findDialog)]} {
        toplevel $w(findDialog)
        wm group $w(findDialog) .
        wm transient $w(findDialog) .
        wm title $w(findDialog) "$g(name) Find"

        if {$g(windowingSystem) == "aqua"} {
            setAquaDialogStyle $w(findDialog)
        }

        # we don't want the window to be deleted, just hidden from view
        wm protocol $w(findDialog) WM_DELETE_WINDOW [list wm withdraw \
          $w(findDialog)]

        wm withdraw $w(findDialog)
        update idletasks

        frame $w(findDialog).content -bd 2 -relief groove
        pack $w(findDialog).content -side top -fill both -expand y -padx 0 \
          -pady 5

        frame $w(findDialog).buttons
        pack $w(findDialog).buttons -side bottom -fill x -expand n

        button $w(findDialog).buttons.doit -text "Find Next" -command do-find
        button $w(findDialog).buttons.dismiss -text "Dismiss" -command \
          "wm withdraw $w(findDialog)"
        pack $w(findDialog).buttons.dismiss -side right -pady 5 -padx 0
        pack $w(findDialog).buttons.doit -side right -pady 5 -padx 1

        set ff $w(findDialog).content.findFrame
        frame $ff -height 100 -bd 2 -relief flat
        pack $ff -side top -fill x -expand n -padx 0 -pady 5

        label $ff.label -text "Find what:" -underline 2

        entry $ff.entry -textvariable g(findString)

        checkbutton $ff.searchCase -text "Ignore Case" -offvalue 0 -onvalue 1 \
          -indicatoron true -variable g(findIgnoreCase)

        grid $ff.label -row 0 -column 0 -sticky e
        grid $ff.entry -row 0 -column 1 -sticky ew
        grid $ff.searchCase -row 0 -column 2 -sticky w
        grid columnconfigure $ff 0 -weight 0
        grid columnconfigure $ff 1 -weight 1
        grid columnconfigure $ff 2 -weight 0

        # we need this in other places...
        set w(findEntry) $ff.entry

        bind $ff.entry <Return> do-find

        set of $w(findDialog).content.optionsFrame
        frame $of -bd 2 -relief flat
        pack $of -side top -fill y -expand y -padx 10 -pady 10

        label $of.directionLabel -text "Search Direction:" -anchor e
        radiobutton $of.directionForward -indicatoron true -text "Down" \
          -value "-forward" -variable g(findDirection)
        radiobutton $of.directionBackward -text "Up" -value "-backward" \
          -indicatoron true -variable g(findDirection)


        label $of.windowLabel -text "Window:" -anchor e
        radiobutton $of.windowLeft -indicatoron true -text "Left" \
          -value $w(LeftText) -variable g(activeWindow)
        radiobutton $of.windowRight -indicatoron true -text "Right" \
          -value $w(RightText) -variable g(activeWindow)


        label $of.searchLabel -text "Search Type:" -anchor e
        radiobutton $of.searchExact -indicatoron true -text "Exact" \
          -value "-exact" -variable g(findType)
        radiobutton $of.searchRegexp -text "Regexp" -value "-regexp" \
          -indicatoron true -variable g(findType)

        grid $of.directionLabel -row 1 -column 0 -sticky w
        grid $of.directionForward -row 1 -column 1 -sticky w
        grid $of.directionBackward -row 1 -column 2 -sticky w

        grid $of.windowLabel -row 0 -column 0 -sticky w
        grid $of.windowLeft -row 0 -column 1 -sticky w
        grid $of.windowRight -row 0 -column 2 -sticky w

        grid $of.searchLabel -row 2 -column 0 -sticky w
        grid $of.searchExact -row 2 -column 1 -sticky w
        grid $of.searchRegexp -row 2 -column 2 -sticky w

        grid columnconfigure $of 0 -weight 0
        grid columnconfigure $of 1 -weight 0
        grid columnconfigure $of 2 -weight 1

        set g(findDirection) "-forward"
        set g(findType) "-exact"
        set g(findIgnoreCase) 1
        set g(lastSearch) ""
        if {$g(activeWindow) == ""} {
            set g(activeWindow) [focus]
            if {$g(activeWindow) != $w(LeftText) && $g(activeWindow) != \
              $w(RightText)} {
                set g(activeWindow) $w(LeftText)
            }
        }
    }

    centerWindow $w(findDialog)
    wm deiconify $w(findDialog)
    raise $w(findDialog)
    after idle focus $w(findEntry)
}


###############################################################################
# do the "Edit->Copy" functionality, by copying the current selection
# to the clipboard
###############################################################################
proc do-copy {} {
    clipboard clear -displayof .
    # figure out which window has the selection...
    catch {
        clipboard append [selection get -displayof .]
    }
}

###############################################################################
# search for the text in the find dialog
###############################################################################
proc do-find {} {
    debug-info "do-find ()"
    global g
    global w

    if {![winfo exists $w(findDialog)] || ![winfo ismapped $w(findDialog)]} {
        show-find
        return
    }

    set win $g(activeWindow)
    if {$win == ""} {
        set win $w(LeftText)
    }
    if {$g(lastSearch) != ""} {
        if {$g(findDirection) == "-forward"} {
            set start [$win index "insert +1c"]
        } else {
            set start insert
        }
    } else {
        set start 1.0
    }

    if {$g(findIgnoreCase)} {
        set result [$win search $g(findDirection) $g(findType) -nocase \
          -- $g(findString) $start]
    } else {
        set result [$win search $g(findDirection) $g(findType) \
          -- $g(findString) $start]
    }
    if {[string length $result] > 0} {
        # if this is a regular expression search, get the whole line and try
        # to figure out exactly what matched; otherwise we know we must
        # have matched the whole string...
        if {$g(findType) == "-regexp"} {
            set line [$win get $result "$result lineend"]
            regexp $g(findString) $line matchVar
            set length [string length $matchVar]
        } else {
            set length [string length $g(findString)]
        }
        set g(lastSearch) $result
        $win mark set insert $result
        $win tag remove sel 1.0 end
        $win tag add sel $result "$result + ${length}c"
        $win see $result
        focus $win
        # should I somehow snap to the nearest diff? Probably not...
    } else {
        bell

    }
}

###############################################################################
# Build the menu bar
###############################################################################
proc build-menubar {} {
    debug-info "build-menubar ()"
    global g
    global opts
    global w

    menu $w(menubar)

    # this is just temporary shorthand ...
    set menubar $w(menubar)


    # First, the menu buttons...
    set fileMenu $w(menubar).file
    set viewMenu $w(menubar).view
    set helpMenu $w(menubar).help
    set editMenu $w(menubar).edit
    set mergeMenu $w(menubar).window
    set markMenu $w(menubar).marks

    $w(menubar) add cascade -label "File" -menu $fileMenu -underline 0
    $w(menubar) add cascade -label "Edit" -menu $editMenu -underline 0
    $w(menubar) add cascade -label "View" -menu $viewMenu -underline 0
    $w(menubar) add cascade -label "Mark" -menu $markMenu -underline 3
    $w(menubar) add cascade -label "Merge" -menu $mergeMenu -underline 0
    $w(menubar) add cascade -label "Help" -menu $helpMenu -underline 0

    # these, however, are used in other places..
    set w(fileMenu) $fileMenu
    set w(viewMenu) $viewMenu
    set w(helpMenu) $helpMenu
    set w(editMenu) $editMenu
    set w(mergeMenu) $mergeMenu
    set w(markMenu) $markMenu

    # Now, the menus...

    # Mark menu...
    menu $markMenu
    $markMenu add command -label "Mark Current Diff" -command [list diffmark \
      mark] -underline 0
    $markMenu add command -label "Clear Current Diff Mark" -command \
      [list diffmark clear] -underline 0

    set "g(tooltip,Mark Current Diff)" "Create a marker for the current \
      difference record"
    set "g(tooltip,Clear Current Diff Mark)" "Clear the marker for the \
      current difference record"

    # File menu...
    menu $fileMenu
    $fileMenu add command -label "New..." -underline 0 -command {do-new-diff}
    $fileMenu add separator
    $fileMenu add command -label "Recompute Diffs" -underline 0 \
      -accelerator r -command recompute-diff
    $fileMenu add command -label "Write Report..." -command \
      [list write-report popup] -underline 0
    $fileMenu add separator
    $fileMenu add command -label "Exit" -underline 1 -accelerator q \
      -command do-exit

    # Edit menu...  If you change, add or remove labels, be sure and
    # update the tooltips.
    menu $editMenu
    $editMenu add command -label "Copy" -underline 0 -command do-copy
    $editMenu add separator
    $editMenu add command -label "Find..." -underline 0 -command show-find
    $editMenu add separator
    $editMenu add command -label "Edit File 1" -command {
        set g(activeWindow) $w(LeftText)
        do-edit
    } -underline 10
    $editMenu add command -label "Edit File 2" -command {
        set g(activeWindow) $w(RightText)
        do-edit
    } -underline 10
    $editMenu add separator
    $editMenu add command -label "Preferences..." -underline 0 \
      -command customize

    set "g(tooltip,Copy)" "Copy the currently selected text to the clipboard"
    set "g(tooltip,Find...)" "Pop up a dialog to search for a string within \
      either file"
    set "g(tooltip,Edit File 1)" "Launch an editor on the file on the left \
      side of the window"
    set "g(tooltip,Edit File 2)" "Launch an editor on the file on the right \
      side of the window"
    set "g(tooltip,Preferences...)" "Pop up a window to customize $g(name)"

    # View menu...  If you change, add or remove labels, be sure and
    # update the tooltips.
    menu $viewMenu
    $viewMenu add checkbutton -label "Ignore White Spaces" -underline 8 \
      -variable opts(ignoreblanks) \
      -command do-show-ignoreblanks

    $viewMenu add checkbutton -label "Show Line Numbers" -underline 12 \
      -variable opts(showln) \
      -command do-show-linenumbers

    $viewMenu add checkbutton -label "Show Change Bars" -underline 12 \
      -variable opts(showcbs) \
      -command do-show-changebars

    $viewMenu add checkbutton -label "Show Diff Map" -underline 5 \
      -variable opts(showmap) -command do-show-map

    $viewMenu add checkbutton -label "Show Line Comparison Window" \
      -underline 11 -variable opts(showlineview) \
      -command do-show-lineview

    $viewMenu add checkbutton -label "Show Inline Comparison (byte)" \
      -variable opts(showinline1) \
      -command do-show-inline1

    $viewMenu add checkbutton -label "Show Inline Comparison (recursive)" \
      -variable opts(showinline2) \
      -command do-show-inline2

    $viewMenu add separator

    $viewMenu add checkbutton -label "Synchronize Scrollbars" -underline 0 \
      -variable opts(syncscroll)
    $viewMenu add checkbutton -label "Auto Center" -underline 0 \
      -variable opts(autocenter) -command {if \
      {$opts(autocenter)} {center}}
    $viewMenu add checkbutton -label "Auto Select" -underline 1 \
      -variable opts(autoselect)

    $viewMenu add separator

    $viewMenu add command -label "First Diff" -underline 0 -command \
      {move first} -accelerator "F"
    $viewMenu add command -label "Previous Diff" -underline 0 -command {move \
      -1} -accelerator "P"
    $viewMenu add command -label "Center Current Diff" -underline 0 \
      -command {center} -accelerator "C"
    $viewMenu add command -label "Next Diff" -underline 0 -command {move 1} \
      -accelerator "N"
    $viewMenu add command -label "Last Diff" -underline 0 -command \
      {move last} -accelerator "L"

    set "g(tooltip,Show Change Bars)" "If set, show the changebar column for \
       each line of each file"
    set "g(tooltip,Show Line Numbers)" "If set, show line numbers beside each \
       line of each file"
    set "g(tooltip,Synchronize Scrollbars)" "If set, scrolling either window \
       will scroll both windows"
    set "g(tooltip,Diff Map)" "If set, display the graphical \"Difference \
      Map\" in the center of the display"
    set "g(tooltip,Show Line Comparison Window)" "If set, display the window \
       with byte-by-byte differences"
    set "g(tooltip,Show Inline Comparison (byte))" "If set, display inline \
      byte-by-byte differences"
    set "g(tooltip,Show Inline Comparison (recursive))" "If set, display \
      inline differences based on recursive matching regions"
    set "g(tooltip,Auto Select)" "If set, automatically selects the nearest \
       diff record while scrolling"
    set "g(tooltip,Auto Center)" "If set, moving to another diff record will \
       center the diff on the screen"
    set "g(tooltip,Center Current Diff)" "Center the display around the \
      current diff record"
    set "g(tooltip,First Diff)" "Go to the first difference"
    set "g(tooltip,Last Diff)" "Go to the last difference"
    set "g(tooltip,Previous Diff)" "Go to the diff record just prior to the \
       current diff record"
    set "g(tooltip,Next Diff)" "Go to the diff record just after the current \
       diff record"
    set "g(tooltip,Ignore White Spaces)" "If set, changes in whitespaces are \
       ignored"

    # Merge menu. If you change, add or remove labels, be sure and
    # update the tooltips.
    menu $mergeMenu
    $mergeMenu add checkbutton -label "Show Merge Window" -underline 9 \
      -variable g(showmerge) -command "do-show-merge 1"
    $mergeMenu add command -label "Write Merge File..." -underline 6 \
      -command popup-merge
    set "g(tooltip,Show Merge Window)" "Pops up a window showing the current \
       merge results"
    set "g(tooltip,Write Merge File)" "Write the merge file to disk. You will \
       be prompted for a filename"

    # Help menu. If you change, add or remove labels, be sure and
    # update the tooltips.
    menu $helpMenu
    $helpMenu add command -label "On GUI" -underline 3 -command do-help
    $helpMenu add command -label "On Command Line" -underline 3 \
      -command "do-usage gui"
    $helpMenu add command -label "On Preferences" -underline 3 \
      -command do-help-preferences
    $helpMenu add separator
    $helpMenu add command -label "About $g(name)" -underline 0 -command do-about
    $helpMenu add command -label "About Wish" -underline 0 -command about_wish
    $helpMenu add command -label "About Diff" -underline 0 -command about_diff

    bind $fileMenu <<MenuSelect>> {showTooltip menu %W}
    bind $editMenu <<MenuSelect>> {showTooltip menu %W}
    bind $viewMenu <<MenuSelect>> {showTooltip menu %W}
    bind $markMenu <<MenuSelect>> {showTooltip menu %W}
    bind $mergeMenu <<MenuSelect>> {showTooltip menu %W}
    bind $helpMenu <<MenuSelect>> {showTooltip menu %W}

    set "g(tooltip,On Preferences)" "Show help on the user-settable preferences"
    set "g(tooltip,On GUI)" "Show help on how to use the Graphical User \
      Interface"
    set "g(tooltip,On Command Line)" "Show help on the command line arguments"
    set "g(tooltip,About $g(name))" "Show information about this application"
    set "g(tooltip,About Wish)" "Show information about Wish"
    set "g(tooltip,About Diff)" "Show information about diff"
}

###############################################################################
# Show explanation of item in the status bar at the bottom.
# Now used only for menu items
###############################################################################
proc showTooltip {which w} {
    global tooltip
    global g
    switch -- $which {
    menu {
            if {[catch {$w entrycget active -label} label]} {
                set label ""
            }
            if {[info exists g(tooltip,$label)]} {
                set g(statusInfo) $g(tooltip,$label)
            } else {
                set g(statusInfo) $label
            }
            update idletasks
        }
    button {
            if {[info exists g(tooltip,$w)]} {
                set g(statusInfo) $g(tooltip,$w)
            } else {
                set g(statusInfo) ""
            }
            update idletasks
        }
    }
}

###############################################################################
# Build the toolbar, in text or image mode
###############################################################################
proc build-toolbar {} {
    debug-info "build-toolbar ()"
    global w g
    global opts

    frame $w(toolbar) -bd 0

    set toolbar $w(toolbar)

    # these are used in other places..
    set w(combo) $toolbar.combo
    set w(rediff_im) $toolbar.rediff_im
    set w(rediff_tx) $toolbar.rediff_tx
    set w(find_im) $toolbar.find_im
    set w(find_tx) $toolbar.find_tx
    set w(mergeChoiceLabel) $toolbar.mergechoicelbl
    set w(mergeChoice1_im) $toolbar.m1_im
    set w(mergeChoice1_tx) $toolbar.m1_tx
    set w(mergeChoice2_im) $toolbar.m2_im
    set w(mergeChoice2_tx) $toolbar.m2_tx
    set w(mergeChoice12_im) $toolbar.m12_im
    set w(mergeChoice12_tx) $toolbar.m12_tx
    set w(mergeChoice21_im) $toolbar.m21_im
    set w(mergeChoice21_tx) $toolbar.m21_tx
    set w(diffNavLabel) $toolbar.diffnavlbl
    set w(prevDiff_im) $toolbar.prev_im
    set w(prevDiff_tx) $toolbar.prev_tx
    set w(firstDiff_im) $toolbar.first_im
    set w(firstDiff_tx) $toolbar.first_tx
    set w(lastDiff_im) $toolbar.last_im
    set w(lastDiff_tx) $toolbar.last_tx
    set w(nextDiff_im) $toolbar.next_im
    set w(nextDiff_tx) $toolbar.next_tx
    set w(centerDiffs_im) $toolbar.center_im
    set w(centerDiffs_tx) $toolbar.center_tx
    set w(markLabel) $toolbar.bkmklbl
    set w(markSet_im) $toolbar.bkmkset_im
    set w(markSet_tx) $toolbar.bkmkset_tx
    set w(markClear_im) $toolbar.bkmkclear_im
    set w(markClear_tx) $toolbar.bkmkclear_tx
    set w(saveLabel) $toolbar.savelbl
    set w(saveLeft_im) $toolbar.saveleft_im
    set w(saveLeft_tx) $toolbar.saveleft_tx
    set w(saveRight_im) $toolbar.saveright_im
    set w(saveRight_tx) $toolbar.saveright_tx

    # separators
    toolsep $toolbar.sep1
    toolsep $toolbar.sep2
    toolsep $toolbar.sep3
    toolsep $toolbar.sep4
    toolsep $toolbar.sep5
    toolsep $toolbar.sep6
    toolsep $toolbar.sep7

    # The combo box
    ::combobox::combobox $toolbar.combo -borderwidth 1 -editable false \
      -command moveTo -width 20

    # rediff...
    toolbutton $toolbar.rediff_im -image rediffImage -command recompute-diff \
      -bd 1
    toolbutton $toolbar.rediff_tx -text "Rediff" -command recompute-diff \
      -bd 1 -pady 1

    # find...
    toolbutton $toolbar.find_im -image findImage -command do-find -bd 1
    toolbutton $toolbar.find_tx -text "Find" -command do-find -bd 1 -pady 1

    # navigation widgets
    label $toolbar.diffnavlbl -text "Diff:" -pady 0 -bd 2 -relief groove

    toolbutton $toolbar.prev_im -image prevDiffImage -command [list move -1] \
      -bd 1
    toolbutton $toolbar.prev_tx -text "Prev" -command [list move -1] -bd 1 \
      -pady 1

    toolbutton $toolbar.next_im -image nextDiffImage -command [list move 1] \
      -bd 1
    toolbutton $toolbar.next_tx -text "Next" -command [list move 1] -bd 1 \
      -pady 1

    toolbutton $toolbar.first_im -image firstDiffImage -command [list move \
      first] -bd 1
    toolbutton $toolbar.first_tx -text "First" -command [list move first] \
      -bd 1 -pady 1

    toolbutton $toolbar.last_im -image lastDiffImage -command [list move \
      last] -bd 1
    toolbutton $toolbar.last_tx -text "Last" -command [list move last] -bd 1 \
      -pady 1

    toolbutton $toolbar.center_im -image centerDiffsImage -command center -bd 1
    toolbutton $toolbar.center_tx -text "Center" -command center -bd 1 -pady 1

    # save widgets
    label $toolbar.savelbl -text "Save:" -pady 0 -bd 2 -relief groove
    toolbutton $toolbar.saveleft_im -text "S1" -command [list save-panel left] \
      -bd 1 -pady 1
    toolbutton $toolbar.saveleft_tx -text "Save L" -command [list save-panel \
      left] -bd 1 -pady 1
    toolbutton $toolbar.saveright_im -text "S2" -command [list save-panel \
      right] -bd 1 -pady 1
    toolbutton $toolbar.saveright_tx -text "Save R" -command [list save-panel \
      right] -bd 1 -pady 1

    # the merge widgets
    label $toolbar.mergechoicelbl -text "Merge:" -pady 0 -bd 2 -relief groove

    radiobutton $toolbar.m2_im -borderwidth 1 -indicatoron false \
      -selectcolor $w(selcolor) \
      -image mergeChoice2Image -value 2 -variable g(toggle) -command \
      [list do-merge-choice 2] -takefocus 0
    radiobutton $toolbar.m2_tx -borderwidth 1 -indicatoron true -text "R" \
      -value 2 -variable g(toggle) -command [list do-merge-choice 2] \
      -takefocus 0

    radiobutton $toolbar.m1_im -borderwidth 1 -indicatoron false \
      -selectcolor $w(selcolor) \
      -image mergeChoice1Image -value 1 -variable g(toggle) -command \
      [list do-merge-choice 1] -takefocus 0
    radiobutton $toolbar.m1_tx -borderwidth 1 -indicatoron true -text "L" \
      -value 1 -variable g(toggle) -command [list do-merge-choice 1] \
      -takefocus 0

    radiobutton $toolbar.m12_im -borderwidth 1 -indicatoron false \
      -selectcolor $w(selcolor) \
      -image mergeChoice12Image -value 12 -variable g(toggle) -command \
      [list do-merge-choice 12] -takefocus 0
    radiobutton $toolbar.m12_tx -borderwidth 1 -indicatoron true -text "LR" \
      -value 12 -variable g(toggle) -command [list do-merge-choice 12] \
      -takefocus 0

    radiobutton $toolbar.m21_im -borderwidth 1 -indicatoron false \
      -selectcolor $w(selcolor) \
      -image mergeChoice21Image -value 21 -variable g(toggle) -command \
      [list do-merge-choice 21] -takefocus 0
    radiobutton $toolbar.m21_tx -borderwidth 1 -indicatoron true -text "RL" \
      -value 21 -variable g(toggle) -command [list do-merge-choice 21] \
      -takefocus 0

    # The bookmarks
    label $toolbar.bkmklbl -text "Mark:" -pady 0 -bd 2 -relief groove

    toolbutton $toolbar.bkmkset_im -image markSetImage -command \
      [list diffmark mark] -bd 1
    toolbutton $toolbar.bkmkset_tx -text "Set" -command [list diffmark mark] \
      -bd 1 -pady 1

    toolbutton $toolbar.bkmkclear_im -image markClearImage -command \
      [list diffmark clear] -bd 1
    toolbutton $toolbar.bkmkclear_tx -text "Clear" -command [list diffmark \
      clear] -bd 1 -pady 1

    set_tooltips $w(find_im) {"Pop up a dialog to search for a string within \
      either file"}
    set_tooltips $w(find_tx) {"Pop up a dialog to search for a string within \
      either file"}
    set_tooltips $w(rediff_im) {"Recompute and redisplay the difference \
      records"}
    set_tooltips $w(rediff_tx) {"Recompute and redisplay the difference \
      records"}
    set_tooltips $w(mergeChoice12_im) {"select the diff on the left then \
      right for  merging"}
    set_tooltips $w(mergeChoice12_tx) {"select the diff on the left then \
      right for  merging"}
    set_tooltips $w(mergeChoice1_im) {"select the diff on the left for merging"}
    set_tooltips $w(mergeChoice1_tx) {"select the diff on the left for merging"}
    set_tooltips $w(mergeChoice2_im) {"select the diff on the right for \
      merging"}
    set_tooltips $w(mergeChoice2_tx) {"select the diff on the right for \
      merging"}
    set_tooltips $w(mergeChoice21_im) {"select the diff on the right then \
      left for  merging"}
    set_tooltips $w(mergeChoice21_tx) {"select the diff on the right then \
      left for  merging"}
    set_tooltips $w(prevDiff_im) {"Previous Diff"}
    set_tooltips $w(prevDiff_tx) {"Previous Diff"}
    set_tooltips $w(nextDiff_im) {"Next Diff"}
    set_tooltips $w(nextDiff_tx) {"Next Diff"}
    set_tooltips $w(firstDiff_im) {"First Diff"}
    set_tooltips $w(firstDiff_tx) {"First Diff"}
    set_tooltips $w(lastDiff_im) {"Last Diff"}
    set_tooltips $w(lastDiff_tx) {"Last Diff"}
    set_tooltips $w(markSet_im) {"Mark current diff"}
    set_tooltips $w(markSet_tx) {"Mark current diff"}
    set_tooltips $w(markClear_im) {"Clear current diff mark"}
    set_tooltips $w(markClear_tx) {"Clear current diff mark"}
    set_tooltips $w(saveLeft_im) {"Save left panel to file"}
    set_tooltips $w(saveLeft_tx) {"Save left panel to file"}
    set_tooltips $w(saveRight_im) {"Save right panel to file"}
    set_tooltips $w(saveRight_tx) {"Save right panel to file"}
    set_tooltips $w(centerDiffs_im) {"Center Current Diff"}
    set_tooltips $w(centerDiffs_tx) {"Center Current Diff"}

    pack-toolbuttons $toolbar
}

proc pack-toolbuttons {toolbar} {
    global opts

    if {$opts(toolbarIcons)} {
        set bp "im"
    } else {
        set bp "tx"
    }

    pack $toolbar.combo -side left -padx 2
    pack $toolbar.sep1 -side left -fill y -pady 2 -padx 2
    pack $toolbar.rediff_$bp -side left -padx 2
    pack $toolbar.find_$bp -side left -padx 2
    pack $toolbar.sep2 -side left -fill y -pady 2 -padx 2
    pack $toolbar.mergechoicelbl -side left -padx 2
    pack $toolbar.m12_$bp $toolbar.m1_$bp $toolbar.m2_$bp $toolbar.m21_$bp \
      -side left -padx 2
    pack $toolbar.sep3 -side left -fill y -pady 2 -padx 2
    pack $toolbar.diffnavlbl -side left -pady 2 -padx 2
    pack $toolbar.first_$bp $toolbar.last_$bp $toolbar.prev_$bp \
      $toolbar.next_$bp -side left -pady 2 -padx 2
    pack $toolbar.sep4 -side left -fill y -pady 2 -padx 2
    pack $toolbar.center_$bp -side left -pady 2 -padx 1
    pack $toolbar.sep5 -side left -fill y -pady 2 -padx 2
    pack $toolbar.savelbl -side left -padx 2
    pack $toolbar.saveleft_$bp $toolbar.saveright_$bp -side left -pady 2 -padx 2
    pack $toolbar.sep7 -side left -fill y -pady 2 -padx 2
    pack $toolbar.bkmklbl -side left -padx 2
    pack $toolbar.bkmkset_$bp $toolbar.bkmkclear_$bp -side left -pady 2 -padx 2
    pack $toolbar.sep6 -side left -fill y -pady 2 -padx 2

    foreach b [info commands $toolbar.mark*] {
        pack $b -side left -fill y -pady 2 -padx 2
    }

    foreach b [info commands $toolbar.mark*] {
        $b configure -relief $opts(relief)
    }
    foreach b [info commands $toolbar.*_$bp] {
        $b configure -relief $opts(relief)
    }

    # Radiobuttons ignore relief configuration if they have an image, so we
    # set their borderwidth to 0 if we want them flat.
    if {$opts(relief) == "flat" && $opts(toolbarIcons)} {
        set bord 0
    } else {
        set bord 1
    }
    foreach b [info commands $toolbar.m1*] {
        $b configure -bd $bord
    }
    foreach b [info commands $toolbar.m2*] {
        $b configure -bd $bord
    }
}

proc reconfigure-toolbar {} {
    debug-info "reconfigure-toolbar ()"
    global w

    foreach button [winfo children $w(toolbar)] {
        pack forget $button
    }

    pack-toolbuttons $w(toolbar)
}

proc build-status {} {
    debug-info "build-status ()"
    global w
    global g

    frame $w(status) -bd 0

    set w(statusLabel) $w(status).label
    set w(statusCurrent) $w(status).current

    # MacOS has a resize handle in the bottom right which will sit
    # on top of whatever is placed there. So, we'll add a little bit
    # of whitespace there. It's harmless, so we'll do it on all of the
    # platforms.
    label $w(status).blank -image nullImage -width 16 -bd 1 -relief sunken

    label $w(statusCurrent) -textvariable g(statusCurrent) -anchor e \
      -width 14 -borderwidth 1 -relief sunken -padx 4 -pady 2
    label $w(statusLabel) -textvariable g(statusInfo) -anchor w -width 1 \
      -borderwidth 1 -relief sunken -pady 2
    pack $w(status).blank -side right -fill y

    pack $w(statusCurrent) -side right -fill y -expand n
    pack $w(statusLabel) -side left -fill both -expand y
}

###############################################################################
# handles events over the map
###############################################################################
proc handleMapEvent {event y} {
    global opts
    global w
    global g
    #debug-info "handleMapEvent $event $y"

    switch -- $event {
    B1-Press {
            set ty1 [lindex $g(thumbBbox) 1]
            set ty2 [lindex $g(thumbBbox) 3]
            if {$y >= $ty1 && $y <= $ty2} {
                set g(mapScrolling) 1

                # this captures the negative delta between the mouse press \
                  and the top
                # of the thumbbox. It's used so when we scroll by moving the 
                # mouse, we can keep this distance constant. This is how all
                # scrollbars work, and it's what the user expects.
                set g(thumbDeltaY) [expr -1 * ($y - $ty1 - 2)]

            }
        }
    B1-Motion {
            if {[info exists g(mapScrolling)]} {
                incr y $g(thumbDeltaY)

                map-seek $y
            }
        }
    B1-Release {
            show-info ""
            set ty1 [lindex $g(thumbBbox) 1]
            set ty2 [lindex $g(thumbBbox) 3]
            # if we release over the trough (*not* over the thumb)
            # just scroll by the size of the thumb
            if {$y < $ty1 || $y > $ty2} {
                if {$y < $ty1} {
                    # if vertical scrollbar syncing is turned on,
                    # all the other windows should toe the line
                    # appropriately...
                    $w(RightText) yview scroll -1 pages
                } else {
                    $w(RightText) yview scroll 1 pages
                }

            } else {
                # do nothing
            }

            catch {unset g(mapScrolling)}
        }
    }
}

# makes a toolbar "separator"
proc toolsep {w} {
    label $w -image [image create photo] -highlightthickness 0 -bd 1 -width 0 \
      -relief groove
    return $w
}

proc toolbutton {w args} {
    global tcl_platform
    global opts
    global g

    # create the button
    eval button $w $args

    # add minimal tooltip-like support
    bind $w <Enter> [list toolbutton:handleEvent <Enter> %W]
    bind $w <Leave> [list toolbutton:handleEvent <Leave> %W]
    bind $w <FocusIn> [list toolbutton:handleEvent <FocusIn> %W]
    bind $w <FocusOut> [list toolbutton:handleEvent <FocusOut> %W]

    $w configure -relief $opts(relief)

    return $w
}

# handle events in our fancy toolbuttons...
proc toolbutton:handleEvent {event w {isToolbutton 1}} {
    global g
    global opts

    switch -- $event {
    "<Enter>" {
            showTooltip button $w
            if {$opts(fancyButtons) && $isToolbutton && [$w cget -state] == \
              "normal"} {
                $w configure -relief raised
            }
        }
    "<Leave>" {
            set g(statusInfo) ""
            if {$opts(fancyButtons) && $isToolbutton} {
                $w configure -relief flat
            }
        }
    "<FocusIn>" {
            showTooltip button $w
            if {$opts(fancyButtons) && $isToolbutton && [$w cget -state] == \
              "normal"} {
                $w configure -relief raised
            }
        }
    "<FocusOut>" {
            set g(statusInfo) ""
            if {$opts(fancyButtons) && $isToolbutton} {
                $w configure -relief flat
            }
        }
    }
}

###############################################################################
# move the map thumb to correspond to current shown merge...
###############################################################################
proc map-move-thumb {y1 y2} {
    global g
    global w

    set thumbheight [expr {($y2 - $y1) * $g(mapheight)}]
    if {$thumbheight < $g(thumbMinHeight)} {
        set thumbheight $g(thumbMinHeight)
    }

    if {![info exists g(mapwidth)]} {
        set g(mapwidth) 0
    }
    set x1 1
    set x2 [expr {$g(mapwidth) - 3}]

    # why -2? it's the thickness of our border...
    set y1 [expr {int(($y1 * $g(mapheight)) - 2)}]
    if {$y1 < 0} {
        set y1 0
    }

    set y2 [expr {$y1 + $thumbheight}]
    if {$y2 > $g(mapheight)} {
        set y2 $g(mapheight)
        set y1 [expr {$y2 - $thumbheight}]
    }

    set dx1 [expr {$x1 + 1}]
    set dx2 [expr {$x2 - 1}]
    set dy1 [expr {$y1 + 1}]
    set dy2 [expr {$y2 - 1}]

    $w(mapCanvas) coords thumbUL $x1 $y2 $x1 $y1 $x2 $y1 $dx2 $dy1 $dx1 $dy1 \
      $dx1 $dy2
    $w(mapCanvas) coords thumbLR $dx1 $y2 $x2 $y2 $x2 $dy1 $dx2 $dy1 $dx2 \
      $dy2 $dx1 $dy2

    set g(thumbBbox) [list $x1 $y1 $x2 $y2]
    set g(thumbHeight) $thumbheight
}

###############################################################################
# Bind keys for Next, Prev, Center, Merge choices 1 and 2
#
# N.B. This is GROSS! It might have been necessary in earlier versions,
# but now I think it needs a serious rewriite. We are now overriding
# the text widget, so we can probably just disable the insert and delete
# commands, and use something like insert_ and delete_ internally.
###############################################################################
proc common-navigation {args} {
    global w

    bind . <Control-f> do-find

    foreach widget $args {
        # this effectively disables the widget, without having to
        # resort to actually disabling the widget (the latter which
        # has some annoying side effects). What we really want is to
        # only disable keys that get inserted, but that's difficult
        # to do, and this works almost as well...
        bind $widget <KeyPress> {break}

        bind $widget <Alt-KeyPress> {continue}

        bind $widget <<Paste>> {break}


        # ... but now we need to restore some navigation key bindings
        # which got lost because we disable all keys. Since we are
        # attaching bindings that duplicate class bindings, we need
        # to be sure and include the break, so the events don't fire
        # twice (once for the widget, once for the class). There is
        # probably a much better way to do all this, but I'm too
        # lazy to figure it out...
        foreach event [list Next Prior Up Down Left Right Home End] {
            foreach modifier [list {} Shift Control Shift-Control] {
                set binding [bind Text <${modifier}${event}>]
                if {[string length $binding] > 0} {
                    bind $widget "<${modifier}${event}>" "
                        ${binding}
                        break
                    "
                }
            }
        }

        # these bindings allow control-f, tab and shift-tab to work
        # in spite of the fact we bound Any-KeyPress to a null action
        bind $widget <Control-f> continue

        bind $widget <Tab> continue

        bind $widget <Shift-Tab> continue
        bind $widget <Control-c> "
            do-copy
            break
        "
        bind $widget <Control-Insert> "
            do-copy
            break
        "
        bind $widget <<Copy>> "
            do-copy
            break
        "


        bind $widget <c> "
            center
            break
        "
        bind $widget <n> "
            move 1
            break
        "
        bind $widget <p> "
            move -1
            break
        "
        bind $widget <f> "
            move first
            break
        "
        bind $widget <l> "
            move last
            break
        "
        bind $widget <q> "
            do-exit
            break
        "
        bind $widget <r> "
            recompute-diff
            break
        "
        bind $widget <Return> "
            moveNearest $widget mark insert
            break
        "

        # these bindings keep Alt- modified keys from triggering
        # the above actions. This way, any Alt combinations that
        # should open a menu will...
        foreach key [list c n p f l] {
            bind $widget <Alt-$key> {continue}
        }

        bind $widget <Double-1> "
            moveNearest $widget xy %x %y
            break
        "

        bind $widget <Key-1> "
            do-merge-choice 1
            break
        "
        bind $widget <Key-2> "
            do-merge-choice 2
            break
        "
        bind $widget <Key-3> "
            do-merge-choice 12
            break
        "
        bind $widget <Key-4> "
            do-merge-choice 21
            break
        "
    }
}

###############################################################################
# set or clear a "diff mark" -- a hot button to move to a particular diff
###############################################################################
proc diffmark {option {diff -1}} {
    debug-info "diffmark ($option $diff)"
    global g
    global w

    if {$diff == -1} {
        set diff $g(pos)
    }

    set widget $w(toolbar).mark$diff

    switch -- $option {
    activate {
            move $diff 0 1
        }
    mark {
            if {![winfo exists $widget]} {
                toolbutton $widget -text "\[$diff\]" -command [list diffmark \
                  activate $diff] -bd 1 -pady 1
                pack $widget -side left -padx 2
                set g(tooltip,$widget) "Diff Marker: Jump to diff record \
                  number $diff"
            }
            update-display
        }
    clear {
            if {[winfo exists $widget]} {
                destroy $widget
                catch {unset g(tooltip,$widget)}
            }
            update-display
        }
    clearall {
            set bookmarks [info commands $w(toolbar).mark*]
            if {[llength $bookmarks] > 0} {
                foreach widget $bookmarks {
                    destroy $widget
                    catch {unset g(tooltip,$widget)}
                }
            }
            update-display
        }
    }
}

###############################################################################
# Customize the display (among other things).
###############################################################################
proc customize {} {
    debug-info "customize ()"
    global pref
    global g
    global w
    global opts
    global tmpopts
    global tcl_platform

    catch {destroy $w(preferences)}
    toplevel $w(preferences)

    wm title $w(preferences) "$g(name) Preferences"
    wm transient $w(preferences) .
    wm group $w(preferences) .

    if {$g(windowingSystem) == "aqua"} {
        setAquaDialogStyle $w(preferences)
    }

    wm withdraw $w(preferences)

    # the button frame...
    frame $w(preferences).buttons -bd 0
    button $w(preferences).buttons.dismiss -width 8 -text "Dismiss" \
      -command {destroy $w(preferences)}
    button $w(preferences).buttons.apply -width 8 -text "Apply" \
      -command {apply 1}
    button $w(preferences).buttons.save -width 8 -text "Save" -command save

    button $w(preferences).buttons.help -width 8 -text "Help" \
      -command do-help-preferences

    pack $w(preferences).buttons -side bottom -fill x
    pack $w(preferences).buttons.dismiss -side right -padx 10 -pady 5
    pack $w(preferences).buttons.help -side right -padx 10 -pady 5
    pack $w(preferences).buttons.save -side right -padx 1 -pady 5
    pack $w(preferences).buttons.apply -side right -padx 1 -pady 5

    # a series of checkbuttons to act as a poor mans notebook tab
    frame $w(preferences).notebook -bd 0
    pack $w(preferences).notebook -side top -fill x -pady 4
    set pagelist {}

    # The relief makes these work, so we don't need to use the selcolor
    # Radiobuttons without indicators look rather sucky on MacOSX, so
    # we'll tweak the style for that platform
    if {$::tcl_platform(os) == "Darwin"} {
        set indicatoron true
    } else {
        set indicatoron false
    }
    foreach page [list General Display Appearance] {
        set frame $w(preferences).f$page
        lappend pagelist $frame
        set rb $w(preferences).notebook.f$page
        radiobutton $rb -command "customize-selectPage $frame" \
          -selectcolor $w(background) \
          -variable g(prefPage) -value $frame -height 2 -text $page \
          -indicatoron $indicatoron -borderwidth 1

        pack $rb -side left

        frame $frame -bd 2 -relief groove -width 400 -height 300
    }
    set g(prefPage) $w(preferences).fGeneral

    # make sure our labels are defined
    customize-initLabels

    # this is an option that we support internally, but don't give
    # the user a way to directly edit (right now, anyway). But we
    # need to make sure tmpopts knows about it
    set tmpopts(customCode) $opts(customCode)

    # General
    set count 0
    set frame $w(preferences).fGeneral
    foreach key {diffcmd ignoreblanksopt tmpdir editor filetypes geometry } {
        label $frame.l$count -text "$pref($key): " -anchor w
        set tmpopts($key) $opts($key)
        entry $frame.e$count -textvariable tmpopts($key) -width 50 -bd 2 \
          -relief sunken

        grid $frame.l$count -row $count -column 0 -sticky w -padx 5 -pady 2
        grid $frame.e$count -row $count -column 1 -sticky ew -padx 5 -pady 2

        incr count
    }

    # this is just for filler...
    label $frame.filler -text {}
    grid $frame.filler -row $count
    incr count

    foreach key {fancyButtons toolbarIcons autocenter syncscroll autoselect} {
        label $frame.l$count -text "$pref($key): " -anchor w
        set tmpopts($key) $opts($key)
        checkbutton $frame.c$count -indicatoron true -text "$pref($key)" \
          -justify left -onvalue 1 -offvalue 0 -variable tmpopts($key)

        set tmpopts($key) $opts($key)

        if {$key == "fancyButtons" && $g(windowingSystem) == "aqua"} {
            # Skipit - nothing to do
            incr count
            continue
        }

        grid $frame.c$count -row $count -column 0 -columnspan 2 -sticky w \
          -padx 5

        incr count
    }

    grid columnconfigure $frame 0 -weight 0
    grid columnconfigure $frame 1 -weight 1

    # this, in effect, adds a hidden row at the bottom which takes
    # up any extra room

    grid rowconfigure $frame $count -weight 1

    # pack this window for a brief moment, and compute the window
    # size. We'll do this for each "page" and find the largest
    # size to be the size of the dialog
    pack $frame -side right -fill both -expand y
    update idletasks
    set maxwidth [winfo reqwidth $w(preferences)]
    set maxheight [winfo reqheight $w(preferences)]
    pack forget $frame

    # Appearance
    set frame $w(preferences).fAppearance
    set count 0
    foreach key {textopt difftag deltag instag chgtag currtag bytetag \
      inlinetag overlaptag} {
        label $frame.l$count -text "$pref($key): " -anchor w
        set tmpopts($key) $opts($key)
        entry $frame.e$count -textvariable tmpopts($key) -bd 2 -relief sunken

        grid $frame.l$count -row $count -column 0 -sticky w -padx 5 -pady 2
        grid $frame.e$count -row $count -column 1 -sticky ew -padx 5 -pady 2

        incr count
    }
    grid columnconfigure $frame 0 -weight 0
    grid columnconfigure $frame 1 -weight 1

    # tabstops are placed after a little extra whitespace, since it is
    # slightly different than all of the other options (ie: it's not
    # a list of widget options)
    frame $frame.sep$count -bd 0 -height 4
    grid $frame.sep$count -row $count -column 0 -stick ew -columnspan 2 \
      -padx 5 -pady 2
    incr count

    set key "tabstops"
    set tmpopts($key) $opts($key)
    label $frame.l$count -text "$pref($key):" -anchor w
    set tmpopts($key) $opts($key)
    entry $frame.e$count -textvariable tmpopts($key) -bd 2 -relief sunken \
      -width 3
    grid $frame.l$count -row $count -column 0 -sticky w -padx 5 -pady 2
    grid $frame.e$count -row $count -column 1 -sticky w -padx 5 -pady 2
    incr count

    # add a tiny bit of validation, so the user can only enter numbers
    trace variable tmpopts($key) w [list validate integer]

    # this, in effect, adds a hidden row at the bottom which takes
    # up any extra room

    grid rowconfigure $frame $count -weight 1

    pack $frame -side right -fill both -expand y
    update idletasks
    set maxwidth [max $maxwidth [winfo reqwidth $w(preferences)]]
    set maxheight [max $maxheight [winfo reqheight $w(preferences)]]
    pack forget $frame

    # Display
    set frame $w(preferences).fDisplay
    set row 0

    # Option fields
    # Note that the order of the list is used to determine
    # the layout. So, if you add something to the list pay
    # attention to how it affects things.
    #
    # an x means an empty column; a - means an empty row
    set col 0
    foreach key [list showln tagln showcbs tagcbs showmap colorcbs \
      showlineview tagtext ignoreblanks showinline1 x showinline2 x] {

        if {$key == "x"} {
            set col [expr {$col ? 0 : 1}]
            if {$col == 0} {
                incr row
            }
            continue
        }

        if {$key == "-"} {
            frame $frame.f${row} -bd 0 -height 4
            grid $frame.f${row} -row $row -column 0 -columnspan 2 -padx 20 \
              -pady 4 -sticky nsew
            set col 1 ;# will force next column to zero and incr row

        } else {

            checkbutton $frame.c${row}${col} -indicatoron true \
              -text "$pref($key)" -onvalue 1 -offvalue 0 -variable tmpopts($key)

            set tmpopts($key) $opts($key)

            grid $frame.c${row}$col -row $row -column $col -sticky w -padx 5
        }

        set col [expr {$col ? 0 : 1}]
        if {$col == 0} {
            incr row
        }
    }

    grid columnconfigure $frame 0 -weight 0
    grid columnconfigure $frame 1 -weight 0
    grid columnconfigure $frame 2 -weight 0
    grid columnconfigure $frame 3 -weight 0
    grid columnconfigure $frame 4 -weight 1

    # add validation to make only one of the showinline# options are set
    trace variable tmpopts(showinline1) w [list validate-inline showinline1]
    trace variable tmpopts(showinline2) w [list validate-inline showinline2]

    # this, in effect, adds a hidden row at the bottom which takes
    # up any extra room

    grid rowconfigure $frame $row -weight 1

    pack $frame -side right -fill both -expand y
    update idletasks
    set maxwidth [max $maxwidth [winfo reqwidth $w(preferences)]]
    set maxheight [max $maxheight [winfo reqheight $w(preferences)]]
    pack forget $frame

    customize-selectPage

    # compute a reasonable location for the window...
    centerWindow $w(preferences) [list $maxwidth $maxheight]

    wm deiconify $w(preferences)
}

proc validate {type name index op} {
    global tmpopts

    # if we fail the check, attempt to do something clever
    if {![string is $type $tmpopts($index)]} {
        bell

        switch -- $type {
        integer {
                regsub -all {[^0-9]} $tmpopts($index) {} tmpopts($index)
            }
        default {
                # this should never happen. If you use this routine,
                # make sure you add cases to handle all possible
                # values of $type used by this program.
                set tmpopts($index) ""
            }
        }
    }
}

proc validate-inline {option name index op} {
    global tmpopts

    if {$tmpopts($index)} {
        if {$index == "showinline1"} {
            set tmpopts(showinline2) 0
        } elseif {$index == "showinline2"} {
            set tmpopts(showinline1) 0
        }
    }
}

proc customize-selectPage {{frame {}}} {
    global g w

    if {$frame == ""} {
        set frame $g(prefPage)
    }

    pack forget $w(preferences).fGeneral
    pack forget $w(preferences).fAppearance
    pack forget $w(preferences).fDisplay
    pack forget $w(preferences).fBehavior
    pack $frame -side right -fill both -expand y
}

###############################################################################
# define the labels for the preferences. This is done outside of
# the customize proc since the labels are used in the help text.
###############################################################################
proc customize-initLabels {} {
    global pref

    set pref(diffcmd) {diff command}
    set pref(ignoreblanksopt) {Ignore blanks option}
    set pref(ignoreblanks) {Ignore blanks when diffing}
    set pref(textopt) {Text widget options}
    set pref(bytetag) {Tag options for characters in line view}
    set pref(difftag) {Tag options for diff regions}
    set pref(currtag) {Tag options for the current diff region}
    set pref(inlinetag) {Tag options for diff region inline differences}
    set pref(deltag) {Tag options for deleted diff region}
    set pref(instag) {Tag options for inserted diff region}
    set pref(chgtag) {Tag options for changed diff region}
    set pref(overlaptag) {Tag options for overlap diff region}
    set pref(geometry) {Text window size}
    set pref(tmpdir) {Directory for scratch files}
    set pref(editor) {Program for editing files}
    set pref(filetypes) {Choice of file suffixes for file dialogs}

    set pref(fancyButtons) {Windows-style toolbar buttons}
    set pref(showlineview) {Show current line comparison window}
    set pref(showinline1) {Show inline diffs (byte comparisons)}
    set pref(showinline2) {Show inline diffs (recursive matching algorithm)}
    set pref(showmap) {Show graphical map of diffs}
    set pref(showln) {Show line numbers}
    set pref(showcbs) {Show change bars}
    set pref(autocenter) {Automatically center current diff region}
    set pref(syncscroll) {Synchronize scrollbars}
    set pref(toolbarIcons) {Use icons instead of labels in the toolbar}

    set pref(colorcbs) {Color change bars to match the diff map}
    set pref(tagtext) {Highlight file contents}
    set pref(tagcbs) {Highlight change bars}
    set pref(tagln) {Highlight line numbers}
    set pref(tabstops) {Tab stops}

    set pref(autoselect) "Automatically select the nearest diff region while \
      scrolling"
}

###############################################################################
# Apply customization changes.
###############################################################################
proc apply {{remark 0}} {
    debug-info "apply ($remark)"
    global opts
    global tmpopts
    global w
    global pref
    global screenWidth
    global screenHeight
    global tk_version

    grid propagate $w(client) t
    if {! [file isdirectory $tmpopts(tmpdir)]} {
        do-error "Invalid temporary directory $tmpopts(tmpdir)"
    }

    if {[catch "
        $w(LeftText) configure $tmpopts(textopt)
        $w(RightText) configure $tmpopts(textopt)
        $w(BottomText) configure $tmpopts(textopt)
    "]} {
        do-error "Invalid text widget setting: \n\n'$tmpopts(textopt)'"
        eval "$w(LeftText)   configure $opts(textopt)"
        eval "$w(RightText)  configure $opts(textopt)"
        eval "$w(BottomText) configure $opts(textopt)"
        return
    }

    # the text options must be ok. Configure the other text widgets
    # similarly
    eval "$w(LeftCB)    configure $tmpopts(textopt)"
    eval "$w(LeftInfo)  configure $tmpopts(textopt)"
    eval "$w(RightCB)   configure $tmpopts(textopt)"
    eval "$w(RightInfo) configure $tmpopts(textopt)"

    set gridsize [wm grid .]
    set gridx [lindex $gridsize 2]
    set gridy [lindex $gridsize 3]
    #debug-info " wm grid is $gridx x $gridy"

    set maxunitsx [expr {$screenWidth / $gridx}]
    set maxunitsy [expr {$screenHeight / $gridy}]
    #debug-info "   max X is $maxunitsx units"
    #debug-info "   max Y is $maxunitsy units"
    set halfmax [expr {$maxunitsx / 2}]

    if {$tmpopts(geometry) == "" || [catch {scan $tmpopts(geometry) \
      "%dx%d" width height} result]} {
        do-error "invalid geometry setting: $tmpopts(geometry)"
        return
    }
    #debug-info " width $width  halfmax $halfmax"
    set maxw [expr {$halfmax - 18}]
    #debug-info " maxw $maxw"
    if {$width > $maxw} {
        set width $maxw
    }
    # re-center map
    if {$tk_version < 8.4} {
      grid columnconfigure $w(client) 0 -weight 1
      grid columnconfigure $w(client) 2 -weight 1
    } else {
      grid columnconfigure $w(client) 0 -weight 100 -uniform a
      grid columnconfigure $w(client) 2 -weight 100 -uniform a
    }

    if {[catch {$w(LeftText) configure -width $width -height $height} result]} {
        do-error "invalid geometry setting: $tmpopts(geometry)"
        return
    }
    $w(RightText) configure -width $width -height $height

    $w(LeftLabel) configure -width $width
    $w(RightLabel) configure -width $width

    grid forget $w(LeftLabel)
    grid forget $w(RightLabel)
    grid $w(LeftLabel) -row 0 -column 0 -sticky ew
    grid $w(RightLabel) -row 0 -column 2 -sticky ew

    foreach tag {difftag currtag inlinetag deltag instag chgtag overlaptag} {
        foreach win [list $w(LeftText) $w(LeftInfo) $w(LeftCB) $w(RightText) \
          $w(RightInfo) $w(RightCB)] {
            set tname [hltdiff_tag $tag]
            if {[catch "$win tag configure $tname $tmpopts($tag)"]} {
                do-error "Invalid settings for \"$pref($tag)\": \
                \n\n'$tmpopts($tag)' is not a valid option string"
                eval "$win tag configure $tname $opts($tag)"
                return
            }
        }
    }

    if {[catch "$w(BottomText) tag configure diff $tmpopts(bytetag)"]} {
        do-error "Invalid settings for \"$pref(bytetag)\": \
        \n\n'$tmpopts(bytetag)' is not a valid option string"
        eval "$w(BottomText) tag configure diff $opts(bytetag)"
        return
    }

    # tabstops require a little extra work. We need to figure out
    # the width of an "m" in the widget's font, then multiply that
    # by the tab stop width. For the bottom text widget the first tabstop
    # is adjusted by two to take into consideration the fact that we
    # add two bytes to each line (ie: "< " or "> ").
    set cwidth [font measure [$w(LeftText) cget -font] "m"]
    set tabstops [expr {$cwidth * $tmpopts(tabstops)}]
    $w(LeftText) configure -tabs $tabstops
    $w(RightText) configure -tabs $tabstops

    $w(BottomText) configure -tabs [list [expr {$tabstops +($cwidth * 2)}] \
      [expr {2*$tabstops +($cwidth * 2)}]]

    if {[info exists w(mergeText)] && [winfo exists $w(mergeText)]} {
        $w(mergeText) configure -tabs $tabstops
    }

    # set opts to the values from tmpopts
    foreach key {autocenter autoselect chgtag colorcbs currtag deltag diffcmd \
      difftag inlinetag editor fancyButtons filetypes geometry ignoreblanks \
      ignoreblanksopt instag overlaptag showcbs showlineview showln showmap \
      syncscroll tabstops tagcbs tagln tagtext textopt tmpdir toolbarIcons} {
        set opts($key) $tmpopts($key)
    }
    if {$opts(fancyButtons)} {
        set opts(relief) flat
    } else {
        set opts(relief) raised
    }

    # determine if we need to redo the inline diffs to avoid needless rediff
    if {$opts(showinline1) != $tmpopts(showinline1) || $opts(showinline2) != \
      $tmpopts(showinline2)} {
        set opts(showinline1) $tmpopts(showinline1)
        set opts(showinline2) $tmpopts(showinline2)
        recompute-diff
    }

    # reconfigure the toolbar buttons
    reconfigure-toolbar

    # remark all the diff regions, show (or hide) the line numbers,
    # change bars and diff map, and we are done
    if {$remark} {
        remark-diffs
    }

    do-show-linenumbers
    do-show-changebars
    do-show-map
    do-show-lineview
    do-show-ignoreblanks
    grid propagate $w(client) f
}

###############################################################################
# Save customization changes.
###############################################################################
proc save {} {
    debug-info "save ()"
    global g
    global tmpopts rcfile tcl_platform
    global pref

    if {[file exists $rcfile]} {
        file rename -force $rcfile "$rcfile~"
    }

    set fid [open $rcfile w]

    # put the tkdiff version in the file. It might be handy later
    puts $fid "# This file was generated by $g(name) $g(version)"
    puts $fid "# [clock format [clock seconds]]\n"
    puts $fid "set prefsFileVersion {$g(version)}\n"

    # now, put all of the preferences in the file
    foreach key [lsort [array names pref]] {
        regsub "\n" $pref($key) "\n# " comment
        puts $fid "# $comment"
        puts $fid "define $key {$tmpopts($key)}\n"
    }

    # ... and any custom code
    puts $fid "# custom code"
    puts $fid "# put any custom code you want to be executed in the"
    puts $fid "# following block. This code will be automatically executed"
    puts $fid "# after the GUI has been set up but before the diff is "
    puts $fid "# performed. Use this code to customize the interface if"
    puts $fid "# you so desire."
    puts $fid "#  "
    puts $fid "# Even though you can't (as of version 3.09) edit this "
    puts $fid "# code via the preferences dialog, it will be automatically"
    puts $fid "# saved and restored if you do a SAVE from that dialog."
    puts $fid ""
    puts $fid "# Unless you really know what you are doing, it is probably"
    puts $fid "# wise to leave this unmodified."
    puts $fid ""
    puts $fid "define customCode {\n[string trim $tmpopts(customCode) \n]\n}\n"

    close $fid

    if {$::tcl_platform(platform) == "windows"} {
        file attribute $rcfile -hidden 1
    }
}

###############################################################################
# Text has scrolled, update scrollbars and synchronize windows
###############################################################################
proc hscroll-sync {id args} {
    global g opts
    global w

    # If ignore_event is true, we've already taken care of scrolling.
    # We're only interested in the first event.
    if {$g(ignore_hevent,$id)} {
        return
    }

    # Scrollbar sizes
    set size1 [expr {[lindex [$w(LeftText) xview] 1] - [lindex \
      [$w(LeftText) xview] 0]}]
    set size2 [expr {[lindex [$w(RightText) xview] 1] - [lindex \
      [$w(RightText) xview] 0]}]

    if {$opts(syncscroll) || $id == 1} {
        set start [lindex $args 0]

        if {$id != 1} {
            set start [expr {$start * $size2 / $size1}]
        }
        $w(LeftHSB) set $start [expr {$start + $size1}]
        $w(LeftText) xview moveto $start
        set g(ignore_hevent,1) 1
    }
    if {$opts(syncscroll) || $id == 2} {
        set start [lindex $args 0]
        if {$id != 2} {
            set start [expr {$start * $size1 / $size2}]
        }
        $w(RightHSB) set $start [expr {$start + $size2}]
        $w(RightText) xview moveto $start
        set g(ignore_hevent,2) 1
    }

    # This forces all the event handlers for the view alterations
    # above to trigger, and we lock out the recursive (redundant)
    # events using ignore_event.
    update idletasks

    # Restore to normal
    set g(ignore_hevent,1) 0
    set g(ignore_hevent,2) 0
}

###############################################################################
# Text has scrolled, update scrollbars and synchronize windows
###############################################################################
proc vscroll-sync {windowlist id y0 y1} {
    global g opts
    global w

    if {$id == 1} {
        $w(LeftVSB) set $y0 $y1
    } else {
        $w(RightVSB) set $y0 $y1
    }

    # if syncing is disabled, we're done. This prevents a nasty
    # set of recursive calls
    if {[info exists g(disableSyncing)]} {
        return
    }

    # set the flag; this makes sure we only get called once
    set g(disableSyncing) 1

    # Keep same-side panes line-anchored, not fraction-anchored.
    if {$id == 1} {
        set anchorSide [$w(LeftText) index @0,0]
    } else {
        set anchorSide [$w(RightText) index @0,0]
    }
    foreach window $windowlist {
        $window yview $anchorSide
    }

    eval map-move-thumb $y0 $y1

    # Select nearest visible diff region, if the appropriate
    # options are set
    if {$opts(syncscroll) && $opts(autoselect) && $g(count) > 0} {
        set winhalf [expr {[winfo height $w(RightText)] / 2}]
        set result [find-diff [expr {int([$w(RightText) index @1,$winhalf])}]]
        set i [lindex $result 0]

        # have we found a diff other than the current diff?
        if {$i != $g(pos)} {
            # Also, make sure the diff is visible. If not, we won't
            # change the current diff region...
            set topline [$w(RightText) index @0,0]
            set bottomline [$w(RightText) index @0,10000]
            foreach {line s1 e1 s2 e2 type} $g(scrdiff,$i) { }
            if {$s1 >= $topline && $s1 <= $bottomline} {
                move $i 0 1
            }
        }
    }

    # if syncing is turned on, scroll other windows.
    # Annoyingly, sometimes the *Text windows won't scroll properly,
    # at least under windows. And I can't for the life of me figure
    # out why. Maybe a bug in tk?
    if {$opts(syncscroll)} {
        if {$id == 1} {
            set anchorCross [$w(LeftText) index @0,0]
            $w(RightText) yview $anchorCross
            $w(RightInfo) yview $anchorCross
            $w(RightCB) yview $anchorCross
            $w(RightVSB) set $y0 $y1

        } else {
            set anchorCross [$w(RightText) index @0,0]
            $w(LeftText) yview $anchorCross
            $w(LeftInfo) yview $anchorCross
            $w(LeftCB) yview $anchorCross
            $w(LeftVSB) set $y0 $y1
        }
    }

    # we apparently automatically process idle events after this
    # proc is called. Once that is done we'll unset our flag
    after idle {
        catch {unset g(disableSyncing)}
        catch {schedule-sync-line-heights}
    }
}

###############################################################################
# Make a miniature map of the diff regions
###############################################################################
proc create-map {name mapwidth mapheight} {
    global g
    global w
    global map
    global opts

    set map $name

    # Text widget always contains blank line at the end
    set lines [expr {double([$w(LeftText) index end]) - 2}]
    set factor [expr {$mapheight / $lines}]

    # We add some transparent stuff to make the map fill the canvas
    # in order to receive mouse events at the very bottom.
    $map blank
    $map put \#000 -to 0 $mapheight $mapwidth $mapheight

    # Line numbers start at 1, not at 0.
    for {set i 1} {$i <= $g(count)} {incr i} {
        #         scan $g(scrdiff,$i) "%s %d %d %d %d %s" line s1 e1 s2 e2 type
        foreach {line s1 e1 s2 e2 type} $g(scrdiff,$i) { }

        set y [expr {int(($s2 - 1) * $factor) + $g(mapborder)}]
        set size [expr {round(($e2 - $s2 + 1) * $factor)}]
        if {$size < 1} {
            set size 1
        }
        switch -- $type {
        "d" {
                set color $opts(mapdel)
            }
        "a" {
                set color $opts(mapins)
            }
        "c" {
                set color $opts(mapchg)
            }
        }
        if {[info exists g(overlap$i)]} {
            set color yellow
        }

        $map put $color -to 0 $y $mapwidth [expr {$y + $size}]

    }

    # let's draw a rectangle to simulate a scrollbar thumb. The size
    # isn't important since it will get resized when map-move-thumb
    # is called...
    $w(mapCanvas) create line 0 0 0 0 -width 1 -tags thumbUL -fill white
    $w(mapCanvas) create line 1 1 1 1 -width 1 -tags thumbLR -fill black
    $w(mapCanvas) raise thumb

    # now, move the thumb
    eval map-move-thumb [$w(LeftText) yview]

}

###############################################################################
# Resize map to fit window size
###############################################################################
proc map-resize {args} {
    global g opts
    global w

    set mapwidth [winfo width $w(map)]
    set g(mapborder) [expr {[$w(map) cget -borderwidth] + [$w(map) cget \
      -highlightthickness]}]
    set mapheight [expr {[winfo height $w(map)] - $g(mapborder) * 2}]

    # We'll get a couple of "resize" events, so don't draw a map
    # unless we've got the diffs and the map size has changed
    if {$g(count) == 0 || $mapheight == $g(mapheight)} {
        return
    }

    # If we don't have a map and don't want one, don't make one
    if {$g(mapheight) == 0 && $opts(showmap) == 0} {
        return
    }

    # This seems to happen on Windows!? _After_ the map is drawn the first time
    # another event triggers and [winfo height $w(map)] is then 0...
    if {$mapheight < 1} {
        return
    }

    set g(mapheight) $mapheight
    set g(mapwidth) $mapwidth
    create-map map $mapwidth $mapheight
}

###############################################################################
# scroll to diff region nearest to y
###############################################################################
proc map-scroll {y} {
    global g
    global w
    global opts

    set yview [expr {double($y) / double($g(mapheight))}]
    # Show text corresponding to map
    catch {$w(RightText) yview moveto $yview} result
    update idletasks

    # Select the diff region closest to the middle of the screen
    set winhalf [expr {[winfo height $w(RightText)] / 2}]
    set result [find-diff [expr {int([$w(RightText) index @1,$winhalf])}]]
    move [lindex $result 0] 0 0

    if {$opts(autocenter)} {
        center
    }

    if {$g(showmerge)} {
        merge-center
    }
}

###############################################################################
# Toggle showing the line comparison window
###############################################################################
proc do-show-lineview {{showLineview {}}} {
    global opts
    global w

    if {$showLineview != {}} {
        set opts(showlineview) $showLineview
    }

    if {$opts(showlineview)} {
        grid $w(BottomText) -row 3 -column 0 -sticky ew -columnspan 4
    } else {
        grid forget $w(BottomText)
    }
}

###############################################################################
# Toggle showing inline comparison
###############################################################################
proc do-show-inline1 {{showInline1 {}}} {
    global opts

    if {$showInline1 != {}} {
        puts "passed in value=$showInline1"
        set opts(showinline1) $showInline1
    }

    # mutually disjoint options
    if {$opts(showinline1)} {
        set opts(showinline2) 0
    }
    recompute-diff
}

proc do-show-inline2 {{showInline2 {}}} {
    global opts

    if {$showInline2 != {}} {
        set opts(showinline2) $showInline2
    }

    # mutually disjoint options
    if {$opts(showinline2)} {
        set opts(showinline1) 0
    }
    recompute-diff
}

###############################################################################
# Toggle showing map or not
###############################################################################
proc do-show-map {{showMap {}}} {
    global opts
    global w

    if {$showMap != {}} {
        set opts(showmap) $showMap
    }

    if {$opts(showmap)} {
        grid $w(map) -row 1 -column 1 -stick ns
    } else {
        grid forget $w(map)
    }
}

###############################################################################
# Find the diff nearest to $line.
# Returns "$i $newtop" where $i is the index of the diff region
# and $newtop is the new top line in the window to the right.
###############################################################################
proc find-diff {line} {
    global g
    global w

    set top $line
    set newtop [expr {$top - int([$w(LeftText) index end]) + \
      int([$w(RightText) index end])}]

    for {set low 1; set high $g(count); set i [expr {($low + $high) / 2}]} \
      {$i >= $low} {set i [expr {($low + $high) / 2}]} {

        foreach {line s1 e1 s2 e2 type} $g(scrdiff,$i) { }

        if {$s1 > $top} {
            set newtop [expr {$top - $s1 + $s2}]
            set high [expr {$i-1}]
        } else {
            set low [expr {$i+1}]
        }
    }

    # do some range checking...
    set i [max 1 [min $i $g(count)]]

    # If next diff is closer than the one found, use it instead
    if {$i > 0 && $i < $g(count)} {
        set nexts1 [lindex $g(scrdiff,[expr {$i + 1}]) 1]
        set e1 [lindex $g(scrdiff,$i) 2]
        if {$nexts1 - $top < $top - $e1} {
            incr i
        }
    }

    return [list $i $newtop]
}

###############################################################################
# Calculate number of lines in diff region
# pos            Diff number
# version   1 or 2, left or right window version
# screen    1 for screen size, 0 for original diff size
###############################################################################
proc diff-size {pos version {screen 0}} {
    global g

    if {$screen} {
        set diff scrdiff
    } else {
        set diff pdiff
    }

    foreach {thisdiff s(1) e(1) s(2) e(2) type} $g($diff,$pos) { }

    switch -- $version {
    1 {
            set lines [expr {$e(1) - $s(1) + 1}]
            if {$type == "a"} {
                incr lines -1
            }
        }
    2 {
            set lines [expr {$e(2) - $s(2) + 1}]
            if {$type == "d"} {
                incr lines -1
            }
        }
    12 -
    21 {
            set lines [expr {$e(1) - $s(1) + $e(2) - $s(2) + 1}]
        }
    }
    return $lines
}

###############################################################################
# Toggle showing merge preview or not
###############################################################################
proc do-show-merge {{showMerge ""}} {
    #debug-info "do-show-merge ($showMerge)"
    global g
    global w

    if {$showMerge != ""} {
        set g(showmerge) $showMerge
    }

    if {$g(showmerge)} {
        watch-cursor
        if {! [info exists w(mergeText)]} {
            merge-read-file
            merge-add-marks
        }
        wm deiconify .merge
        layout-merge-windows
        focus -force $w(mergeText)
        merge-center
        merge-rendered-refresh
        if {[merge-is-hlt-mode]} {
            if {![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {
                merge-rendered-create-window
            }
            merge-rendered-refresh
            wm deiconify $w(mergeRendered)
        }
    } else {
        wm withdraw $w(merge)
        catch {wm withdraw $w(mergeRendered)}
    }
    #debug-info "  ...restore-cursor from do-show-merge"
    restore-cursor
}

proc layout-merge-windows {} {
    global w

    if {![info exists w(merge)] || ![winfo exists $w(merge)]} {
        return
    }

    catch {wm state $w(merge) normal}
    update idletasks

    set x [winfo rootx .]
    set y [expr {[winfo rooty .] + [winfo height .]}]
    catch {wm geometry $w(merge) "+${x}+${y}"}
    catch {raise $w(merge)}
}

proc merge-bring-preview-front {} {
    global g w

    set g(showmerge) 1
    if {! [info exists w(mergeText)] || ! [winfo exists $w(mergeText)]} {
        merge-read-file
        merge-add-marks
    }
    if {[info exists w(merge)] && [winfo exists $w(merge)]} {
        wm deiconify $w(merge)
        raise $w(merge)
    } elseif {[winfo exists .merge]} {
        wm deiconify .merge
        raise .merge
    }
    if {[merge-is-hlt-mode]} {
        if {![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {
            merge-rendered-create-window
        }
        catch {wm deiconify $w(mergeRendered)}
        catch {raise $w(mergeRendered)}
    }
}

proc merge-is-hlt-mode {} {
    global finfo
    if {![info exists finfo(pth,1)] || ![info exists finfo(pth,2)]} {
        return 0
    }
    return [expr {[hlt:is_file $finfo(pth,1)] || [hlt:is_file $finfo(pth,2)]}]
}

# Review input snapshots are byte/identity authorities, not cached mtimes.
# They are populated before comparison; reads for merge choices come from
# these snapshots, while every choice/write rechecks living disk revisions.
proc hlt:reviewPaths {} {
    global g finfo
    set paths [dict create left $finfo(pth,1) right $finfo(pth,2)]
    if {[info exists g(ancfileset)] && $g(ancfileset)} {dict set paths ancestor $g(ancfile)}
    return $paths
}

proc hlt:beginReview {} {
    global g
    set g(hltReviewReady) 0
    set g(diffReviewReady) 0
    set g(hltReviewInputs) {}
    set g(hltReviewTargets) {}
    set g(hltReviewTargetError) ""
    set g(hltReviewWarnings) {}
    set g(hltReviewSideRendered) {}
    set g(hltReviewPadding) {}
    set g(hltReviewEffective) {}
    set limit $::spectral_tk_source_guard::MAX_HLT_BYTES
    foreach {role path} [hlt:reviewPaths] {
        set snap [::spectral_tk_source_guard::rawSnapshot $path 0 $limit]
        set raw [::spectral_tk_source_guard::decode [dict get $snap bytes]]
        dict set snap raw $raw
        dict set snap logical [::spectral_tk_source_guard::logical $raw]
        set revision [hlt:revisionContext $path]
        dict set snap revisionContext $revision
        if {$revision ne "" && [hlt:is_file $path]} {
            dict set snap historicalPathTokens [hlt:historicalPathTokens [dict get $snap logical]]
        } else {
            dict set snap historicalPathTokens {}
        }
        dict set snap documentMetadata [hlt:captureMetadata $path [dict get $snap logical]]
        dict set g(hltReviewInputs) $role $snap
    }
    set g(hltDocumentMetadata) [hlt:metadataReviewPlan $g(hltReviewInputs)]
    set g(hltMetadataChoice) [dict get $g(hltDocumentMetadata) defaultChoice]
    set g(hltMetadataExplicit) 0
    set g(hltMetadataManual) {}
    hlt:metadataStatus
    # A preselected output (CLI or New Diff) is bound before reviewing.
    # Invalid output should not prevent inspecting inputs, but Save refuses.
    if {[info exists g(mergefileset)] && $g(mergefileset)} {
        if {[catch {hlt:bindMergeTarget $g(mergefile)} msg]} {set g(hltReviewTargetError) $msg}
    }
}

proc hlt:verifyReviewInputs {{requireReady 1}} {
    global g
    if {![info exists g(hltReviewInputs)] || ($requireReady && (![info exists g(hltReviewReady)] || !$g(hltReviewReady)))} {
        error "No verified comparison revision; recompute the comparison before writing."
    }
    if {$requireReady && [info exists g(hltReviewWarnings)] && [llength $g(hltReviewWarnings)]} {
        error "A comparison input did not render verifiably; review raw evidence and recompute after correction."
    }
    if {$requireReady} {hlt:verifyMetadataEvidence}
    if {$requireReady && [hlt:historicalReviewBlocked]} {
        error "Historical HLT references are unresolved. Keep the raw revision; no merge or side write is authorized."
    }
    set paths [hlt:reviewPaths]
    if {[lsort [dict keys $paths]] ne [lsort [dict keys $g(hltReviewInputs)]]} {
        error "The comparison input set changed; recompute the comparison."
    }
    set limit $::spectral_tk_source_guard::MAX_HLT_BYTES
    foreach {role path} $paths {
        set expected [dict get $g(hltReviewInputs) $role]
        if {[dict get $expected revisionContext] ne [hlt:revisionContext $path]} {
            error "The $role historical provenance changed; recompute the comparison."
        }
        set now [::spectral_tk_source_guard::rawSnapshot $path 0 $limit]
        if {![::spectral_tk_source_guard::same $expected $now]} {
            error "The $role comparison input changed outside Spectral. Keep this draft and recompute the comparison before writing."
        }
    }
    return 1
}

proc hlt:reviewSnapshot {path} {
    global g
    set normal [file normalize $path]
    if {[info exists g(hltReviewInputs)]} {
        dict for {role snap} $g(hltReviewInputs) {
            if {[dict get $snap path] eq $normal} {return $snap}
        }
    }
    error "No captured revision for this comparison input."
}
proc hlt:readReviewInput {path} {
    return [dict get [hlt:reviewSnapshot $path] logical]
}
proc hlt:reviewTempInput {path {logical 0}} {
    set snap [hlt:reviewSnapshot $path]
    set bytes [dict get $snap bytes]
    if {$logical} {
        set bytes [encoding convertto utf-8 [dict get $snap logical]]
    }
    return [hlt:materializeReviewBytes hltinput $bytes]
}
# Temp projections are individually captured and verified too. Use
# the existing owned exclusive tmpfile allocation and guarded
# byte replacement, never reopen a mutable symlink for truncation.
proc hlt:materializeReviewBytes {label bytes} {
    global g
    set limit 134217728
    set temp [tmpfile $label]
    set empty [::spectral_tk_source_guard::rawSnapshot $temp 0 $limit]
    if {[dict get $empty bytes] ne ""} {error "Review temporary file was not empty."}
    lassign [::spectral_tk_source_guard::replaceRaw $empty $bytes $limit] outcome result
    if {[dict get $result bytes] ne $bytes} {error "Effective review file did not verify."}
    dict set g(hltReviewEffective) [dict get $result path] $result
    return $temp
}
proc hlt:verifyEffectiveInputs {} {
    global g
    if {![info exists g(hltReviewEffective)]} {error "No captured comparison operands."}
    dict for {path expected} $g(hltReviewEffective) {
        if {![::spectral_tk_source_guard::same $expected [::spectral_tk_source_guard::rawSnapshot $path 0 134217728]]} {
            error "An effective comparison input changed during review. Recompute."
        }
    }
    return 1
}

# Alignment is a display artefact, not material source. The exact
# expected count is created by this review's actual add-lines calls.
# Reject changed/deleted/non-LF alignment rather than guess intent.
proc hlt:paddingCount {widget} {
    global g
    if {[info exists g(hltReviewPadding)] && [dict exists $g(hltReviewPadding) $widget]} {
        return [dict get $g(hltReviewPadding) $widget]
    }
    return 0
}
proc hlt:paddingRanges {widget} {
    set expected [hlt:paddingCount $widget]
    if {!$expected} {return {}}
    set ranges [$widget tag ranges hltdiff_padding]
    if {[llength $ranges]%2} {error "Invalid alignment tag ranges."}
    set total 0
    set prev 1.0
    foreach {a b} $ranges {
        if {[$widget compare $a < $prev] || ![$widget compare $a < $b] ||
            [$widget compare $b > end-1c]} {
            error "Alignment padding is no longer verifiable; keep your draft and recompute."
        }
        set pad [$widget get $a $b]
        if {$pad eq "" || [string trim $pad "\n"] ne ""} {
            error "An alignment placeholder was edited. Keep your draft; edit actual source lines or use a separate editor."
        }
        incr total [string length $pad]
        set prev $b
    }
    if {$total!=$expected} {
        error "Alignment placeholders changed. Keep your draft and recompute before saving."
    }
    return $ranges
}
proc hlt:plainSideProjection {widget} {
    set ranges [hlt:paddingRanges $widget]
    set out ""
    set cursor 1.0
    foreach {a b} $ranges {
        append out [$widget get $cursor $a]
        set cursor $b
    }
    append out [$widget get $cursor end-1c]
    return $out
}
proc hlt:sealReview {} {
    global g w hlt_unverified_render
    hlt:verifyReviewInputs 0
    hlt:verifyEffectiveInputs
    hlt:verifyMetadataEvidence
    if {[hlt:historicalReviewBlocked]} {error "Historical HLT references remain unresolved; no verified review."}
    set g(hltReviewSideRendered) {}
    foreach {role side} {left LeftText right RightText} {
        set snap [dict get $g(hltReviewInputs) $role]
        set path [dict get $snap path]
        if {![info exists w($side)] || ![winfo exists $w($side)] || [info exists hlt_unverified_render($w($side))]} continue
        if {[hlt:is_file $path]} {
            if {[catch {hlt:paddingRanges $w($side);set rendered [hlt:renderedSerialization $w($side) $path]}]} continue
        } else {
            if {[catch {set rendered [hlt:plainSideProjection $w($side)]}]} continue
            if {$rendered ne [dict get $snap logical]} continue
        }
        dict set g(hltReviewSideRendered) $role $rendered
    }
    set g(hltReviewReady) 1
    set g(diffReviewReady) 1
}

proc hlt:bindMergeTarget {target} {
    global g
    if {[merge-is-hlt-mode] != [hlt:is_file $target]} {
        if {[merge-is-hlt-mode]} {error "HLT merge output must use a distinct .hlt filename, never compiler-visible plain source."}
        error "Plain merge output must use a distinct ordinary filename, not .hlt."
    }
    set limit $::spectral_tk_source_guard::MAX_HLT_BYTES
    # Inspect the supplied path before any normalization, refusing links.
    set snap [::spectral_tk_source_guard::rawSnapshot $target 1 $limit]
    set path [dict get $snap path]
    dict for {role input} $g(hltReviewInputs) {
        if {$path eq [dict get $input path] ||
            ([dict get $snap exists] && [lrange [dict get $snap identity] 0 1] eq [lrange [dict get $input identity] 0 1])} {
            error "Merge output aliases a reviewed input. Choose a distinct output file."
        }
    }
    if {[dict exists $g(hltReviewTargets) $path]} {
        set expected [dict get $g(hltReviewTargets) $path]
        if {![::spectral_tk_source_guard::same $expected $snap]} {
            error "The selected merge output changed outside Spectral. Choose a different output or recompute the comparison."
        }
    } else {
        dict set g(hltReviewTargets) $path $snap
    }
    set g(hltReviewTargetError) ""
    return $path
}

proc hlt:verifySideDrafts {} {
    global g w
    foreach {role side} {left LeftText right RightText} {
        if {![info exists w($side)] || ![winfo exists $w($side)]} continue
        if {![info exists g(hltReviewInputs)] || ![dict exists $g(hltReviewSideRendered) $role]} {
            error "The $role side has no verified rendered review baseline."
        }
        set path [dict get $g(hltReviewInputs) $role path]
        if {[hlt:sideData $role $w($side) $path] ne [dict get $g(hltReviewSideRendered) $role]} {
            error "The $role review side has unsaved edits. Save that side explicitly and recompute before merging."
        }
    }
    return 1
}
proc hlt:verifyMergePrecommit {target raw} {
    global g w
    hlt:verifyReviewInputs
    hlt:verifySideDrafts
    if {[file normalize $g(mergefile)] ne $target || [$w(mergeText) get 1.0 end-1c] ne $raw} {
        error "Merge draft or output selection changed during preparation. No write."
    }
    if {[merge-is-hlt-mode]} {
        hlt:metadataRequireResolution
        lassign [merge-rendered-live] state live
        if {$state eq "dirty"} {error "Rendered draft changed during save. No write."}
    }
}

proc hlt:commitMerge {raw} {
    global g finfo
    hlt:verifyReviewInputs
    hlt:verifySideDrafts
    hlt:metadataRequireResolution
    if {![hlt:is_file $g(mergefile)]} {error "HLT merge requires a distinct .hlt output, not plain source."}
    if {[info exists g(hltReviewTargetError)] && $g(hltReviewTargetError) ne ""} {error $g(hltReviewTargetError)}
    set target [file normalize $g(mergefile)]
    if {![dict exists $g(hltReviewTargets) $target]} {
        error "Select and bind a distinct .hlt output using Save before writing."
    }
    set expected [dict get $g(hltReviewTargets) $target]
    # Revalidate caller's final component as well as normalized target.
    if {![::spectral_tk_source_guard::same $expected [::spectral_tk_source_guard::rawSnapshot $g(mergefile) 1 $::spectral_tk_source_guard::MAX_HLT_BYTES]]} {
        error "Merge output changed outside Spectral; original output left unchanged."
    }
    set candidate [hlt:rebaseStream $raw $finfo(pth,1) $target]
    set bytes [encoding convertto utf-8 $candidate]
    if {[::spectral_tk_source_guard::decode $bytes] ne $candidate} {error "Output UTF-8 did not verify."}
    try {
        lassign [::spectral_tk_source_guard::replaceRaw $expected $bytes $::spectral_tk_source_guard::MAX_HLT_BYTES             [list hlt:verifyMergePrecommit $target $raw]] outcome result
        dict set g(hltReviewTargets) $target $result
        return $outcome
    } trap {SPECTRAL SAVE_UNCONFIRMED} {msg opts} {
        set g(hltReviewReady) 0
        return -options $opts $msg
    }
}

proc hlt:sideData {role widget path} {
    global g hlt_unverified_render
    if {[info exists hlt_unverified_render($widget)] || ![dict exists $g(hltReviewSideRendered) $role]} {
        error "This side has no verified rendered baseline; keep its original and recompute."
    }
    if {[hlt:is_file $path]} {
        hlt:paddingRanges $widget
        set data [hlt:renderedSerialization $widget $path]
        if {[hlt:paddingCount $widget] && $data ne [dict get $g(hltReviewSideRendered) $role]} {
            error "Edited HLT side contains visual alignment placeholders. Save a reviewed merge or edit the original in the rich editor; no padded HLT write."
        }
        lassign [hlt:validate_span_structure $data] ok msg
        if {!$ok} {error "Invalid HLT span structure: $msg"}
        lassign [hlt:validate_style_consistency $data] ok msg
        if {!$ok} {error $msg}
        return $data
    }
    return [hlt:plainSideProjection $widget]
}
proc hlt:verifySidePrecommit {role fileno widget path intended} {
    global finfo
    hlt:verifyReviewInputs
    if {$finfo(tmp,$fileno) || [file normalize $finfo(pth,$fileno)] ne $path ||
        [hlt:sideData $role $widget $path] ne $intended} {
        error "Side path or live edits changed during preparation; no write."
    }
}
proc hlt:commitSide {role fileno widget} {
    global g finfo
    hlt:verifyReviewInputs
    if {$finfo(tmp,$fileno)} {error "Temporary comparison sides cannot be saved in place."}
    set expected [dict get $g(hltReviewInputs) $role]
    set path [dict get $expected path]
    if {[file normalize $finfo(pth,$fileno)] ne $path} {error "Side path changed."}
    set data [hlt:sideData $role $widget $path]
    if {$data eq [dict get $g(hltReviewSideRendered) $role]} {
        # The native serializer may normalize old P styles, metadata and EOL.
        # Unchanged rendered state must return exact input bytes, not that
        # serializer's output.
        set bytes [dict get $expected bytes]
    } elseif {[hlt:is_file $path]} {
        set candidate [hlt:reconcileRenderedMetadata [dict get $expected logical] [dict get $g(hltReviewSideRendered) $role] $data]
        set bytes [encoding convertto utf-8 $candidate]
        if {[::spectral_tk_source_guard::decode $bytes] ne $candidate} {error "HLT candidate UTF-8 did not verify."}
    } else {
        # Mixed comparison plain source uses the ordinary exact-EOL planner.
        set bytes [::spectral_tk_source_guard::planBytes $expected $data]
    }
    try {
        lassign [::spectral_tk_source_guard::replaceRaw $expected $bytes $::spectral_tk_source_guard::MAX_HLT_BYTES             [list hlt:verifySidePrecommit $role $fileno $widget $path $data]] outcome result
        if {$outcome ne "already-current"} {
            # Selected diff chunks now belong to a different source version.
            # No silently adjusted stale choices. A fresh comparison is needed.
            set g(hltReviewReady) 0
            set g(diffReviewReady) 0
            dict set g(hltReviewSideRendered) $role $data
        }
        return $outcome
    } trap {SPECTRAL SAVE_UNCONFIRMED} {msg opts} {
        set g(hltReviewReady) 0
        set g(diffReviewReady) 0
        return -options $opts $msg
    }
}

proc merge-rendered-create-window {} {
    # Rendered merge pane is embedded inside .merge.
    global w
    if {[info exists w(merge)] && [winfo exists $w(merge)]} {
        set w(mergeRendered) $w(merge)
    }
}

# Raw and rendered drafts are independent until explicitly synchronized.
# Compare the live semantic serialization, not just Tk's modified flag:
# tag/attachment changes may not set the text modified flag.
proc merge-rendered-live {} {
    global w g finfo
    if {![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {
        return [list absent ""]
    }
    if {![info exists g(mergeRenderedMode)]} {return [list absent ""]}
    if {$g(mergeRenderedMode) eq "fallback"} {return [list fallback ""]}
    if {![info exists g(mergeRenderedSnapshot)]} {error "Rendered merge has no verified baseline."}
    set live [hlt:renderedSerialization $w(mergeRenderedText) $finfo(pth,1)]
    return [list [expr {$live eq $g(mergeRenderedSnapshot) ? "clean" : "dirty"}] $live]
}

proc merge-rendered-can-replace {} {
    if {[catch {lassign [merge-rendered-live] state live} msg]} {
        do-error "Cannot verify the rendered draft: $msg"
        return 0
    }
    if {$state eq "dirty"} {
        do-error "Rendered merge contains unsynchronized edits. Use <-- to sync them to raw before continuing."
        return 0
    }
    return 1
}

proc merge-confirm-raw-replace {reason} {
    global w g
    if {![info exists w(mergeText)] || ![winfo exists $w(mergeText)] ||
        ![info exists g(mergeRawAutomatic)]} {return 1}
    set raw [$w(mergeText) get 1.0 end-1c]
    if {$raw eq $g(mergeRawAutomatic)} {return 1}
    set decision [tk_messageBox -type yesno -icon warning -default no -title "Replace reviewed raw merge?" -message "$reason will replace your manually edited or synchronized raw merge. Save a copy first if you want to keep it. Continue?"]
    if {$decision ne "yes"} {return 0}
    if {![winfo exists $w(mergeText)] || [$w(mergeText) get 1.0 end-1c] ne $raw} {
        do-error "The raw draft changed during confirmation. Keep it and choose again."
        return 0
    }
    return 1
}

proc merge-confirm-abandon {action} {
    global g w
    if {![info exists w(mergeText)] || ![winfo exists $w(mergeText)]} {return 1}
    set raw [$w(mergeText) get 1.0 end-1c]
    set touched [expr {([info exists g(mergeRawAutomatic)] && $raw ne $g(mergeRawAutomatic)) ||
        ([info exists g(mergeChoiceTouched)] && $g(mergeChoiceTouched))}]
    set unsaved [expr {$touched && (![info exists g(mergeRawSaved)] || $raw ne $g(mergeRawSaved))}]
    if {![merge-is-hlt-mode] && $touched && !$unsaved} {
        # A logical draft can compare equal despite a different
        # choice of physical separators. Never infer saved bytes.
        if {![info exists g(mergePlainSavedBytes)] ||
            [catch {set candidate [::spectral_tk_source_guard::planBytes $g(mergePlainAutomatic) $raw]}] ||
            $candidate ne $g(mergePlainSavedBytes)} {set unsaved 1}
    }
    if {[merge-is-hlt-mode] && ([catch {lassign [merge-rendered-live] state live}] || $state eq "dirty")} {set unsaved 1}
    if {[info exists g(hltReviewInputs)] && [catch {hlt:verifySideDrafts}]} {set unsaved 1}
    if {!$unsaved} {return 1}
    return [expr {[tk_messageBox -type yesno -icon warning -default no -title "Discard unsaved merge edits?" -message "The merge contains unsaved choices, raw edits, or unsynchronized rendered edits. $action without keeping them?"] eq "yes"}]
}

proc merge-confirm-exit {} {return [merge-confirm-abandon "Exit"]}

proc merge-rendered-refresh {{explicitReplace 0}} {
    global w finfo g hlt_unverified_render
    if {![merge-is-hlt-mode]} {return 1}
    if {![info exists w(mergeText)] || ![winfo exists $w(mergeText)] ||
        ![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {return 1}
    if {!$explicitReplace && ![merge-rendered-can-replace]} {return 0}
    set raw [$w(mergeText) get 1.0 end-1c]
    if {!$explicitReplace && [info exists g(mergeRenderedRaw)] && $raw eq $g(mergeRenderedRaw)} {return 1}
    set rt $w(mergeRenderedText)
    $rt configure -state normal
    $rt delete 1.0 end
    set hlt_unverified_render($rt) 1
    set g(mergeRenderedRaw) $raw
    set g(mergeRenderedMode) fallback
    unset -nocomplain g(mergeRenderedSnapshot)
    if {[catch {
        hlt:resetRenderedStyles $rt
        if {[hlt:historicalReviewBlocked]} {error "Historical HLT references are unresolved. Raw evidence only; no attachment was loaded."}
        lassign [hlt:validate_span_structure $raw 1] span_ok span_msg
        if {!$span_ok} {error "invalid merge span structure: $span_msg"}
        lassign [hlt:validate_style_consistency $raw] style_ok style_msg
        if {!$style_ok} {error $style_msg}
        hlt:restore $rt $raw loadingFromFile $finfo(pth,1)
        set g(mergeRenderedSnapshot) [hlt:renderedSerialization $rt $finfo(pth,1)]
        set g(mergeRenderedMode) verified
    } emsg]} {
        set hlt_unverified_render($rt) 1
        $rt delete 1.0 end
        $rt insert 1.0 "Rendered preview unavailable for current raw merge.\n\n$emsg\n\nRaw merge content:\n$raw"
        $rt configure -state disabled
    }
    return 1
}

proc merge-rendered-plain {} {
    return [dict get [plain:buildMerge] logical]
}

proc merge-show-rendered {} {
    global w

    if {![merge-is-hlt-mode]} {
        do-error "Rendered merge preview is available only when at least one input is an .hlt file."
        return
    }
    if {![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {
        merge-rendered-create-window
    }
    merge-rendered-refresh
    wm deiconify $w(mergeRendered)
    focus -force $w(mergeRenderedText)
}

proc merge-sync-rendered-to-raw {} {
    global w finfo g
    if {![merge-is-hlt-mode]} {return 0}
    if {![info exists w(mergeText)] || ![winfo exists $w(mergeText)]} {return 0}
    if {[catch {
        lassign [merge-rendered-live] state live
        if {$state ni {clean dirty}} {error "No verified rendered draft to synchronize."}
        if {$state eq "clean"} {return 1}
        set raw [$w(mergeText) get 1.0 end-1c]
        set beforeRaw $g(mergeRenderedRaw)
        set beforeNative $g(mergeRenderedSnapshot)
        if {![info exists g(mergeRenderedRaw)] || $raw ne $g(mergeRenderedRaw)} {
            if {[tk_messageBox -type yesno -icon warning -default no -title "Replace raw draft?" -message "Both panes have edits. Syncing rendered to raw will replace the raw edits. Copy them elsewhere first if you want to keep them. Continue?"] ne "yes"} {return 0}
        }
        lassign [merge-rendered-live] currentState currentNative
        if {[$w(mergeText) get 1.0 end-1c] ne $raw || $currentState ne "dirty" ||
            $currentNative ne $live || $g(mergeRenderedRaw) ne $beforeRaw || $g(mergeRenderedSnapshot) ne $beforeNative} {
            error "The raw or rendered draft changed during confirmation; no replacement."
        }
        set candidate [hlt:reconcileRenderedMetadata $beforeRaw $beforeNative $live]
        lassign [hlt:validate_span_structure $candidate] ok msg
        if {!$ok} {error $msg}
        lassign [hlt:validate_style_consistency $candidate] ok msg
        if {!$ok} {error $msg}
        $w(mergeText) configure -state normal
        $w(mergeText) delete 1.0 end
        $w(mergeText) insert 1.0 $candidate
        set g(mergeRenderedRaw) $candidate
        set g(mergeRenderedSnapshot) $live
    } emsg options]} {
        if {[dict get $options -code] == 0} {return $emsg}
        do-error "Cannot sync rendered -> raw:\n\n$emsg"
        return 0
    }
    return 1
}

proc merge-sync-raw-to-rendered {} {
    global g w
    if {[catch {lassign [merge-rendered-live] state live} msg]} {
        do-error "Cannot verify the rendered draft: $msg"
        return 0
    }
    if {$state eq "dirty"} {
        set raw [$w(mergeText) get 1.0 end-1c]
        set beforeNative $g(mergeRenderedSnapshot)
        if {[tk_messageBox -type yesno -icon warning -default no -title "Replace rendered draft?" -message "Syncing raw to rendered will discard current unsynchronized rendered edits. Continue?"] ne "yes"} {return 0}
        if {[catch {
            lassign [merge-rendered-live] currentState currentLive
            if {$currentState ne "dirty" || $currentLive ne $live || $g(mergeRenderedSnapshot) ne $beforeNative ||
                [$w(mergeText) get 1.0 end-1c] ne $raw} {error "Draft changed during confirmation; no replacement."}
        } msg]} {do-error $msg;return 0}
        return [merge-rendered-refresh 1]
    }
    return [merge-rendered-refresh]
}

proc hlt:window_tokens_from_widget {btn {saveTarget ""}} {
    hlt:atomToken window $btn $saveTarget
}
proc hlt:segment_plain {widget start end} {
    set out ""
    foreach {key value index} [$widget dump -text -window -image $start $end] {
        switch -- $key {
            text {append out $value}
            window - image {
                set pair [hlt:atomToken $key $value]
                append out [hlt:placeholder [lindex $pair 0] [lindex $pair 1] [hlt:atomOrigin $value]]
            }
        }
    }
    return $out
}
proc hlt:segment_hlt {widget start end {saveTarget ""}} {
    set out {}
    foreach {key value index} [$widget dump -text -window -image $start $end] {
        switch -- $key {
            text {lappend out T $value}
            window - image {lappend out {*}[hlt:atomToken $key $value $saveTarget]}
        }
    }
    return $out
}

proc merge-chunk-text {side startLine numLines} {
    global w finfo

    if {$numLines <= 0} {
        return ""
    }
    if {[merge-is-hlt-mode]} {
        if {$side == 1} {
            set src $finfo(pth,1)
        } else {
            set src $finfo(pth,2)
        }
        return [hlt:file_line_chunk $src $startLine $numLines $finfo(pth,1)]
    }
    set src $finfo(pth,$side)
    return [::spectral_tk_source_guard::logical [plain:chunk [plain:records [dict get [hlt:reviewSnapshot $src] raw]] $startLine $numLines]]
}

proc merge-text-linecount {text} {
    if {$text eq ""} {
        return 0
    }
    set n [regexp -all {\n} $text]
    if {[string index $text end] ne "\n"} {
        incr n
    }
    return $n
}

proc merge-choice-linecount {pos version} {
    global g
    if {![merge-is-hlt-mode]} {
        return [diff-size $pos $version]
    }
    foreach {thisdiff s1 e1 s2 e2 type} $g(pdiff,$pos) { }
    switch -- $version {
    1 {
            set n1 [diff-size $pos 1]
            set txt [merge-chunk-text 1 $s1 $n1]
            return [merge-text-linecount $txt]
        }
    2 {
            set n2 [diff-size $pos 2]
            set txt [merge-chunk-text 2 $s2 $n2]
            return [merge-text-linecount $txt]
        }
    12 {
            set n1 [diff-size $pos 1]
            set n2 [diff-size $pos 2]
            set txt "[merge-chunk-text 1 $s1 $n1] [merge-chunk-text 2 $s2 $n2]"
            return [merge-text-linecount $txt]
        }
    21 {
            set n1 [diff-size $pos 1]
            set n2 [diff-size $pos 2]
            set txt "[merge-chunk-text 2 $s2 $n2] [merge-chunk-text 1 $s1 $n1]"
            return [merge-text-linecount $txt]
        }
    }
    return 0
}

proc merge-choice-value {pos} {
    global g
    if {[info exists g(merge$pos)]} {
        return $g(merge$pos)
    }
    return 1
}

proc merge-rendered-line-range {targetPos} {
    global g
    if {!$g(count) || $targetPos < 1 || $targetPos > $g(count)} {
        return [list 1 0]
    }

    set cursor 1
    set outLine 1
    for {set i 1} {$i <= $g(count)} {incr i} {
        foreach {thisdiff s1 e1 s2 e2 type} $g(pdiff,$i) { }

        if {$type eq "a"} {
            set beforeCount [expr {$s1 - $cursor + 1}]
        } else {
            set beforeCount [expr {$s1 - $cursor}]
        }
        if {$beforeCount < 0} {
            set beforeCount 0
        }
        set outLine [expr {$outLine + $beforeCount}]

        set choice [merge-choice-value $i]
        set chunkLines [merge-choice-linecount $i $choice]
        if {$chunkLines < 0} {
            set chunkLines 0
        }
        set startLine $outLine
        set endLine [expr {$outLine + $chunkLines - 1}]

        if {$i == $targetPos} {
            return [list $startLine $endLine]
        }

        set outLine [expr {$outLine + $chunkLines}]
        set leftCount [diff-size $i 1]
        if {$leftCount > 0} {
            set cursor [expr {$cursor + $leftCount}]
        }
    }
    return [list 1 0]
}

proc merge-highlight-rendered-choice {pos} {
    global w
    if {![merge-is-hlt-mode]} {
        return
    }
    if {![info exists w(mergeRenderedText)] || ![winfo exists $w(mergeRenderedText)]} {
        return
    }

    set rt $w(mergeRenderedText)
    set flashTag hltdiff_mergechoiceflash
    catch {$rt tag remove $flashTag 1.0 end}

    lassign [merge-rendered-line-range $pos] startLine endLine
    if {$endLine < $startLine} {
        return
    }

    if {$startLine < 1} {
        set startLine 1
    }
    set maxLine [expr {int([$rt index "end-1c"])}]
    if {$maxLine < 1} {
        return
    }
    if {$endLine > $maxLine} {
        set endLine $maxLine
    }
    if {$endLine < $startLine} {
        return
    }

    $rt tag add $flashTag "$startLine.0" "[expr {$endLine + 1}].0"
    $rt tag raise $flashTag
    $rt see "$startLine.0"
}

proc hlt:file_line_count {fname} {
    set cont [hlt:readReviewInput $fname]
    if {$cont eq ""} {
        return 0
    }
    if {[hlt:is_file $fname]} {
        if {![catch {
            set save [concat $cont]
            set proj [hlt:to_plain_for_diff $save $fname]
            set lines [split $proj "\n"]
        }]} {
            set n [llength $lines]
            if {$n > 0 && [lindex $lines end] eq ""} {
                incr n -1
            }
            return $n
        }
    }
    set lines [split $cont "\n"]
    set n [llength $lines]
    if {$n > 0 && [lindex $lines end] eq ""} {
        incr n -1
    }
    return $n
}

proc merge-build-hlt-stream {} {
    global g finfo

    hlt:verifyReviewInputs
    hlt:verifySideDrafts
    set left $finfo(pth,1)
    set right $finfo(pth,2)
    set metadata [hlt:chosenMetadata]
    set allLeft 1
    for {set i 1} {$i <= $g(count)} {incr i} {
        if {[info exists g(merge$i)] && $g(merge$i) != 1} {set allLeft 0;break}
    }
    # Whole-left is an exact material path, even if there are no
    # logical material lines at all (metadata-only or empty styles).
    if {$allLeft} {
        set original [hlt:readReviewInput $left]
        if {[hlt:is_file $left]} {
            if {$metadata eq [dict get [hlt:documentMetadata $original] pairs]} {return $original}
            return [hlt:attachMetadata $metadata [hlt:wholeMaterial $original]]
        }
        if {$original eq ""} {return $metadata}
        return [hlt:attachMetadata $metadata [list T $original]]
    }
    set leftTotal [hlt:file_line_count $left]
    set cursor 1
    set out ""

    for {set i 1} {$i <= $g(count)} {incr i} {
        foreach {thisdiff s1 e1 s2 e2 type} $g(pdiff,$i) { }

        if {$type eq "a"} {
            set beforeCount [expr {$s1 - $cursor + 1}]
        } else {
            set beforeCount [expr {$s1 - $cursor}]
        }
        if {$beforeCount > 0} {
            append out [hlt:file_line_chunk $left $cursor $beforeCount]
            incr cursor $beforeCount
        }

        set leftCount [diff-size $i 1]
        set rightCount [diff-size $i 2]
        set choice 1
        if {[info exists g(merge$i)]} {
            set choice $g(merge$i)
        }
        switch -- $choice {
        1 {
                append out [hlt:file_line_chunk $left $s1 $leftCount]
            }
        2 {
                append out [hlt:file_line_chunk $right $s2 $rightCount $left]
            }
        12 {
                append out [hlt:file_line_chunk $left $s1 $leftCount]
                append out [hlt:file_line_chunk $right $s2 $rightCount $left]
            }
        21 {
                append out [hlt:file_line_chunk $right $s2 $rightCount $left]
                append out [hlt:file_line_chunk $left $s1 $leftCount]
            }
        default {
                append out [hlt:file_line_chunk $left $s1 $leftCount]
            }
        }

        if {$leftCount > 0} {
            incr cursor $leftCount
        }
    }

    if {$cursor <= $leftTotal} {
        append out [hlt:file_line_chunk $left $cursor [expr {$leftTotal - $cursor + 1}]]
    }
    return [hlt:attachMetadata $metadata [string trim $out]]
}

proc merge-refresh-hlt-text {} {
    global w g
    if {![merge-rendered-can-replace] || ![merge-confirm-raw-replace "Changing merge choices"] || ![merge-rendered-can-replace]} {return 0}
    if {[catch {set text [merge-build-hlt-stream]} msg]} {
        do-error "Cannot build merge choices: $msg"
        return 0
    }
    $w(mergeText) configure -state normal
    $w(mergeText) delete 1.0 end
    $w(mergeText) insert 1.0 $text
    set g(mergeRawAutomatic) $text
    merge-rendered-refresh
    return 1
}

proc hlt:file_line_chunk {fname startLine numLines {saveTarget ""}} {
    if {$numLines <= 0} {
        return ""
    }
    set cont [hlt:readReviewInput $fname]
    # In mixed plain/HLT comparison, ordinary code is never Tcl-list
    # token data, even if it happens to look like a valid HLT stream.
    if {![hlt:is_file $fname]} {
        set line 1
        set text [hlt:text_lines_slice $cont $startLine [expr {$startLine+$numLines-1}] line]
        if {$text eq ""} {return ""}
        return "[list T $text] "
    }
    set chunk [hlt:extract_lines_from_stream $cont $startLine $numLines]
    if {$chunk eq "" && $numLines > 0} {
        # Fallback when stream->rendered line mapping yields no slice
        # (for example legacy fixtures that don't preserve HLT line mapping).
        set lines [split $cont "\n"]
        set from [expr {$startLine - 1}]
        set to [expr {$from + $numLines - 1}]
        set chunk [join [lrange $lines $from $to] "\n"]
    }
    if {$chunk ne ""} {
        if {$saveTarget ne ""} {set chunk [hlt:rebaseStream $chunk $fname $saveTarget]}
        append chunk " "
    }
    return $chunk
}

proc hlt:text_lines_slice {txt fromLine toLine lineVar} {
    upvar 1 $lineVar line
    set out ""
    set n [string length $txt]
    set i 0
    while {$i < $n} {
        set j [string first "\n" $txt $i]
        if {$j < 0} {
            set seg [string range $txt $i end]
            set i $n
            set hasNL 0
        } else {
            set seg [string range $txt $i $j]
            set i [expr {$j + 1}]
            set hasNL 1
        }
        if {$line >= $fromLine && $line <= $toLine} {
            append out $seg
        }
        if {$hasNL} {
            incr line
        }
    }
    return $out
}

proc hlt:extract_lines_from_stream {cont startLine numLines} {
    if {[catch {set save [concat $cont]} emsg]} {
        # Fallback for malformed content: raw line slicing.
        set lines [split $cont "\n"]
        set from [expr {$startLine - 1}]
        set to [expr {$from + $numLines - 1}]
        set chunk [join [lrange $lines $from $to] "\n"]
        if {$chunk ne ""} {
            append chunk "\n"
        }
        return $chunk
    }

    set endLine [expr {$startLine + $numLines - 1}]
    set line 1
    set started 0
    set done 0
    set stack {}
    set usedTags {}
    set out {}
    array set pstyle {}

    # Capture style defs so extracted chunks can keep original tag styling.
    foreach {k v} $save {
        if {$k eq "P" || $k eq "E"} {
            set t [lindex $v 0]
            if {$t ne ""} {
                set pstyle($t) [list $k $v]
            }
        }
    }

    foreach {k v} $save {
        if {$done} {
            break
        }
        switch -- $k {
        S {
                lappend stack $v
                if {$started} {
                    lappend out S $v
                    if {[lsearch -exact $usedTags $v] < 0} {
                        lappend usedTags $v
                    }
                }
            }
        /S {
                if {$started} {
                    lappend out /S $v
                }
                if {[llength $stack] > 0} {
                    set top [lindex $stack end]
                    if {$top eq $v} {
                        set stack [lrange $stack 0 end-1]
                    } else {
                        set idx [lsearch -exact $stack $v]
                        if {$idx >= 0} {
                            set stack [lreplace $stack $idx $idx]
                        }
                    }
                }
            }
        T {
                set piece [hlt:text_lines_slice $v $startLine $endLine line]
                if {$piece ne ""} {
                    if {!$started} {
                        set started 1
                        foreach t $stack {
                            lappend out S $t
                            if {[lsearch -exact $usedTags $t] < 0} {
                                lappend usedTags $t
                            }
                        }
                    }
                    lappend out T $piece
                }
                if {$line > $endLine} {
                    set done 1
                }
            }
        BG - DF - P - E {
                # chunk-local meta omitted; style defs are re-added below
            }
        default {
                if {$line >= $startLine && $line <= $endLine} {
                    if {!$started} {
                        set started 1
                        foreach t $stack {
                            lappend out S $t
                            if {[lsearch -exact $usedTags $t] < 0} {
                                lappend usedTags $t
                            }
                        }
                    }
                    lappend out $k $v
                }
            }
        }
    }

    if {!$started} {
        return ""
    }

    # Close any spans still open at the chunk boundary.
    for {set i [expr {[llength $stack] - 1}]} {$i >= 0} {incr i -1} {
        lappend out /S [lindex $stack $i]
    }

    # Prepend style defs for tags used in this chunk.
    set pref {}
    foreach t $usedTags {
        if {[info exists pstyle($t)]} {
            lappend pref [lindex $pstyle($t) 0] [lindex $pstyle($t) 1]
        }
    }
    return [concat $pref $out]
}

###############################################################################
# Create Merge preview window
###############################################################################
proc merge-create-window {} {
    debug-info "merge-create-window ()"
    global opts
    global w
    global g

    set top .merge
    set w(merge) $top

    catch {destroy $top}
    catch {destroy .mergeMetadata}

    toplevel $top
    set rx [winfo rootx .]
    set ry [winfo rooty .]
    set px [winfo width .]
    set py [winfo height .]
    #debug-info "  rx $rx  ry $ry  px $px  py $py"
    set x [expr {$rx + $px / 4}]
    set y [expr {$ry + $py / 2}]
    wm geometry $top "+${x}+$y"

    wm group $top .
    wm title $top "$g(name) Merge Preview"
    if {[merge-is-hlt-mode]} {
        frame $top.metadata
        label $top.metadata.status -textvariable g(hltMetadataStatus) -anchor w -justify left -wraplength 720
        pack $top.metadata.status -side top -fill x
        foreach {name label command} {
            left "Use left metadata" {merge-select-document-metadata left}
            right "Use right metadata" {merge-select-document-metadata right}
            raw "Accept raw metadata" {merge-select-document-metadata raw}
            inspect "Inspect metadata" merge-inspect-document-metadata
        } {
            button $top.metadata.$name -text $label -command $command
            pack $top.metadata.$name -side left -padx 2
        }
        pack $top.metadata -side top -fill x -padx 10 -pady 4
    }
    panedwindow $top.split -orient horizontal -sashrelief raised
    pack $top.split -side top -fill both -expand y -padx 10 -pady 10

    frame $top.raw -bd 1 -relief sunken
    frame $top.rendered -bd 1 -relief sunken
    $top.split add $top.raw -stretch always
    if {[merge-is-hlt-mode]} {$top.split add $top.rendered -stretch always}

    set w(mergeText) $top.raw.text
    set w(mergeVSB) $top.raw.vsb
    set w(mergeHSB) $top.raw.hsb
    set w(mergeRendered) $top
    set w(mergeRenderedText) $top.rendered.text
    unset -nocomplain g(hltRenderDefaults,$w(mergeRenderedText))
    set w(mergeRenderedVSB) $top.rendered.vsb
    set w(mergeRenderedHSB) $top.rendered.hsb
    set w(mergeDismiss) $top.dismiss
    set w(mergeWrite) $top.mergeWrite
    set w(mergeWriteAndExit) $top.mergeWriteAndExit
    set w(mergeExit) $top.mergeExit
    set w(mergeRecenter) $top.mergeRecenter
    set w(mergeRenderedBtn) $top.mergeRenderedBtn
    set w(mergeSyncToRawBtn) $top.mergeSyncToRawBtn
    set w(mergeSyncToRenderedBtn) $top.mergeSyncToRenderedBtn

    # Window and scrollbars
    scrollbar $w(mergeHSB) -orient horizontal -command [list $w(mergeText) \
      xview]
    scrollbar $w(mergeVSB) -orient vertical -command [list $w(mergeText) yview]

    text $w(mergeText) -bd 0 -takefocus 1 -yscrollcommand [list $w(mergeVSB) \
      set] -xscrollcommand [list $w(mergeHSB) set]

    grid $w(mergeText) -row 0 -column 0 -sticky nsew
    grid $w(mergeVSB) -row 0 -column 1 -sticky ns
    grid $w(mergeHSB) -row 1 -column 0 -sticky ew
    grid rowconfigure $top.raw 0 -weight 1
    grid rowconfigure $top.raw 1 -weight 0
    grid columnconfigure $top.raw 0 -weight 1
    grid columnconfigure $top.raw 1 -weight 0

    # Embedded rendered pane (always present; content meaningful in HLT mode).
    scrollbar $w(mergeRenderedHSB) -orient horizontal -command [list $w(mergeRenderedText) xview]
    scrollbar $w(mergeRenderedVSB) -orient vertical -command [list $w(mergeRenderedText) yview]
    text $w(mergeRenderedText) -bd 0 -takefocus 1 -yscrollcommand [list $w(mergeRenderedVSB) set] \
      -xscrollcommand [list $w(mergeRenderedHSB) set]
    grid $w(mergeRenderedText) -row 0 -column 0 -sticky nsew
    grid $w(mergeRenderedVSB) -row 0 -column 1 -sticky ns
    grid $w(mergeRenderedHSB) -row 1 -column 0 -sticky ew
    grid rowconfigure $top.rendered 0 -weight 1
    grid rowconfigure $top.rendered 1 -weight 0
    grid columnconfigure $top.rendered 0 -weight 1
    grid columnconfigure $top.rendered 1 -weight 0

    # buttons
    button $w(mergeRecenter) -width 8 -text "ReCenter" -underline 0 \
      -command merge-center
    button $w(mergeRenderedBtn) -width 11 -text "Focus HLT" -underline 0 \
      -command merge-show-rendered
    button $w(mergeSyncToRawBtn) -width 5 -text "<--" -command merge-sync-rendered-to-raw
    button $w(mergeSyncToRenderedBtn) -width 5 -text "-->" -command merge-sync-raw-to-rendered

    button $w(mergeDismiss) -width 8 -text "Dismiss" -underline 0 \
      -command "do-show-merge 0"

    if {$g(mergefileset)} {
        button $w(mergeWrite) -width 8 -text "Save" -underline 0 \
          -command [list popup-merge merge-write-file]
        button $w(mergeWriteAndExit) -width 8 -text "Save & Exit" \
          -underline 8 -command {
            if {[popup-merge merge-write-file]} {exit}
        }
    } else {
        button $w(mergeWrite) -width 8 -text "Save..." -underline 0 \
          -command [list popup-merge merge-write-file]
        button $w(mergeWriteAndExit) -width 10 -text "Save & Exit..." \
          -underline 8 -command {
            if {[popup-merge merge-write-file]} {exit}
        }
    }
    button $w(mergeExit) -width 8 -text "Exit $g(name)" -underline 0 \
      -command do-exit

    pack $w(mergeDismiss) -side right -pady 5 -padx 10
    if {[merge-is-hlt-mode]} {
        pack $w(mergeRenderedBtn) -side right -pady 5 -padx 1
        pack $w(mergeSyncToRawBtn) -side right -pady 5 -padx 1
        pack $w(mergeSyncToRenderedBtn) -side right -pady 5 -padx 1
    }
    pack $w(mergeRecenter) -side right -pady 5 -padx 1
    pack $w(mergeWrite) -side right -pady 5 -padx 1
    pack $w(mergeWriteAndExit) -side right -pady 5 -padx 1
    pack $w(mergeExit) -side right -pady 5 -padx 1

    eval $w(mergeText) configure $opts(textopt)
    foreach tag {difftag currtag} {
        set tname [hltdiff_tag $tag]
        eval $w(mergeText) tag configure $tname $opts($tag)
    }
    eval $w(mergeRenderedText) configure $opts(textopt)
    foreach tag {difftag currtag} {
        set tname [hltdiff_tag $tag]
        catch {eval $w(mergeRenderedText) tag configure $tname $opts($tag)}
    }
    $w(mergeRenderedText) tag configure hltdiff_mergechoiceflash \
      -background #ffd966 -relief solid -borderwidth 1

    # adjust the tabstops
    set cwidth [font measure [$w(mergeText) cget -font] "m"]
    set tabstops [expr {$cwidth * $opts(tabstops)}]
    $w(mergeText) configure -tabs $tabstops

    wm protocol $w(merge) WM_DELETE_WINDOW {do-show-merge 0}

    # adjust the tag priorities a bit...
    $w(mergeText) tag raise sel
    $w(mergeText) tag raise [hltdiff_tag currtag] [hltdiff_tag difftag]
    catch {$w(mergeRenderedText) tag raise sel}
    catch {$w(mergeRenderedText) tag raise [hltdiff_tag currtag] [hltdiff_tag difftag]}
    catch {$w(mergeRenderedText) tag raise hltdiff_mergechoiceflash}

    # Merge panes are intentionally editable; avoid global read-only bindings.

    if {! $g(showmerge)} {
        wm withdraw $w(merge)
    }
}

###############################################################################
# Read original file (Left window file) into merge preview window.
# Not so good if it has changed.
###############################################################################

# Physical line records preserve every original CRLF/LF/CR and
# missing final newline. Logical LF is used solely for review geometry.
proc plain:records {raw} {
    set records [regexp -all -inline {[^\r\n]*(?:\r\n|\r|\n)|[^\r\n]+$} $raw]
    if {[join $records ""] ne $raw} {error "Plain source line records do not reconstruct exact text."}
    if {[llength $records]>2000000} {error "Plain source has too many physical line records."}
    return $records
}
proc plain:chunk {records start count} {
    if {$count==0} {return ""}
    if {$count<0 || $start<1 || $start+$count-1>[llength $records]} {
        error "Plain merge hunk is outside the reviewed input."
    }
    return [join [lrange $records [expr {$start-1}] [expr {$start+$count-2}]] ""]
}
# Concatenate selected physical records without changing their
# contents. Joining an unterminated record to another needs an LF
# separator. CR followed by a separate empty LF record would
# otherwise collapse into one CRLF; add LF at that boundary too.
# These are explicit compound-choice separators, not Tk padding.
proc plain:appendChunk {rawVar logicalLengthVar chunk} {
    upvar 1 $rawVar raw $logicalLengthVar logicalLength
    if {$chunk eq ""} {return}
    if {$raw ne ""} {
        set last [string index $raw end]
        if {$last ni {"\r" "\n"}} {
            append raw "\n";incr logicalLength
        } elseif {$last eq "\r" && [string index $chunk 0] eq "\n"} {
            append raw "\n"
            # That extra byte completes the preceding CRLF, so it
            # does not add a logical line beyond the two records.
        }
    }
    append raw $chunk
    incr logicalLength [string length [::spectral_tk_source_guard::logical $chunk]]
}
proc plain:buildMerge {} {
    global g finfo
    hlt:verifyReviewInputs
    hlt:verifySideDrafts
    set left [plain:records [dict get [hlt:reviewSnapshot $finfo(pth,1)] raw]]
    set right [plain:records [dict get [hlt:reviewSnapshot $finfo(pth,2)] raw]]
    set cursor 1
    set raw "";set logicalLength 0;set hunks {}
    for {set i 1} {$i<=$g(count)} {incr i} {
        lassign $g(pdiff,$i) thisdiff s1 e1 s2 e2 type
        set before [expr {$type eq "a" ? $s1-$cursor+1 : $s1-$cursor}]
        if {$before<0} {error "Plain merge hunk order is not monotone."}
        plain:appendChunk raw logicalLength [plain:chunk $left $cursor $before]
        incr cursor $before
        set n1 [diff-size $i 1];set n2 [diff-size $i 2]
        set l [plain:chunk $left $s1 $n1];set r [plain:chunk $right $s2 $n2]
        set start $logicalLength
        set choice $g(merge$i)
        switch -- $choice {
            1 {plain:appendChunk raw logicalLength $l}
            2 {plain:appendChunk raw logicalLength $r}
            12 {plain:appendChunk raw logicalLength $l;plain:appendChunk raw logicalLength $r}
            21 {plain:appendChunk raw logicalLength $r;plain:appendChunk raw logicalLength $l}
            default {error "Unknown plain merge choice."}
        }
        dict set hunks $i [list $start $logicalLength]
        incr cursor $n1
    }
    plain:appendChunk raw logicalLength [plain:chunk $left $cursor [expr {[llength $left]-$cursor+1}]]
    set logical [::spectral_tk_source_guard::logical $raw]
    if {[string length $logical]!=$logicalLength} {error "Plain output projection length did not verify."}
    set bytes [encoding convertto utf-8 $raw]
    if {[string length $bytes]>$::spectral_tk_source_guard::MAX_HLT_BYTES ||
        [::spectral_tk_source_guard::decode $bytes] ne $raw} {error "Plain output bytes did not verify."}
    return [dict create exists 1 raw $raw logical $logical bytes $bytes hunks $hunks]
}
proc plain:refreshMerge {} {
    global g w
    if {![merge-confirm-raw-replace "Changing merge choices"]} {return 0}
    if {[catch {set candidate [plain:buildMerge]} msg]} {
        do-error "Cannot build plain merge: $msg"
        return 0
    }
    set text [dict get $candidate logical]
    set widget $w(mergeText)
    # No screen-coordinate text extraction, extra sentinel or
    # synthetic source line. The automatic physical version is
    # retained independently from the editable logical draft.
    $widget configure -state normal
    $widget delete 1.0 end
    $widget insert 1.0 $text
    if {[$widget get 1.0 end-1c] ne $text} {
        unset -nocomplain g(mergePlainAutomatic)
        do-error "Plain merge pane did not reproduce reviewed text. No save authorized."
        return 0
    }
    set g(mergePlainAutomatic) $candidate
    set g(mergeRawAutomatic) $text
    dict for {i bounds} [dict get $candidate hunks] {
        lassign $bounds a b
        $widget mark set mark$i "1.0 + $a chars"
        $widget mark gravity mark$i left
        $widget mark set marke$i "1.0 + $b chars"
        $widget mark gravity marke$i right
        set g(mergeLines,$i) [merge-text-linecount [string range $text $a [expr {$b-1}]]]
        if {$b>$a} {$widget tag add [hltdiff_tag difftag] mark$i marke$i}
        if {$i==$g(pos) && $b>$a} {$widget tag add [hltdiff_tag currtag] mark$i marke$i}
    }
    return 1
}
proc plain:commitMerge {logical} {
    global g
    hlt:verifyReviewInputs
    hlt:verifySideDrafts
    if {[merge-is-hlt-mode] || [hlt:is_file $g(mergefile)]} {error "Plain merge requires a distinct ordinary output."}
    if {[info exists g(hltReviewTargetError)] && $g(hltReviewTargetError) ne ""} {error $g(hltReviewTargetError)}
    set target [file normalize $g(mergefile)]
    if {![dict exists $g(hltReviewTargets) $target]} {
        error "Select and bind a distinct plain output using Save before writing."
    }
    set expected [dict get $g(hltReviewTargets) $target]
    set limit $::spectral_tk_source_guard::MAX_HLT_BYTES
    if {![::spectral_tk_source_guard::same $expected [::spectral_tk_source_guard::rawSnapshot $g(mergefile) 1 $limit]]} {
        error "Merge output changed outside Spectral; original output left unchanged."
    }
    if {![info exists g(mergePlainAutomatic)]} {error "No verified automatic physical merge exists."}
    set bytes [::spectral_tk_source_guard::planBytes $g(mergePlainAutomatic) $logical]
    try {
        lassign [::spectral_tk_source_guard::replaceRaw $expected $bytes $limit [list hlt:verifyMergePrecommit $target $logical]] outcome result
        dict set g(hltReviewTargets) $target $result
        set g(mergePlainSavedBytes) $bytes
        return $outcome
    } trap {SPECTRAL SAVE_UNCONFIRMED} {msg opts} {
        set g(hltReviewReady) 0;set g(diffReviewReady) 0
        return -options $opts $msg
    }
}

proc merge-read-file {} {
    debug-info "merge-read-file ()"
    global finfo
    global w

    # This routine creates a new review. Callers must guard an existing draft.
    global g
    unset -nocomplain g(mergePlainAutomatic) g(mergePlainSavedBytes) g(mergeRawAutomatic) g(mergeRawSaved) g(mergeChoiceTouched) g(mergeRenderedMode) g(mergeRenderedRaw) g(mergeRenderedSnapshot)
    catch {destroy .merge}
    merge-create-window

    if {[merge-is-hlt-mode]} {
        set initial [hlt:readReviewInput $finfo(pth,1)]
        if {![hlt:is_file $finfo(pth,1)]} {set initial [list T $initial]}
    } else {
        set initial [hlt:readReviewInput $finfo(pth,1)]
    }
    $w(mergeText) configure -state normal
    $w(mergeText) delete 1.0 end
    $w(mergeText) insert 1.0 $initial

    # Never add text to the authoritative draft for Tk's sentinel.
    set g(mergeRawAutomatic) [$w(mergeText) get 1.0 end-1c]
    if {![merge-is-hlt-mode]} {
        set g(mergePlainAutomatic) [hlt:reviewSnapshot $finfo(pth,1)]
    }
    merge-rendered-refresh
}

###############################################################################
# Write merge preview to file
###############################################################################
proc merge-write-file {} {
    global g w finfo
    if {[merge-is-hlt-mode]} {
        global hlt_unverified_render
        foreach side {LeftText RightText} {
            if {[info exists w($side)] && [info exists hlt_unverified_render($w($side))]} {
                do-error "Cannot write HLT merge: a source side did not render verifiably; inspect raw evidence first."
                return 0
            }
        }
        if {![merge-rendered-can-replace]} {return 0}
        # The exact reviewed raw pane is authoritative, including whitespace,
        # opaque tokens and explicit manual corrections to automatic choices.
        set text [$w(mergeText) get 1.0 end-1c]
        lassign [hlt:validate_span_structure $text] span_ok span_msg
        if {!$span_ok} {
            do-error "Cannot write merge file: invalid HLT span structure in the raw draft. $span_msg. Correct the raw draft; it has been kept unchanged."
            return 0
        }
        lassign [hlt:validate_style_consistency $text] styleOk styleMsg
        if {!$styleOk} {do-error "Cannot write HLT merge: $styleMsg. Resolve the style conflict explicitly.";return 0}
        if {[catch {
            set outcome [hlt:commitMerge $text]
        } msg]} {
            do-error "Cannot write HLT merge: $msg"
            return 0
        }
        set g(mergeRawSaved) [$w(mergeText) get 1.0 end-1c]
        set g(mergeChoiceTouched) 0
        return 1
    }
    # A failed comparison never authorizes plain output either.
    if {[info exists g(diffReviewReady)] && !$g(diffReviewReady)} {
        do-error "No successful comparison; recompute before saving."
        return 0
    }
    set text [$w(mergeText) get 1.0 end-1c]
    if {[catch {set outcome [plain:commitMerge $text]} msg]} {
        do-error "Cannot write reviewed plain merge: $msg"
        return 0
    }
    set g(mergeRawSaved) $text
    set g(mergeChoiceTouched) 0
    return 1
}

###############################################################################
# Add a mark where each diff begins and tag diff regions so they are visible.
# Assumes text is initially the bare original (Left) version.
###############################################################################
proc merge-add-marks {} {
    global g w
    # Preserve existing ancestor choice defaults; this is not an
    # automatic conflict resolver. User can change any choice.
    if {$g(ancfileset) && $g(count)>0} {
        for {set i 1} {$i<=$g(count)} {incr i} {
            lassign $g(pdiff,$i) header s1 e1 s2 e2 type
            for {set p $s1} {$p<=$e1} {incr p} {
                if {[info exists g(diff3l$p)]} {set g(merge$i) 1;break}
            }
            for {set p $s2} {$p<=$e2} {incr p} {
                if {[info exists g(diff3r$p)]} {set g(merge$i) 2;break}
            }
        }
    }
    if {[merge-is-hlt-mode]} {return [merge-refresh-hlt-text]}
    return [plain:refreshMerge]
}

###############################################################################
# Add a mark where each diff begins
# pos               diff index
# oldversion   1 or 2, previous merge choice
# newversion   1 or 2, new merge choice
###############################################################################
proc merge-select-version {pos oldversion newversion} {
    global g
    set g(merge$pos) $newversion
    if {[merge-is-hlt-mode]} {
        set accepted [merge-refresh-hlt-text]
    } else {
        set accepted [plain:refreshMerge]
    }
    if {!$accepted} {
        set g(merge$pos) $oldversion
        return 0
    }
    set g(mergeChoiceTouched) 1
    return 1
}

###############################################################################
# Center the merge region in the merge window
###############################################################################
proc merge-center {} {
    global g
    global w

    if {[merge-is-hlt-mode]} {
        return
    }

    # bail if there are no diffs
    if {$g(count) == 0} {
        return
    }
    if {[lsearch -exact [$w(mergeText) mark names] mark$g(pos)] < 0} {
        return
    }
    # Size of diff in lines of text
    if {[info exists g(mergeLines,$g(pos))]} {
        set difflines $g(mergeLines,$g(pos))
    } else {
        set difflines [diff-size $g(pos) $g(merge$g(pos))]
    }
    set yview [$w(mergeText) yview]
    # Window height in percent
    set ywindow [expr {[lindex $yview 1] - [lindex $yview 0]}]
    # First line of diff
    set firstline [$w(mergeText) index mark$g(pos)]
    # Total number of lines in window
    set totallines [$w(mergeText) index end]

    if {$difflines / $totallines < $ywindow} {
        # Diff fits in window, center it
        $w(mergeText) yview moveto [expr {($firstline + $difflines / 2) / \
          $totallines - $ywindow / 2}]
    } else {
        # Diff too big, show top part
        $w(mergeText) yview moveto [expr {($firstline - 1) / $totallines}]
    }
}

###############################################################################
# Update the merge preview window with the current merge choice
# newversion   1 or 2, new merge choice
###############################################################################
proc do-merge-choice {newversion} {
    debug-info "do-merge-choice ($newversion)"
    global g opts
    global w

    if {$g(count) == 0 || ![info exists g(pos)] || $g(pos) < 1} {
        return
    }

    set oldversion $g(merge$g(pos))
    set g(merge$g(pos)) $newversion
    # Ensure merge state can be built even if preview is currently hidden.
    if {! [info exists w(mergeText)] || ! [winfo exists $w(mergeText)]} {
        merge-read-file
        merge-add-marks
    }

    if {[info exists w(mergeText)] && [winfo exists $w(mergeText)]} {
        set accepted [merge-select-version $g(pos) $oldversion $newversion]
        if {!$accepted} {
            set g(toggle) $oldversion
            return
        }
    }

    catch {merge-bring-preview-front}
    catch {merge-highlight-rendered-choice $g(pos)}

    if {$g(showmerge) && $opts(autocenter)} {
        merge-center
    }
    set g(toggle) $newversion
}

###############################################################################
# Extract the start and end lines for file1 and file2 from the diff
# stored in "line".
###############################################################################
proc extract {line} {
    # the line darn well better be of the form <range><op><range>,
    # where op is one of "a","c" or "d". range will either be a
    # single number or two numbers separated by a comma.

    # is this a cool regular expression, or what? :-)
    regexp {([0-9]*)(,([0-9]*))?([a-z])([0-9]*)(,([0-9]*))?} $line matchvar \
      s1 x e1 op s2 x e2
    if {[string length $e1] == 0} {
        set e1 $s1
    }
    if {[string length $e2] == 0} {
        set e2 $s2
    }

    if {[info exists s1] && [info exists s2]} {
        #         return "$line $s1 $e1 $s2 $e2 $op"
        return [list $line $s1 $e1 $s2 $e2 $op]
    } else {
        fatal-error "Cannot parse output from diff:\n$line"
    }

}

###############################################################################
# Insert blank lines to match added/deleted lines in other file
###############################################################################
proc add-lines {pos} {
    global g
    global w
    global opts

    # Figure out which lines we need to address...
    foreach [list thisdiff s1 e1 s2 e2 type] $g(pdiff,$pos) { }

    set size(1) [expr {$e1 - $s1}]
    set size(2) [expr {$e2 - $s2}]

    incr s1 $g(delta,1)
    incr s2 $g(delta,2)

    # Figure out what kind of diff we're dealing with
    switch -- $type {
    "a" {
            set lefttext " " ;# insert
            set righttext "+"
            set idx 1
            set count [expr {$size(2) + 1}]

            incr s1
            incr size(2)
        }
    "d" {
            set lefttext "-" ;# delete
            set righttext " "
            set idx 2
            set count [expr {$size(1) + 1}]

            incr s2
            incr size(1)
        }
    "c" {
            set lefttext "!" ;# change
            set righttext "!" ;# change
            if {$g(ancfileset)} {
                set change $g(pdiff,$g(count))
                set leftBegin [lindex $change 1]
                set leftEnd [lindex $change 2]
                set rightBegin [lindex $change 3]
                set rightEnd [lindex $change 4]

                set changeLeft 0
                set changeRight 0
                for {set i $leftBegin} {$i <= $leftEnd} {incr i} {
                    if {[info exists g(diff3l$i)]} {
                        set changeLeft 1
                        break
                    }
                }
                if {$changeLeft} {
                    for {set i $rightBegin} {$i <= $rightEnd} {incr i} {
                        if {[info exists g(diff3r$i)]} {
                            set changeRight 1
                            break
                        }
                    }
                }
                if {$changeLeft && $changeRight} {
                    set lefttext "?" ;# overlap
                    set righttext "?" ;# overlap
                    set g(overlap$pos) 1
                }
            }
            set idx [expr {$size(1) < $size(2) ? 1 : 2}]
            set count [expr {abs($size(1) - $size(2))}]

            incr size(1)
            incr size(2)
        }
    }

    # Put plus signs in left info column
    if {$idx == 1} {
        set textWidget $w(LeftText)
        set infoWidget $w(LeftInfo)
        set cbWidget $w(LeftCB)
        #        set blank "++++++\n"
        set blank "      \n"
    } else {
        set textWidget $w(RightText)
        set infoWidget $w(RightInfo)
        set cbWidget $w(RightCB)
        set blank "      \n"
    }

    # Insert blank lines to match other window
    set line [expr {$s1 + $size($idx)}]
    for {set i 0} {$i < $count} {incr i} {
        $textWidget insert $line.0 "\n" hltdiff_padding
        dict incr g(hltReviewPadding) $textWidget
        $infoWidget insert $line.0 $blank
        $cbWidget insert $line.0 "\n"
    }

    incr size($idx) $count
    set e1 [expr {$s1 + $size(1) - 1}]
    set e2 [expr {$s2 + $size(2) - 1}]
    incr g(delta,$idx) $count

    # Insert change bars or text to show what has changed.
    $w(RightCB) configure -state normal
    $w(LeftCB) configure -state normal
    for {set i $s1} {$i <= $e1} {incr i} {
        $w(LeftCB) insert $i.0 $lefttext
        $w(RightCB) insert $i.0 $righttext
    }

    # Save the diff block in window coordinates
    set g(scrdiff,$g(count)) [list $thisdiff $s1 $e1 $s2 $e2 $type]

    set g(scrinline,$pos) 0
    if {$opts(showinline1) || $opts(showinline2)} {
        if {$type == "c"} {
            set numlines [max [expr {$e1-$s1+1}] [expr {$e2-$s2+1}]]
            for {set i 0} {$i < $numlines} {incr i} {
                set l1 [expr $s1+$i]
                set l2 [expr $s2+$i]
                if {$opts(showinline1)} {
                    find-inline-diff-byte $pos $l1 $l2 [$w(LeftText) get \
                      $l1.0 $l1.end] [$w(RightText) get $l2.0 $l2.end]
                } else {
                    find-inline-diff-ratcliff $pos $l1 $l2 [$w(LeftText) get \
                      $l1.0 $l1.end] [$w(RightText) get $l2.0 $l2.end]
                }
            }
        }
    }
}

###############################################################################
# Add a tag to a region.
###############################################################################
proc add-tag {wgt tag start end type new {exact 0}} {
    global g

    set tag [hltdiff_tag $tag]
    $wgt tag add $tag $start.0 [expr {$end + 1}].0

}

proc add-inline-tag {wgt tag line startcol endcol} {
    set tag [hltdiff_tag $tag]
    $wgt tag add $tag $line.$startcol $line.$endcol
}

###############################################################################
# Change the tag for a diff region.
# 'pos' is the index in the diff array
# If 'oldtag' is present, first remove it from the region
# If 'setpos' is non-zero, make sure the region is visible.
# Returns the diff expression.
###############################################################################
proc set-tag {pos newtag {oldtag ""} {setpos 0}} {
    global g opts
    global w

    # Figure out which lines we need to address...
    if {![info exists g(scrdiff,$pos)]} {
        return
    }
    foreach {thisdiff s1 e1 s2 e2 dt} $g(scrdiff,$pos) { }

    # Remove old tag
    #if {"$oldtag" != "" && "$oldtag" != "currtag"} { #}
    if {0} {
        set e1next "[expr {$e1 + 1}].0"
        set e2next "[expr {$e2 + 1}].0"
        $w(LeftText) tag remove $oldtag $s1.0 $e1next
        $w(LeftInfo) tag remove $oldtag $s1.0 $e1next
        $w(RightText) tag remove $oldtag $s2.0 $e2next
        $w(RightInfo) tag remove $oldtag $s2.0 $e2next
        $w(LeftCB) tag remove $oldtag $s1.0 $e1next
        $w(RightCB) tag remove $oldtag $s2.0 $e2next
        catch {
            set lines [diff-size $pos $g(merge$pos)]
            $w(mergeText) tag remove $oldtag mark$pos "mark${pos}+${lines}lines"
        }
    }

    switch -- $dt {
    "d" {
            set coltag deltag
            set rcbtag " "
            set lcbtag "-"
        }
    "a" {
            set coltag instag
            set rcbtag "+"
            set lcbtag " "
        }
    "c" {
            set coltag chgtag
            set rcbtag "!"
            set lcbtag "!"
        }
    }
    if {[info exists g(overlap$pos)]} {
        set coltag overlaptag
        set rcbtag "?"
        set lcbtag "?"
    }
    # Add new tag
    if {$opts(tagtext)} {
        add-tag $w(LeftText) $newtag $s1 $e1 $dt 1
        add-tag $w(RightText) $newtag $s2 $e2 $dt 1
        add-tag $w(RightText) $coltag $s2 $e2 $dt 1
    }
    if {$opts(tagcbs)} {
        if {$opts(colorcbs)} {
            add-tag $w(LeftCB) $lcbtag $s1 $e1 $dt 1
            add-tag $w(RightCB) $rcbtag $s2 $e2 $dt 1
        } else {
            add-tag $w(LeftCB) $newtag $s1 $e1 $dt 1
            add-tag $w(RightCB) $newtag $s2 $e2 $dt 1
            add-tag $w(RightCB) $coltag $s2 $e2 $dt 1
        }

    }
    if {$opts(tagln)} {
        add-tag $w(LeftInfo) $newtag $s1 $e1 $dt 1
        add-tag $w(RightInfo) $newtag $s2 $e2 $dt 1
        add-tag $w(RightInfo) $coltag $s2 $e2 $dt 1
    }

    catch {
        if {![merge-is-hlt-mode]} {
            $w(mergeText) tag add [hltdiff_tag $newtag] mark$pos marke$pos
        } else {
            set lines [diff-size $pos $g(merge$pos)]
            $w(mergeText) tag add [hltdiff_tag $newtag] mark$pos "mark${pos}+${lines}lines"
        }
    }

    # Move the view on both text widgets so that the new region is
    # visible.
    if {$setpos} {
        if {$opts(autocenter)} {
            center
        } else {
            $w(LeftText) see $s1.0
            $w(RightText) see $s2.0
            $w(LeftText) mark set insert $s1.0
            $w(RightText) mark set insert $s2.0

            if {$g(showmerge)} {
                $w(mergeText) see mark$pos
            }
        }
    }

    # make sure the sel tag has the highest priority
    foreach window [list LeftText RightText LeftCB RightCB LeftInfo RightInfo] {
        $w($window) tag raise sel
        $w($window) tag raise [hltdiff_tag inlinetag]
    }

    return $thisdiff
}

proc clear-current-diff-visuals {} {
    global w
    set ctag [hltdiff_tag currtag]

    foreach window {LeftText LeftInfo LeftCB RightText RightInfo RightCB} {
        if {[info exists w($window)] && [winfo exists $w($window)]} {
            catch {$w($window) tag remove $ctag 1.0 end}
        }
    }
    if {[info exists w(mergeText)] && [winfo exists $w(mergeText)]} {
        catch {$w(mergeText) tag remove $ctag 1.0 end}
    }
}

###############################################################################
# moves to the diff nearest the insertion cursor or the mouse click,
# depending on $mode (which should be either "xy" or "mark")
###############################################################################
proc moveNearest {window mode args} {
    switch -- $mode {
    "xy" {
            set x [lindex $args 0]
            set y [lindex $args 1]
            set index [$window index @$x,$y]

            set line [expr {int($index)}]
            set diff [find-diff $line]
        }
    "mark" {
            set index [$window index [lindex $args 0]]
            set line [expr {int($index)}]
            set diff [find-diff $line]
        }
    }

    # ok, we have an index
    move [lindex $diff 0] 0 1
}

###############################################################################
###############################################################################
proc moveTo {window value} {
    global w
    global g
    # we know that the value is prefixed by the nunber/index of
    # the diff the user wants. So, just grab that out of the string
    regexp {([0-9]+) *:} $value matchVar index
    move $index 0 1
}

###############################################################################
# this is called when the user scrolls the map thumb interactively.
###############################################################################
proc map-seek {y} {
    global g
    global w

    set yview [expr {(double($y) / double($g(mapheight)))}]

    # Show text corresponding to map;
    $w(RightText) yview moveto $yview
}

###############################################################################
# Move the "current" diff indicator (i.e. go to the next or previous diff
# region if "relative" is 1; go to an absolute diff number if "relative"
# is 0).
###############################################################################
proc move {value {relative 1} {setpos 1}} {
    #debug-info "move ($value $relative $setpos)"
    global g
    global w

    if {$value == "first"} {
        set value 1
        set relative 0
    }
    if {$value == "last"} {
        set value $g(count)
        set relative 0
    }

    # Remove all existing 'current' highlights to avoid visual trails.
    clear-current-diff-visuals

    # Remove old 'curr' tag
    set-tag $g(pos) difftag currtag

    # Bump 'pos' (one way or the other).
    if {$relative} {
        set g(pos) [expr {$g(pos) + $value}]
    } else {
        set g(pos) $value
    }

    # Range check 'pos'.
    set g(pos) [max $g(pos) 1]
    set g(pos) [min $g(pos) $g(count)]

    # Set new 'curr' tag
    set g(currdiff) [set-tag $g(pos) currtag "" $setpos]

    # update the buttons..
    #debug-info "   ...update-display from move"
    update-display
    catch {schedule-sync-line-heights}

}

proc update-display {} {
    debug-info "update-display ()"
    global g
    global w

    #debug-info "  init_OK $g(initOK)"
    #debug-info "  started $g(started)"
    #if {!$g(started)} return
    if {!$g(initOK)} {
        # disable darn near everything

        foreach b [list rediff find prevDiff firstDiff nextDiff lastDiff \
          centerDiffs mergeChoice1 mergeChoice2 mergeChoice12 mergeChoice21 \
          saveLeft saveRight] {
            $w(${b}_im) configure -state disabled
            $w(${b}_tx) configure -state disabled
        }
        foreach menu [list $w(popupMenu) $w(viewMenu)] {
            $menu entryconfigure "Previous*" -state disabled
            $menu entryconfigure "First*" -state disabled
            $menu entryconfigure "Next*" -state disabled
            $menu entryconfigure "Last*" -state disabled
            $menu entryconfigure "Center*" -state disabled
        }
        $w(popupMenu) entryconfigure "Find..." -state disabled
        $w(popupMenu) entryconfigure "Find Nearest*" -state disabled
        $w(popupMenu) entryconfigure "Edit*" -state disabled

        $w(editMenu) entryconfigure "Find*" -state disabled
        $w(editMenu) entryconfigure "Edit File 1" -state disabled
        $w(editMenu) entryconfigure "Edit File 2" -state disabled

        $w(fileMenu) entryconfigure "Write*" -state disabled
        $w(fileMenu) entryconfigure "Recompute*" -state disabled

        $w(mergeMenu) entryconfigure "Show*" -state disabled
        $w(mergeMenu) entryconfigure "Write*" -state disabled

        $w(markMenu) entryconfigure "Mark*" -state disabled
        $w(markMenu) entryconfigure "Clear*" -state disabled

    } else {
        # these are always enabled, assuming we have properly
        # diffed a couple of files
        $w(popupMenu) entryconfigure "Find..." -state normal
        $w(popupMenu) entryconfigure "Find Nearest*" -state normal
        $w(popupMenu) entryconfigure "Edit*" -state normal

        foreach b [list rediff find prevDiff firstDiff nextDiff lastDiff \
          centerDiffs saveLeft saveRight] {
            $w(${b}_im) configure -state normal
            $w(${b}_tx) configure -state normal
        }
        foreach b [list mergeChoice1 mergeChoice2 mergeChoice12 mergeChoice21] {
            $w(${b}_im) configure -state normal
            $w(${b}_tx) configure -state normal
        }

        $w(editMenu) entryconfigure "Find*" -state normal
        $w(editMenu) entryconfigure "Edit File 1" -state normal
        $w(editMenu) entryconfigure "Edit File 2" -state normal

        $w(fileMenu) entryconfigure "Write*" -state normal
        $w(fileMenu) entryconfigure "Recompute*" -state normal

        $w(mergeMenu) entryconfigure "Show*" -state normal
        $w(mergeMenu) entryconfigure "Write*" -state normal

        $w(find_im) configure -state normal
        $w(find_tx) configure -state normal

        # Hmmm.... on my Mac the combobox flashes if we don't add this
        # check. Is this a bug in AquaTk, or in my combobox... :-|
        if {[$w(combo) cget -state] != "normal"} {
            $w(combo) configure -state normal
        }
    }

    # Update the toggles.
    if {$g(count)} {
        set g(toggle) $g(merge$g(pos))
    }

    # update the status line
    set g(statusCurrent) "$g(pos) of $g(count)"
    show-info $g(statusCurrent)

    # update the combobox. We don't want its command to fire, so
    # we'll disable it temporarily
    $w(combo) configure -commandstate "disabled"
    set i [expr {$g(pos) - 1}]
    $w(combo) configure -value [lindex [$w(combo) list get 0 end] $i]
    $w(combo) selection clear
    $w(combo) configure -commandstate "normal"

    # update the widgets
    if {$g(pos) <= 1} {
        foreach buttonpref {im tx} {
            $w(prevDiff_$buttonpref) configure -state disabled
            $w(firstDiff_$buttonpref) configure -state disabled
        }
        $w(popupMenu) entryconfigure "Previous*" -state disabled
        $w(popupMenu) entryconfigure "First*" -state disabled
        $w(viewMenu) entryconfigure "Previous*" -state disabled
        $w(viewMenu) entryconfigure "First*" -state disabled
    } else {
        foreach buttonpref {im tx} {
            $w(prevDiff_$buttonpref) configure -state normal
            $w(firstDiff_$buttonpref) configure -state normal
        }
        $w(popupMenu) entryconfigure "Previous*" -state normal
        $w(popupMenu) entryconfigure "First*" -state normal
        $w(viewMenu) entryconfigure "Previous*" -state normal
        $w(viewMenu) entryconfigure "First*" -state normal
    }

    if {$g(pos) >= $g(count)} {
        foreach buttonpref {im tx} {
            $w(nextDiff_$buttonpref) configure -state disabled
            $w(lastDiff_$buttonpref) configure -state disabled
        }
        $w(popupMenu) entryconfigure "Next*" -state disabled
        $w(popupMenu) entryconfigure "Last*" -state disabled
        $w(viewMenu) entryconfigure "Next*" -state disabled
        $w(viewMenu) entryconfigure "Last*" -state disabled
    } else {
        foreach buttonpref {im tx} {
            $w(nextDiff_$buttonpref) configure -state normal
            $w(lastDiff_$buttonpref) configure -state normal
        }
        $w(popupMenu) entryconfigure "Next*" -state normal
        $w(popupMenu) entryconfigure "Last*" -state normal
        $w(viewMenu) entryconfigure "Next*" -state normal
        $w(viewMenu) entryconfigure "Last*" -state normal
    }

    if {$g(count) > 0} {
        $w(popupMenu) entryconfigure "Center*" -state normal
        $w(viewMenu) entryconfigure "Center*" -state normal
        $w(markMenu) entryconfigure "Mark*" -state normal

        foreach buttonpref {im tx} {
            $w(centerDiffs_$buttonpref) configure -state normal
            $w(mergeChoice1_$buttonpref) configure -state normal
            $w(mergeChoice2_$buttonpref) configure -state normal
            $w(mergeChoice12_$buttonpref) configure -state normal
            $w(mergeChoice21_$buttonpref) configure -state normal
        }
        catch { $w(mergeChoiceLabel) configure -state normal }

    } else {
        foreach buttonpref {im tx} {
            $w(centerDiffs_$buttonpref) configure -state disabled
            $w(mergeChoice1_$buttonpref) configure -state disabled
            $w(mergeChoice2_$buttonpref) configure -state disabled
            $w(mergeChoice12_$buttonpref) configure -state disabled
            $w(mergeChoice21_$buttonpref) configure -state disabled
        }
        catch { $w(mergeChoiceLabel) configure -state disabled }
        $w(popupMenu) entryconfigure "Center*" -state disabled
        $w(viewMenu) entryconfigure "Center*" -state disabled

        $w(markMenu) entryconfigure "Mark*" -state disabled
    }

    # the mark clear button should only be enabled if there is
    # presently a mark at the current diff record
    set widget $w(toolbar).mark$g(pos)
    if {[winfo exists $widget]} {
        $w(markMenu) entryconfigure "Clear*" -state normal
        $w(markMenu) entryconfigure "Mark*" -state disabled
        foreach buttonpref {im tx} {
            $w(markClear_$buttonpref) configure -state normal
            $w(markSet_$buttonpref) configure -state disabled
        }
    } else {
        $w(markMenu) entryconfigure "Clear*" -state disabled
        $w(markMenu) entryconfigure "Mark*" -state normal
        foreach buttonpref {im tx} {
            $w(markClear_$buttonpref) configure -state disabled
            $w(markSet_$buttonpref) configure -state normal
        }
    }
}

###############################################################################
# Center the top line of the CDR in each window.
###############################################################################
proc center {} {
    global g
    global w

    if {! [info exists g(scrdiff,$g(pos))]} {return}
    #scan $g(scrdiff,$g(pos)) "%s %d %d %d %d %s" dummy s1 e1 s2 e2 dt
    foreach {dummy s1 e1 s2 e2 dt} $g(scrdiff,$g(pos)) { }

    # Window requested height in pixels
    set opix [winfo reqheight $w(LeftText)]
    # Window requested lines
    set olin [$w(LeftText) cget -height]
    # Current window height in pixels
    set npix [winfo height $w(LeftText)]

    # Visible lines
    set winlines [expr {$npix * $olin / $opix}]
    # Lines in diff
    set diffsize [max [expr {$e1 - $s1 + 1}] [expr {$e2 - $s2 + 1}]]

    if {$diffsize < $winlines} {
        set h [expr {($winlines - $diffsize) / 2}]
    } else {
        set h 2
    }

    set o [expr {$s1 - $h}]
    if {$o < 0} {
        set o 0
    }
    set n [expr {$s2 - $h}]
    if {$n < 0} {
        set n 0
    }

    $w(LeftText) mark set insert $s1.0
    $w(RightText) mark set insert $s2.0
    $w(LeftText) yview $o
    $w(RightText) yview $n
    catch {schedule-sync-line-heights}

    if {$g(showmerge)} {
        merge-center
    }
}

###############################################################################
# Change the state on all of the diff-sensitive buttons.
###############################################################################
proc buttons {{newstate "normal"}} {
    global w
    $w(combo) configure -state $newstate
    foreach buttonpref {im tx} {
        $w(prevDiff_$buttonpref) configure -state $newstate
        $w(nextDiff_$buttonpref) configure -state $newstate
        $w(firstDiff_$buttonpref) configure -state $newstate
        $w(lastDiff_$buttonpref) configure -state $newstate
        $w(centerDiffs_$buttonpref) configure -state $newstate
    }
}

###############################################################################
# Wipe the slate clean...
###############################################################################
proc wipe {} {
    debug-info "wipe ()"
    global g

    set g(diffReviewReady) 0
    set g(pos) 0
    set g(count) 0
    set g(diff) ""
    set g(currdiff) ""

    set g(delta,1) 0
    set g(delta,2) 0
}

###############################################################################
# Wipe all data and all windows
###############################################################################
proc wipe-window {} {
    debug-info "wipe-window ()"
    global g
    global w

    wipe

    foreach mod {Left Right} {
        $w(${mod}Text) configure -state normal
        $w(${mod}Text) tag remove [hltdiff_tag difftag] 1.0 end
        $w(${mod}Text) tag remove [hltdiff_tag currtag] 1.0 end
        $w(${mod}Text) tag remove [hltdiff_tag inlinetag] 1.0 end
        $w(${mod}Text) delete 1.0 end

        $w(${mod}Info) configure -state normal
        $w(${mod}Info) delete 1.0 end
        $w(${mod}CB) configure -state normal
        $w(${mod}CB) delete 1.0 end
    }

    catch {
        $w(mergeText) configure -state normal
        $w(mergeText) delete 1.0 end
        eval $w(mergeText) tag delete [$w(mergeText) tag names]
        $w(mergeText) configure -state disabled
    }

    if {[string length $g(destroy)] > 0} {
        eval $g(destroy)
        set g(destroy) ""
    }

    $w(combo) list delete 0 end
    buttons disabled

    diffmark clearall
    catch {unset g(linepad_from)}
    catch {unset g(linepad_to)}
}

###############################################################################
# Mark difference regions and build up the combobox
###############################################################################
proc mark-diffs {} {
    debug-info "mark-diffs ()"
    global g
    global w

    set numdiff [llength "$g(diff)"]

    set g(count) 0


    # ain't this clever? We want to update the display as soon as
    # we've marked enough diffs to fill the display so the user will
    # have the impression we're fast. But, we don't want this
    # code to slow us down too much, so we'll put the
    # code in a variable and delete it when its no longer needed.
    set hack {
        # for now, just pick a number out of thin air. Ideally
        # we'd compute the number of lines that are visible and
        # use that, but I'm too lazy today...
        if {$g(count) > 25} {
            update idletasks
            set hack {}
        }
    }

    foreach d $g(diff) {
        set result [extract $d]
        if {$result != ""} {
            incr g(count)
            set g(merge$g(count)) 1

            set g(pdiff,$g(count)) "$result"
            add-lines $g(count)

            $w(combo) list insert end [format "%-6d: %s" $g(count) $d]

            eval $hack
        }

    }

    remark-diffs
    return $g(count)
}

###############################################################################
# start a new diff from the popup dialog
###############################################################################
proc do-new-diff {} {
    debug-info "do-new-diff ()"
    global g
    global finfo

    if {![merge-confirm-abandon "Open a new comparison"]} {return}
    set oldFinfo [array get finfo]
    set oldG [array get g]
    set g(mergefileset) 0
    set g(mergefile) ""
    set finfo(pth,1) ""
    set finfo(pth,2) ""
    set finfo(tmp,1) 0
    set finfo(tmp,2) 0
    unset -nocomplain finfo(revision,1) finfo(revision,2)

    #foreach inf [lsort [array names finfo]] { debug-info "    $inf: \
      $finfo($inf)" }
    # Pop up the dialog to collect the args. Cancellation does not exit
    # the application or abandon the current comparison.
    if {![newDiffDialog] || [assemble-args] != 0} {
        # Failed revision retrieval can allocate owned temp files.
        # Retain their registration for cleanup without rebinding the
        # previously reviewed documents.
        set allocated {}
        if {[info exists g(tempfiles)]} {set allocated $g(tempfiles)}
        # Preserve Tk variable traces on existing array elements.
        foreach name [array names finfo] {
            if {![dict exists $oldFinfo $name]} {unset finfo($name)}
        }
        array set finfo $oldFinfo
        foreach name [array names g] {
            if {![dict exists $oldG $name]} {unset g($name)}
        }
        array set g $oldG
        foreach path $allocated {
            if {![info exists g(tempfiles)] || $path ni $g(tempfiles)} {lappend g(tempfiles) $path}
        }
        return
    }

    #foreach inf [lsort [array names finfo]] {
        #debug-info "    $inf: $finfo($inf)"
    #}

    set g(disableSyncing) 1 ;# turn off syncing until things settle down

    # remove all evidence of previous diff
    #wipe-window
    #update idletasks

    watch-cursor
    # do the diff (old draft already explicitly cleared above).
    if {[do-diff 1]} {move first 1 1}

    #debug-info "    ...restore-cursor from do-new-diff"
    restore-cursor

    #debug-info "    ...update-display from do-new-diff"
    update-display
    catch {unset g(disableSyncing)}
}

###############################################################################
# Remark difference regions...
###############################################################################
proc remark-diffs {} {
    debug-info "remark-diffs ()"
    global g
    global w
    global opts
    global pref

    # delete all known tags.
    if 0 {
      foreach window [list $w(LeftText) $w(LeftInfo) $w(LeftCB) $w(RightText) \
      $w(RightInfo) $w(RightCB)] {
        eval $window tag delete [$window tag names]
      }
      if {[winfo exists .merge]} {
        eval $window tag delete [$w(mergeText) tag names]
      }
    }

    # reconfigure all the tags based on the current options
    # first, the common tags:
    foreach tag {difftag currtag inlinetag deltag instag chgtag overlaptag} {
        foreach win [list $w(LeftText) $w(LeftInfo) $w(LeftCB) $w(RightText) \
          $w(RightInfo) $w(RightCB)] {
            set tname [hltdiff_tag $tag]
            if {[catch "$win tag configure $tname $opts($tag)"]} {
                do-error "Invalid settings for \"$pref($tag)\": \
                \n\n'$opts($tag)' is not a valid option string."
                eval "$win tag configure $tname $opts($tag)"
                return
            }
        }
    }

    # next, changebar-specific tags
    foreach widget [list $w(LeftCB) $w(RightCB)] {
        eval $widget tag configure [hltdiff_tag +] $opts(+)
        eval $widget tag configure [hltdiff_tag -] $opts(-)
        eval $widget tag configure [hltdiff_tag !] $opts(!)
        eval $widget tag configure [hltdiff_tag ?] $opts(?)
    }

    # ... and the merge text window
    if {[winfo exists .merge]} {
        foreach tag {difftag currtag} {
            set tname [hltdiff_tag $tag]
            eval $w(mergeText) tag configure $tname $opts($tag)
        }
    }

    # now, reapply the tags to all the diff regions
    for {set i 1} {$i <= $g(count)} {incr i} {
        set-tag $i difftag
        # add the inline annotation
        for {set j 0} {$j < $g(scrinline,$i)} {incr j} {
            foreach {side line startcol endcol} $g(scrinline,$i,$j) { }
            if {$side == "l"} {
                add-inline-tag $w(LeftText) inlinetag $line $startcol $endcol
            } else {
                add-inline-tag $w(RightText) inlinetag $line $startcol $endcol
            }
        }
    }

    # finally, reset the current diff
    set-tag $g(pos) currtag "" 0
}


###############################################################################
# Put up some informational text.
###############################################################################
proc show-info {message} {
    global g

    set g(statusInfo) $message
    update idletasks
}


###############################################################################
# Trace output, enabled by a global variable
###############################################################################
proc debug-info {message} {
    global g

    if {$g(debug)} {
        puts "$message"
    }
}

set currentColor "#ccd3f7";

set all_tags "#f0f583 #fd9f9f #aafba2 #a5f8f8 #f997f9 #faf496 $currentColor"; 



 proc K { x y } { set x }
proc lremove { listvar string } {
         upvar $listvar in
         foreach item [K $in [set in [list]]] {
                 if {[string equal $item $string]} { continue }
                 lappend in $item
         }
 }

proc hlt:relativize_path {baseFile path} {
    if {$baseFile eq ""} {return $path}
    if {[catch {set baseDir [file normalize [file dirname $baseFile]]}] ||
        [catch {set absPath [file normalize $path]}]} {return $path}
    set prefix "[string trimright $baseDir /]/"
    if {[string first $prefix $absPath] == 0} {
        set relative [string range $absPath [string length $prefix] end]
        if {$relative ne ""} {return $relative}
    }
    return $absPath
}
# Original token data and provenance are independent of a thumbnail,
# displayed filename or decoded note. Keep exact raw data in review.
proc hlt:rememberOriginal {atom pair sourceFile} {
    global hlt_atom_original hlt_atom_origin
    if {[llength $pair]!=2} {error "Unverified HLT original token"}
    set hlt_atom_original($atom) $pair
    if {$sourceFile ne ""} {set sourceFile [file normalize $sourceFile]}
    set hlt_atom_origin($atom) $sourceFile
}
proc hlt:atomOrigin {atom} {
    global hlt_atom_origin
    if {[info exists hlt_atom_origin($atom)]} {return $hlt_atom_origin($atom)}
    return ""
}
proc hlt:referenceToken {pair sourceFile saveTarget} {
    if {$saveTarget eq ""} {return $pair}
    if {$sourceFile ne "" && [file normalize [file dirname $sourceFile]] eq
        [file normalize [file dirname $saveTarget]]} {
        # Same-folder output needs no raw reference rewriting.
        return $pair
    }
    lassign $pair key val
    if {$key in {I M N F}} {
        set ref $val
    } elseif {$key in {C V G} && ![catch {llength $val} n] && $n==3} {
        set ref [lindex $val 2]
    } elseif {$key eq "EXT" && ![catch {llength $val} n] && $n==2} {
        set ref [lindex $val 0]
    } else {return $pair}
    if {$ref eq ""} {return $pair}
    if {[file pathtype $ref] ne "absolute"} {
        if {$sourceFile eq "" || [file pathtype $ref] ne "relative"} {return $pair}
        set ref [file normalize [file join [file dirname $sourceFile] $ref]]
    }
    set ref [hlt:relativize_path $saveTarget $ref]
    if {$key in {C V G}} {
        set val [lreplace $val 2 2 $ref]
    } elseif {$key eq "EXT"} {
        set val [lreplace $val 0 0 $ref]
    } else {set val $ref}
    return [list $key $val]
}
proc hlt:rebaseStream {stream sourceFile saveTarget} {
    if {$sourceFile eq "" || $saveTarget eq "" ||
        [file normalize [file dirname $sourceFile]] eq [file normalize [file dirname $saveTarget]]} {
        return $stream
    }
    if {[llength $stream]%2} {error "Unverified HLT stream; cannot rebase references"}
    set out {}
    foreach {key value} $stream {
        lappend out {*}[hlt:referenceToken [list $key $value] $sourceFile $saveTarget]
    }
    return $out
}

proc hlt:get_file_button_payload {btn} {
    global hlt_file_payload
    if {[info exists hlt_file_payload($btn)]} {
        return $hlt_file_payload($btn)
    }
    set cmd [$btn cget -command]
    if {[llength $cmd] < 3} {
        return ""
    }
    if {[lindex $cmd 0] ne "hlt:show_file_popup"} {
        return ""
    }
    return [list [lindex $cmd 1] [lindex $cmd 2] ""]
}

proc hlt:get_embedded_payload {btn} {
    global hlt_embedded_payload
    global hlt_embedded_token
    set cmd [$btn cget -command]
    if {[llength $cmd] < 3} {
        return ""
    }
    if {[lindex $cmd 0] ne "hlt:show_embedded_popup"} {
        return ""
    }
    if {![info exists hlt_embedded_payload($btn)]} {
        return ""
    }
    set tok ""
    if {[info exists hlt_embedded_token($btn)]} {
        set tok $hlt_embedded_token($btn)
    }
    return [list [lindex $cmd 2] $hlt_embedded_payload($btn) $tok]
}

proc hlt:file_token_from_payload {ftype fname tokenValue} {
    switch -- $ftype {
    C - V - G {
            set m1 ""
            set m2 ""
            if {[llength $tokenValue] >= 2} {
                set m1 [lindex $tokenValue 0]
                set m2 [lindex $tokenValue 1]
            }
            return [list $ftype [list $m1 $m2 $fname]]
        }
    default {
            return [list $ftype $fname]
        }
    }
}

proc hlt:embedded_token_from_payload {ftype data64 tokenValue} {
    switch -- $ftype {
    N {
            return [list EN $data64]
        }
    C - V - G {
            set m1 ""
            set m2 ""
            if {[llength $tokenValue] >= 2} {
                set m1 [lindex $tokenValue 0]
                set m2 [lindex $tokenValue 1]
            }
            if {$ftype eq "C"} {
                return [list EC [list $m1 $m2 $data64]]
            }
            if {$ftype eq "V"} {
                return [list EV [list $m1 $m2 $data64]]
            }
            return [list EG [list $m1 $m2 $data64]]
        }
    M {
            set ext "txt"
            if {[llength $tokenValue] >= 2} {
                set ext [lindex $tokenValue 1]
            }
            return [list EM [list M $ext $data64]]
        }
    default {
            set ext "txt"
            if {[llength $tokenValue] >= 2} {
                set ext [lindex $tokenValue 1]
            }
            return [list EF [list $ftype $ext $data64]]
        }
    }
}

# Shared lossless native material-atom export. Refuse an unmapped
# window/photo rather than silently discarding rich content.
proc hlt:atomToken {kind atom {saveTarget ""}} {
    global hlt_opaque_token hlt_atom_original hlt_img_token
    set origin [hlt:atomOrigin $atom]
    if {[info exists hlt_atom_original($atom)] && ($saveTarget eq "" || $origin ne "")} {
        return [hlt:referenceToken $hlt_atom_original($atom) $origin $saveTarget]
    }
    if {$kind eq "window" && [info exists hlt_opaque_token($atom)]} {
        return [hlt:referenceToken $hlt_opaque_token($atom) $origin $saveTarget]
    }
    if {$kind eq "image"} {
        if {[info exists hlt_img_token($atom)]} {
            return [hlt:referenceToken $hlt_img_token($atom) $origin $saveTarget]
        }
        set fpath ""
        catch {set fpath [$atom cget -file]}
        if {$fpath ne ""} {
            return [hlt:referenceToken [list I $fpath] $origin $saveTarget]
        }
        if {[catch {$atom data -format png} bytes]} {error "Unverified HLT image token"}
        return [list EI [binary encode base64 $bytes]]
    }
    if {$kind ne "window"} {error "Unrecognized HLT rich atom"}
    if {![catch {hlt:get_file_button_payload $atom} payload] && $payload ne ""} {
        lassign $payload ftype fname metadata
        return [hlt:referenceToken [hlt:file_token_from_payload $ftype $fname $metadata] $origin $saveTarget]
    }
    if {[info exists hlt_atom_original($atom)]} {return $hlt_atom_original($atom)}
    if {![catch {hlt:get_embedded_payload $atom} payload] && $payload ne ""} {
        lassign $payload ftype data metadata
        return [hlt:embedded_token_from_payload $ftype [binary encode base64 $data] $metadata]
    }
    error "Unverified HLT window token; rendered save refused"
}

# Same literal style vocabulary as the actual Spectral HLT editor.
proc hlt:tagOptions {} {
    return {-background -bgstipple -borderwidth -elide -fgstipple -font -foreground -justify -lmargin1 -lmargin2 -offset -overstrike -relief -rmargin -spacing1 -spacing2 -spacing3 -tabs -underline -wrap}
}
proc hlt:parseTagSpec {spec} {
    if {[catch {set n [llength $spec]}] || !$n || $n%2!=1 ||
        $n>1+2*[llength [hlt:tagOptions]]} {error "Invalid HLT tag specification"}
    set tag [lindex $spec 0]
    if {$tag eq "" || [string first \x00 $tag]>=0 || $tag eq "sel" || [string first hltdiff_ $tag]==0} {
        error "Invalid or reserved HLT tag name"
    }
    set seen {}
    foreach {option value} [lrange $spec 1 end] {
        if {$option ni [hlt:tagOptions] || $option in $seen || [string first \x00 $value]>=0} {
            error "Unsupported or repeated HLT tag option"
        }
        lappend seen $option
    }
    return $spec
}
proc hlt:configureTag {w spec} {
    $w tag configure {*}[hlt:parseTagSpec $spec]
}
proc hlt:tagSpecification {w tag} {
    set result [list $tag]
    foreach option [hlt:tagOptions] {
        set value [$w tag cget $tag $option]
        if {$value ne ""} {lappend result $option $value}
    }
    return $result
}
# Conflicting global definitions of the same tag must not silently
# take the last selected chunk's style on all other ranges.
proc hlt:validate_style_consistency {save} {
    if {[catch {hlt:documentMetadata $save} message]} {return [list 0 $message]}
    return [list 1 ""]
}
# Global HLT document settings and style definitions form a separate
# review channel. Do not inject invented material line coordinates.
# Retain ordered raw pairs for output, canonical option order for
# comparison, and first tag appearance order for Tk tag priority.
proc hlt:documentMetadata {save} {
    if {[llength $save]%2} {error "odd token count"}
    set pairs {};set defaults {};set styles {};set order {}
    foreach {key value} $save {
        if {$key in {BG DF}} {
            if {[dict exists $defaults $key] && [dict get $defaults $key] ne $value} {
                error "Conflicting document setting '$key'"
            }
            dict set defaults $key $value
            lappend pairs $key $value
        } elseif {$key in {P E}} {
            set spec [hlt:parseTagSpec $value]
            set tag [lindex $spec 0]
            if {![dict exists $styles $tag]} {dict set styles $tag {};lappend order $tag}
            foreach {option val} [lrange $spec 1 end] {
                if {[dict exists $styles $tag $option] && [dict get $styles $tag $option] ne $val} {
                    error "Conflicting style definitions for tag '$tag', option $option"
                }
                dict set styles $tag $option $val
            }
            lappend pairs $key $value
        }
    }
    set canonicalDefaults {}
    foreach key {BG DF} {
        if {[dict exists $defaults $key]} {lappend canonicalDefaults $key [dict get $defaults $key]}
    }
    set canonicalStyles {}
    foreach tag $order {
        set spec [list $tag]
        foreach option [hlt:tagOptions] {
            if {[dict exists $styles $tag $option]} {lappend spec $option [dict get $styles $tag $option]}
        }
        lappend canonicalStyles $spec
    }
    return [dict create pairs $pairs defaults $defaults styles $styles signature [list $canonicalDefaults $canonicalStyles]]
}
proc hlt:captureMetadata {path logical} {
    if {![hlt:is_file $path]} {
        return [dict merge [hlt:documentMetadata {}] [dict create kind plain error ""]]
    }
    if {[catch {set metadata [hlt:documentMetadata $logical]} message]} {
        return [dict merge [hlt:documentMetadata {}] [dict create kind hlt error $message]]
    }
    return [dict merge $metadata [dict create kind hlt error ""]]
}
proc hlt:metadataReviewPlan {inputs} {
    set state {}
    dict for {role snap} $inputs {
        dict set state $role [dict get $snap documentMetadata]
    }
    set left [dict get $state left]
    set right [dict get $state right]
    set ls [dict get $left signature]
    set rs [dict get $right signature]
    set different [expr {$ls ne $rs}]
    set choice left
    set conflict 0
    if {[dict get $left kind] eq "plain" && [dict get $right kind] eq "hlt"} {
        set choice right
    } elseif {$different && [dict get $left kind] eq "hlt" && [dict get $right kind] eq "hlt" && [dict exists $state ancestor]} {
        set base [dict get $state ancestor signature]
        if {$ls eq $base} {
            set choice right
        } elseif {$rs ne $base} {
            set conflict 1
        }
    }
    dict set state different $different
    dict set state conflict $conflict
    dict set state defaultChoice $choice
    return $state
}
proc hlt:metadataChanged {} {
    global g
    return [expr {[info exists g(hltDocumentMetadata)] && [dict get $g(hltDocumentMetadata) different]}]
}
proc hlt:metadataPending {} {
    global g
    return [expr {[info exists g(hltDocumentMetadata)] && [dict get $g(hltDocumentMetadata) conflict] && !$g(hltMetadataExplicit)}]
}
proc hlt:metadataStatus {} {
    global g
    if {![info exists g(hltDocumentMetadata)]} {
        set g(hltMetadataStatus) "No captured document metadata."
        return $g(hltMetadataStatus)
    }
    set choice $g(hltMetadataChoice)
    if {[hlt:metadataPending]} {
        set status "Unresolved document metadata conflict (provisional $choice). Choose left/right or accept edited raw metadata before Save."
    } elseif {[hlt:metadataChanged]} {
        set status "Document metadata differs. Selected: $choice."
    } else {
        set status "Document metadata agrees. Selected: $choice."
    }
    foreach role {left right ancestor} {
        if {[dict exists $g(hltDocumentMetadata) $role] && [dict get $g(hltDocumentMetadata) $role error] ne ""} {
            set status "Unverified $role document metadata; inspect raw evidence and recompute."
            break
        }
    }
    set g(hltMetadataStatus) $status
    return $status
}
proc hlt:verifyMetadataEvidence {} {
    global g
    foreach role {left right ancestor} {
        if {[dict exists $g(hltDocumentMetadata) $role] && [dict get $g(hltDocumentMetadata) $role error] ne ""} {
            error "Unverified $role document metadata: [dict get $g(hltDocumentMetadata) $role error]"
        }
    }
}
proc hlt:metadataRequireResolution {} {
    if {[hlt:metadataPending]} {
        error "Resolve the document metadata conflict explicitly: choose left/right or accept the reviewed raw metadata."
    }
}
proc hlt:chosenMetadata {} {
    global g
    hlt:verifyMetadataEvidence
    if {$g(hltMetadataChoice) eq "raw"} {return $g(hltMetadataManual)}
    return [dict get $g(hltDocumentMetadata) $g(hltMetadataChoice) pairs]
}
# Add selected document metadata once. Keep any new used style
# definitions required by material chunks. Conflicting definitions
# deliberately remain visible in raw output, and the style guard
# prohibits saving until explicitly corrected. Skip only redundant
# definitions, never an unknown/material record.
proc hlt:attachMetadata {preamble material} {
    set seen [dict get [hlt:documentMetadata $preamble] styles]
    set out $preamble
    foreach {key value} $material {
        if {$key in {BG DF}} continue
        if {$key in {P E}} {
            set spec [hlt:parseTagSpec $value]
            set tag [lindex $spec 0]
            set redundant [dict exists $seen $tag]
            if {!$redundant} {dict set seen $tag {}}
            foreach {option val} [lrange $spec 1 end] {
                if {![dict exists $seen $tag $option]} {
                    dict set seen $tag $option $val
                    set redundant 0
                } elseif {[dict get $seen $tag $option] ne $val} {
                    set redundant 0
                }
            }
            if {$redundant} continue
        }
        lappend out $key $value
    }
    return $out
}
# Whole-left material can retain exact tokens, including empty and
# zero-width material, without the old line-chunk fallback. Carry
# only definitions actually referenced by those material spans.
proc hlt:wholeMaterial {save} {
    set used {}
    foreach {key value} $save {
        if {$key in {S /S}} {dict set used $value 1}
    }
    set result {}
    foreach {key value} $save {
        if {$key in {BG DF}} continue
        if {$key in {P E} && ![dict exists $used [lindex [hlt:parseTagSpec $value] 0]]} continue
        lappend result $key $value
    }
    return $result
}
# Document-level choices are independent from material diff
# choices. A cancelled replacement restores the earlier decision.
proc merge-select-document-metadata {choice} {
    global g w
    if {![merge-is-hlt-mode] || $choice ni {left right raw}} {return 0}
    if {[catch {hlt:verifyReviewInputs;hlt:verifySideDrafts;hlt:verifyMetadataEvidence} msg]} {
        do-error "Cannot select document metadata: $msg"
        return 0
    }
    if {![merge-rendered-can-replace]} {return 0}
    if {$choice eq "raw"} {
        if {[catch {
            set raw [$w(mergeText) get 1.0 end-1c]
            lassign [hlt:validate_span_structure $raw] ok msg
            if {!$ok} {error $msg}
            set metadata [hlt:documentMetadata $raw]
        } msg]} {
            do-error "Cannot accept raw metadata: $msg"
            return 0
        }
        if {[tk_messageBox -type yesno -icon question -default no -title "Accept reviewed raw metadata?" -message "Use the document settings and style definitions in the current raw draft? The raw draft itself will stay unchanged."] ne "yes"} {return 0}
        if {[catch {
            hlt:verifyReviewInputs;hlt:verifySideDrafts
            if {[$w(mergeText) get 1.0 end-1c] ne $raw || ![merge-rendered-can-replace]} {error "Draft changed during metadata confirmation."}
        } msg]} {do-error $msg;return 0}
        set g(hltMetadataManual) [dict get $metadata pairs]
        set g(hltMetadataChoice) raw
        set g(hltMetadataExplicit) 1
        set g(mergeChoiceTouched) 1
        hlt:metadataStatus
        return 1
    }
    set oldChoice $g(hltMetadataChoice)
    set oldExplicit $g(hltMetadataExplicit)
    set g(hltMetadataChoice) $choice
    set g(hltMetadataExplicit) 1
    set failed [catch {set accepted [merge-refresh-hlt-text]} msg]
    if {$failed || !$accepted} {
        set g(hltMetadataChoice) $oldChoice
        set g(hltMetadataExplicit) $oldExplicit
        hlt:metadataStatus
        if {$failed} {do-error "Cannot rebuild document metadata selection: $msg"}
        return 0
    }
    set g(mergeChoiceTouched) 1
    hlt:metadataStatus
    return 1
}
proc merge-inspect-document-metadata {} {
    global g
    if {![info exists g(hltDocumentMetadata)]} {return}
    set path .mergeMetadata
    catch {destroy $path}
    toplevel $path
    wm title $path "Captured HLT document metadata"
    text $path.text -width 90 -height 22 -wrap word
    scrollbar $path.sb -command [list $path.text yview]
    $path.text configure -yscrollcommand [list $path.sb set]
    pack $path.sb -side right -fill y
    pack $path.text -side top -expand 1 -fill both
    foreach role {left right ancestor} {
        if {![dict exists $g(hltDocumentMetadata) $role]} continue
        set evidence [dict get $g(hltDocumentMetadata) $role]
        $path.text insert end "[string totitle $role] ([dict get $evidence kind])\n"
        if {[dict get $evidence error] ne ""} {
            $path.text insert end "Unverified: [dict get $evidence error]\n"
        } elseif {![llength [dict get $evidence pairs]]} {
            $path.text insert end "(no document settings or tag definitions)\n"
        } else {
            foreach {key value} [dict get $evidence pairs] {
                $path.text insert end "[list $key $value]\n"
            }
        }
        $path.text insert end "\n"
    }
    $path.text configure -state disabled
    button $path.close -text Close -command [list destroy $path]
    pack $path.close -side bottom
}


# Fresh native restore starts from the tool's own configured defaults,
# not the previous document's BG/DF or style definitions. The
# comparison's hltdiff_* alignment/navigation and native attachment
# tags remain internal and are not deleted as document styles.
proc hlt:resetRenderedStyles {widget} {
    global g opts
    if {![info exists g(hltRenderDefaults,$widget)]} {
        set g(hltRenderDefaults,$widget) [dict create -background [$widget cget -background] -font [$widget cget -font]]
    }
    set defaults $g(hltRenderDefaults,$widget)
    # Preferences are local widget option data. Only read these two
    # literal options; never evaluate the configuration string.
    if {[info exists opts(textopt)] && ![catch {llength $opts(textopt)} n] && $n%2==0} {
        foreach {option val} $opts(textopt) {
            if {$option in {-background -font}} {dict set defaults $option $val}
        }
    }
    foreach tag [$widget tag names] {
        if {$tag eq "sel" || [hltdiff_is_internal_tag $tag]} continue
        $widget tag delete $tag
    }
    $widget configure -background [dict get $defaults -background] -font [dict get $defaults -font]
}
proc hlt:materialTokens {stream} {
    if {[llength $stream]%2} {error "Odd rendered material token count."}
    set out {}
    foreach {key value} $stream {
        if {$key ni {BG DF P E}} {lappend out $key $value}
    }
    return $out
}
# hlt:save is a slice/material serializer. Whole guarded rendered
# evidence independently records every native user tag definition in
# native priority order, including tags without active text ranges.
# Internal visual padding/navigation/image tags never become styles.
proc hlt:renderedSerialization {widget path} {
    set saved [hlt:save $widget 1.0 end savingToFile $path]
    set metadata [list BG [$widget cget -background] DF [$widget cget -font]]
    set seen {}
    foreach tag [$widget tag names] {
        if {$tag eq "sel" || [hltdiff_is_internal_tag $tag]} continue
        if {[dict exists $seen $tag]} {error "Duplicate native style tag identity."}
        dict set seen $tag 1
        lappend metadata P [hlt:tagSpecification $widget $tag]
    }
    set material [hlt:materialTokens $saved]
    foreach {key val} $material {
        if {$key in {S /S} && ![dict exists $seen $val]} {
            error "Native material span has no captured style definition: '$val'"
        }
    }
    set candidate [concat $metadata $material]
    hlt:documentMetadata $candidate
    return $candidate
}
proc hlt:nativeStyleSpec {tag options} {
    set spec [list $tag]
    foreach option [hlt:tagOptions] {
        if {[dict exists $options $option]} {lappend spec $option [dict get $options $option]}
    }
    return $spec
}
# Three authorities: original reviewed raw document, its complete
# native rendered evidence, and edited native evidence. Native
# defaults/normalization never overwrite unchanged original metadata.
# Only actual observed changes may update the corresponding raw
# settings. No repeated native priority change is guessed: the raw
# metadata inspector is the explicit fallback for priority edits.
proc hlt:reconcileRenderedMetadata {original before after} {
    set rawMeta [hlt:documentMetadata $original]
    set oldMeta [hlt:documentMetadata $before]
    set newMeta [hlt:documentMetadata $after]
    set material [hlt:materialTokens $after]
    if {[dict get $oldMeta signature] eq [dict get $newMeta signature]} {
        return [concat [dict get $rawMeta pairs] $material]
    }
    set rawStyles [dict get $rawMeta styles]
    set oldStyles [dict get $oldMeta styles]
    set newStyles [dict get $newMeta styles]
    set oldCommon {};set newCommon {};set sawNew 0
    foreach tag [dict keys $oldStyles] {
        if {[dict exists $newStyles $tag]} {lappend oldCommon $tag}
    }
    foreach tag [dict keys $newStyles] {
        if {[dict exists $oldStyles $tag]} {
            lappend newCommon $tag
            if {$sawNew} {error "Native tag priority changed; edit the ordered raw metadata explicitly."}
        } else {set sawNew 1}
    }
    if {$oldCommon ne $newCommon} {error "Native tag priority changed; edit the ordered raw metadata explicitly."}

    # Dict values are exact native options observed before/after;
    # normalize option order only for comparison, never raw rebuild
    # of unchanged definitions. A deleted native tag is an observed
    # deletion (not merely absence of spans because all tags captured).
    set changedTags {}
    foreach tag [lsort -unique [concat [dict keys $oldStyles] [dict keys $newStyles]]] {
        set oldExists [dict exists $oldStyles $tag]
        set newExists [dict exists $newStyles $tag]
        if {$oldExists && !$newExists} {dict set changedTags $tag {};continue}
        if {!$newExists} continue
        set oldOptions {}
        if {$oldExists} {set oldOptions [dict get $oldStyles $tag]}
        set newOptions [dict get $newStyles $tag]
        if {$oldExists && [hlt:nativeStyleSpec $tag $oldOptions] eq [hlt:nativeStyleSpec $tag $newOptions]} continue
        # Preserve untouched literal raw options. Only observed native
        # per-option differences update/remove that option.
        set options {}
        if {[dict exists $rawStyles $tag]} {set options [dict get $rawStyles $tag]}
        foreach option [hlt:tagOptions] {
            set oldHas [dict exists $oldOptions $option]
            set newHas [dict exists $newOptions $option]
            if {$oldHas && !$newHas} {
                dict unset options $option
            } elseif {$newHas && (!$oldHas || [dict get $oldOptions $option] ne [dict get $newOptions $option])} {
                dict set options $option [dict get $newOptions $option]
            }
        }
        dict set changedTags $tag [list P [hlt:nativeStyleSpec $tag $options]]
    }

    set oldDefaults [dict get $oldMeta defaults]
    set newDefaults [dict get $newMeta defaults]
    set changedDefaults {}
    foreach key {BG DF} {
        set oldHas [dict exists $oldDefaults $key];set newHas [dict exists $newDefaults $key]
        if {$oldHas== $newHas && (!$oldHas || [dict get $oldDefaults $key] eq [dict get $newDefaults $key])} continue
        if {$newHas} {
            dict set changedDefaults $key [list $key [dict get $newDefaults $key]]
        } else {
            error "Native document setting '$key' disappeared; resolve in raw metadata."
        }
    }
    set preamble {};set consumedTags {};set consumedDefaults {}
    foreach {key val} [dict get $rawMeta pairs] {
        if {$key in {BG DF} && [dict exists $changedDefaults $key]} {
            if {![dict exists $consumedDefaults $key]} {
                lappend preamble {*}[dict get $changedDefaults $key]
                dict set consumedDefaults $key 1
            }
        } elseif {$key in {P E} && [dict exists $changedTags [lindex $val 0]]} {
            set tag [lindex $val 0]
            if {![dict exists $consumedTags $tag]} {
                lappend preamble {*}[dict get $changedTags $tag]
                dict set consumedTags $tag 1
            }
        } else {
            lappend preamble $key $val
        }
    }
    foreach key {BG DF} {
        if {[dict exists $changedDefaults $key] && ![dict exists $consumedDefaults $key]} {
            lappend preamble {*}[dict get $changedDefaults $key]
        }
    }
    # New explicit native definitions are appended in actual native
    # order. If an implicit existing tag now has a definition, its
    # position may be earlier than another raw-defined tag: refuse
    # rather than silently change global rendering priority.
    foreach tag [dict keys $newStyles] {
        if {[dict exists $changedTags $tag] && ![dict exists $consumedTags $tag]} {
            lappend preamble {*}[dict get $changedTags $tag]
        }
    }
    set actualOrder {}
    set expectedOrder {}
    set resultMeta [hlt:documentMetadata $preamble]
    foreach tag [dict keys [dict get $resultMeta styles]] {
        if {[dict exists $newStyles $tag]} {lappend actualOrder $tag}
    }
    foreach tag [dict keys $newStyles] {
        if {[dict exists [dict get $resultMeta styles] $tag]} {lappend expectedOrder $tag}
    }
    if {$actualOrder ne $expectedOrder} {
        error "New rendered style definition would change raw tag priority; edit ordered raw metadata explicitly."
    }
    set candidate [concat $preamble $material]
    hlt:documentMetadata $candidate
    lassign [hlt:validate_span_structure $candidate] ok msg
    if {!$ok} {error $msg}
    return $candidate
}

proc hlt:save {w args} {
    global hlt_unverified_render
    if {[info exists hlt_unverified_render($w)]} {error "Unverified rendered HLT; keep original/raw evidence."}
    set start 1.0
    set end end
    set savingToFile 0
    set saveTarget ""

    if {[llength $args] >= 2 && [lindex $args 0] ne "savingToFile"} {
        set start [lindex $args 0]
        set end [lindex $args 1]
    }
    for {set i 0} {$i < [llength $args]} {incr i} {
        set a [lindex $args $i]
        if {$a eq "savingToFile"} {
            set savingToFile 1
            if {$i + 1 < [llength $args]} {
                set saveTarget [lindex $args [expr {$i + 1}]]
            }
        }
    }

    set tags {}
    set active {}
    set save {}
    set full [expr {[$w index $start] eq [$w index 1.0] && [$w index $end] eq [$w index end]}]
    if {[$w index $end] eq [$w index end]} {set end [$w index end-1c]}
    set dump [$w dump -all $start $end]

    if {$full} {
        lappend save BG [$w cget -background]
        lappend save DF [$w cget -font]
    }

    foreach {key value index} $dump {
        switch -- $key {
        tagoff {
                if {[hltdiff_is_internal_tag $value] || $value eq "sel"} {
                    continue
                }
                if {[lsearch -exact $tags $value]<0} {
                    lappend tags $value
                    lappend save P [hlt:tagSpecification $w $value]
                }
                set pos [lsearch -exact $active $value]
                if {$pos<0} {error "Unverified tag end in rendered HLT slice"}
                set active [lreplace $active $pos $pos]
                lappend save /S $value
            }
        tagon {
                if {[hltdiff_is_internal_tag $value] || $value eq "sel"} {continue}
                if {[lsearch -exact $tags $value]<0} {
                    lappend tags $value
                    lappend save P [hlt:tagSpecification $w $value]
                }
                if {$value in $active} {error "Repeated active rendered HLT tag"}
                lappend active $value
                lappend save S $value
            }
        text {
                lappend save T $value
            }
        image - window {
                set target [expr {$savingToFile ? $saveTarget : ""}]
                lappend save {*}[hlt:atomToken $key $value $target]
            }
        default {
                # ignore other dump item types
            }
        }
    }
    foreach tag [lreverse $active] {lappend save /S $tag}
    return $save
}

# Tk Text tag ranges may cross; they are not an HTML nesting stack.
# Whole canonical output closes all tags, while a legacy editor
# stream may intentionally retain a tag through end of source.
proc hlt:validate_span_structure {save {allowOpen 0}} {
    if {[catch {set n [llength $save]} err]} {return [list 0 "parse error: $err"]}
    if {$n%2} {return [list 0 "odd token count"]}
    set active {};set pos 0
    foreach {key value} $save {
        incr pos
        switch -- $key {
            S {
                if {$value eq "" || $value in $active || $value eq "sel" || [string first hltdiff_ $value]==0} {
                    return [list 0 "duplicate/empty/reserved tag start at pair $pos"]
                }
                lappend active $value
            }
            /S {
                set idx [lsearch -exact $active $value]
                if {$idx<0} {return [list 0 "unmatched /S for tag '$value' at pair $pos"]}
                set active [lreplace $active $idx $idx]
            }
        }
    }
    if {!$allowOpen && [llength $active]} {return [list 0 "unclosed span tags: [join $active {, }]"]}
    return [list 1 ""]
}
proc hlt:heal_span_structure {save} {
    # Only unambiguous end-of-document closure is allowed. Never
    # trim an odd token, fabricate an opener, or truncate a valid
    # crossing range merely to fit a nesting stack.
    lassign [hlt:validate_span_structure $save 1] ok msg
    if {!$ok} {return [list $save [list "not healed: $msg"]]}
    set active {};set fixes {}
    foreach {key val} $save {
        if {$key eq "S"} {lappend active $val}
        if {$key eq "/S"} {
            set i [lsearch -exact $active $val]
            set active [lreplace $active $i $i]
        }
    }
    set healed $save
    foreach tag [lreverse $active] {
        lappend healed /S $tag
        lappend fixes "closed '$tag' at document end"
    }
    return [list $healed $fixes]
}

proc hlt:restore {w save args} \
{   
    global all_tags hlt_unverified_render
    set hlt_unverified_render($w) 1
    lassign [hlt:validate_span_structure $save 1] span_ok span_msg
    if {!$span_ok} {error "corrupt hlt stream (span structure): $span_msg"}
    # Literal style preflight before clearing or populating widget.
    foreach {key value} $save {if {$key in {P E}} {hlt:parseTagSpec $value}}

    set loadingFromFile 0
    set sourceFile ""
    if {[llength $args] == 0} {
        $w delete 1.0 end
    }
    for {set i 0} {$i < [llength $args]} {incr i} {
        set a [lindex $args $i]
        if {$a eq "loadingFromFile"} {
            set loadingFromFile 1
            if {$i + 1 < [llength $args]} {
                set sourceFile [lindex $args [expr {$i + 1}]]
                incr i
            }
        }
    }

    if {[catch {
        set initial_pos [$w index insert]
        set in_tag {}
        set full_text ""
        set pic_offset 0
        array set pic_offset_at_spanstart {}

        foreach pass {1 2} {
            set this_pos $initial_pos
            if {$pass == 2} {
                if {$w == ".t"} {
                    $w insert $this_pos ""
                    $w fastinsert $this_pos $full_text
                } else {
                    $w insert $this_pos $full_text
                }
            }

            foreach {key value} $save {
                switch -- $key {
                    E - P {
                        if {$pass == 1} {hlt:configureTag $w $value}
                    }
                    DF {
                        if {$pass == 1} {
                            $w configure -font $value
                        }
                    }
                    BG {
                        if {$pass == 2} {
                            $w configure -background $value
                        }
                    }
                    T {
                        if {$pass == 1} {
                            append full_text $value
                        } else {
                            set this_pos [$w index "$this_pos + [string length $value] char"]
                        }
                    }
                    S {
                        if {$pass == 2} {
                            if {[lsearch -exact $all_tags $value] == -1} {
                                lappend all_tags $value
                            }
                            set tag($value) $this_pos
                            set pic_offset_at_spanstart($value) $pic_offset
                            if {[lsearch -exact $in_tag $value] == -1} {
                                lappend in_tag $value
                            }
                        }
                    }
                    /S {
                        if {$pass == 2} {
                            set from $initial_pos
                            set startoffset 0
                            catch {set from $tag($value)}
                            catch {set startoffset $pic_offset_at_spanstart($value)}
                            $w tag add $value "$from + $startoffset char" "$this_pos + $pic_offset char"
                            lremove in_tag $value
                        }
                    }
                    I {
                        if {$pass == 2} {
                            set fname $value
                            if {$loadingFromFile} {set fname [hlt:resolve_path $sourceFile $fname]}
                            set pair [list I $value]
                            if {![hlt:insert_image_file $w [$w index "$this_pos + $pic_offset char"] $fname $pair $sourceFile]} {
                                hlt:insert_opaque_button $w [$w index "$this_pos + $pic_offset char"] $pair $sourceFile "Missing or unreadable image"
                            }
                            incr pic_offset 1
                        }
                    }
                    EI - EN - EC - EV - EG - EM - EF {
                        if {$pass == 2} {
                            set at [$w index "$this_pos + $pic_offset char"]
                            if {$key eq "EI"} {
                                hlt:insert_image_record $w $at $value $sourceFile
                            } else {
                                hlt:insert_embedded_record $w $at $key $value $sourceFile
                            }
                            incr pic_offset 1
                        }
                    }
                    N - F - M - C - V - G {
                        if {$pass == 2} {
                            set pair [list $key $value]
                            set metadata ""
                            if {$key in {C V G}} {
                                if {[catch {llength $value} n] || $n!=3} {
                                    hlt:insert_opaque_button $w [$w index "$this_pos + $pic_offset char"] $pair $sourceFile "Invalid reference metadata"
                                    incr pic_offset 1
                                    continue
                                }
                                set fname [lindex $value 2]
                                set metadata $value
                            } else {set fname $value}
                            if {$loadingFromFile} {set fname [hlt:resolve_path $sourceFile $fname]}
                            hlt:insert_file_button $w [$w index "$this_pos + $pic_offset char"] $key $fname $metadata $pair $sourceFile
                            incr pic_offset 1
                        }
                    }
                    default {
                        # EXT and future/opaque tokens are inert
                        # review atoms. Their exact data survives
                        # rendered-to-raw save and segment export.
                        if {$pass == 2} {
                            hlt:insert_opaque_button $w [$w index "$this_pos + $pic_offset char"] [list $key $value] $sourceFile "Opaque HLT record"
                            incr pic_offset 1
                        }
                    }
                }
            }

            if {$pass == 2} {
                foreach atag $in_tag {
                    set from $initial_pos
                    set startoffset 0
                    catch {set from $tag($atag)}
                    catch {set startoffset $pic_offset_at_spanstart($atag)}
                    $w tag add $atag "$from + $startoffset char" "$this_pos + $pic_offset char"
                }
            }
        }

    } msg]} {
        error "$msg : incomplete/corrupt rendered content"
    }
    unset -nocomplain hlt_unverified_render($w)
}

set hlt_widget_seq 0
array set hlt_file_payload {}
array set hlt_embedded_payload {}
array set hlt_embedded_token {}
array set hlt_img_keep {}
array set hlt_img_token {}
array set hlt_opaque_token {}
array set hlt_atom_original {}
array set hlt_atom_origin {}
array set hlt_img_popup {}
array set hlt_projection_collisions {}

proc hltdiff_tag {tag} {
    array set map {
        difftag hltdiff_difftag
        currtag hltdiff_currtag
        inlinetag hltdiff_inlinetag
        deltag hltdiff_deltag
        instag hltdiff_instag
        chgtag hltdiff_chgtag
        overlaptag hltdiff_overlaptag
        + hltdiff_plus
        - hltdiff_minus
        ! hltdiff_bang
        ? hltdiff_q
    }
    if {[info exists map($tag)]} {
        return $map($tag)
    }
    return $tag
}

proc hltdiff_is_internal_tag {tag} {
    global hlt_img_popup
    return [expr {[string first "hltdiff_" $tag] == 0 || [info exists hlt_img_popup($tag)]}]
}

proc hlt:is_file {fname} {
    if {[regexp -nocase {\.hlt$} $fname]} {return 1}
    set origin [hlt:revisionContext $fname]
    return [expr {$origin ne "" && [regexp -nocase {\.hlt$} [dict get $origin locator]]}]
}
# Historical provenance belongs only to the successful bound
# physical input, never inferred from a title or temp directory.
# ClearCase predecessor paths can be revision numbers rather than
# .hlt captures, so their original locator defines the type.
proc hlt:revisionContext {path} {
    global finfo
    set found {}
    foreach i {1 2} {
        if {![info exists finfo(revision,$i)] || ![info exists finfo(pth,$i)] ||
            ![info exists finfo(tmp,$i)] || !$finfo(tmp,$i)} continue
        set origin $finfo(revision,$i)
        if {[catch {
            set physical [file normalize $path]
            set bound [file normalize $finfo(pth,$i)]
        }]} continue
        if {$physical eq $bound && $physical eq [dict get $origin physical]} {
            if {$found ne "" && $found ne $origin} {error "Ambiguous historical provenance for a shared physical input."}
            set found $origin
        }
    }
    return $found
}
# HLT file-based tokens refer to data outside the versioned blob.
# Historical reference content is not proved by a current worktree
# file nor by a similarly named file beside a temporary capture.
proc hlt:historicalPathTokens {stream} {
    if {[catch {llength $stream} count] || $count%2} {return {malformed}}
    set keys {}
    foreach {key value} $stream {
        if {$key in {I M N F C V G EXT}} {lappend keys $key}
    }
    return [lsort -unique $keys]
}
proc hlt:historicalReviewBlocked {} {
    global g
    if {![info exists g(hltReviewInputs)]} {return 0}
    dict for {role snap} $g(hltReviewInputs) {
        if {[dict exists $snap historicalPathTokens] && [llength [dict get $snap historicalPathTokens]]} {return 1}
        if {[dict exists $snap revisionContext]} {
            set captured [dict get $snap revisionContext]
            set live [hlt:revisionContext [dict get $snap path]]
            if {$captured ne $live && ($captured ne "" || $live ne "")} {return 1}
        }
    }
    return 0
}

proc hlt:read_utf8_file {fname} {
    set fp [open [file normalize $fname] r]
    fconfigure $fp -encoding utf-8
    set cont [read $fp]
    close $fp
    return $cont
}

proc hlt:write_utf8_file {fname data} {
    set fp [open [file normalize $fname] w]
    fconfigure $fp -encoding utf-8
    puts -nonewline $fp $data
    close $fp
}

proc hlt:resolve_path {sourceFile path} {
    if {$sourceFile eq "" || [file pathtype $path] eq "absolute"} {
        return $path
    }
    return [file normalize [file join [file dirname $sourceFile] $path]]
}

proc hlt:popup_text {title txt} {
    global hlt_widget_seq
    set win ".hltpopup[incr hlt_widget_seq]"
    toplevel $win
    wm title $win $title
    text $win.t -wrap word -yscrollcommand [list $win.sb set] -font {Courier 10}
    scrollbar $win.sb -command [list $win.t yview]
    pack $win.sb -side right -fill y
    pack $win.t -side left -fill both -expand 1
    $win.t insert 1.0 $txt
    $win.t configure -state disabled
}

proc hlt:show_file_popup {ftype fname} {
    if {[file exists $fname]} {
        set txt [hlt:read_utf8_file $fname]
        hlt:popup_text "$ftype $fname" $txt
    } else {
        hlt:popup_text "$ftype missing" "Referenced file not found:\n$fname"
    }
}

proc hlt:show_embedded_popup {btn ftype} {
    global hlt_embedded_payload
    set txt ""
    catch {set txt $hlt_embedded_payload($btn)}
    hlt:popup_text "$ftype embedded" $txt
}

proc hlt:image_target_height {w} {
    set font [$w cget -font]
    set linespace [font metrics $font -linespace]
    if {$linespace < 1} {
        set linespace 14
    }
    return $linespace
}

proc hlt:image_thumbnail {img targetHeight} {
    set h [image height $img]
    set thumb [image create photo]
    if {$targetHeight > 0 && $h > $targetHeight} {
        set subsample [expr {int(ceil(double($h) / double($targetHeight)))}]
        if {$subsample < 1} {
            set subsample 1
        }
        $thumb copy $img -subsample $subsample $subsample
    } else {
        $thumb copy $img
    }
    return $thumb
}

proc hlt:show_image_popup {img title} {
    global hlt_widget_seq
    global hlt_img_keep

    set win ".hltimagepopup[incr hlt_widget_seq]"
    toplevel $win
    wm title $win $title
    set hlt_img_keep($win) $img

    canvas $win.c -xscrollcommand [list $win.x set] -yscrollcommand [list $win.y set]
    scrollbar $win.x -orient horizontal -command [list $win.c xview]
    scrollbar $win.y -orient vertical -command [list $win.c yview]
    grid $win.c -row 0 -column 0 -sticky nsew
    grid $win.y -row 0 -column 1 -sticky ns
    grid $win.x -row 1 -column 0 -sticky ew
    grid rowconfigure $win 0 -weight 1
    grid columnconfigure $win 0 -weight 1

    set iw [image width $img]
    set ih [image height $img]
    $win.c create image 0 0 -anchor nw -image $img
    $win.c configure -scrollregion [list 0 0 $iw $ih]
    set ww [expr {$iw > 1000 ? 1000 : $iw}]
    set wh [expr {$ih > 800 ? 800 : $ih}]
    if {$ww < 200} {
        set ww 200
    }
    if {$wh < 150} {
        set wh 150
    }
    wm geometry $win "${ww}x${wh}"
}

proc hlt:show_image_at {widget x y} {
    global hlt_img_popup
    set index [$widget index "@$x,$y"]
    foreach tag [lreverse [$widget tag names $index]] {
        if {[info exists hlt_img_popup($tag)]} {
            hlt:show_image_popup {*}$hlt_img_popup($tag)
            return
        }
    }
}
proc hlt:insert_thumbnail_image {w pos img title token {original {}} {sourceFile ""}} {
    global hlt_widget_seq hlt_img_keep hlt_img_token hlt_img_popup
    set thumb ""
    try {
        set target [hlt:image_target_height $w]
        set thumb [hlt:image_thumbnail $img $target]
        set idx [$w index $pos]
        set tag "hlt_image_[incr hlt_widget_seq]"
        set native [$w image create $idx -image $thumb]
        $w tag add $tag $idx "$idx + 1c"
        $w tag bind $tag <Double-Button-1> {hlt:show_image_at %W %x %y; break}
        lappend hlt_img_keep($w) $img $thumb
        set hlt_img_token($native) $token
        set hlt_img_popup($tag) [list $img $title]
        if {$original ne ""} {hlt:rememberOriginal $native $original $sourceFile}
    } on error {message options} {
        if {$thumb ne ""} {catch {image delete $thumb}}
        catch {image delete $img}
        return -options $options $message
    }
    return 1
}

proc hlt:insert_file_button {w pos ftype fname {tokenValue ""} {original {}} {sourceFile ""}} {
    global hlt_widget_seq hlt_file_payload
    set btn "${w}.hltbtn[incr hlt_widget_seq]"
    button $btn -text $ftype -relief flat -padx 0 -pady 0 -font {Consolas 10} -background #ccd3f7 -activebackground #a78737 -command [list hlt:show_file_popup $ftype $fname]
    try {
        $w window create $pos -window $btn
        set hlt_file_payload($btn) [list $ftype $fname $tokenValue]
        if {$original ne ""} {hlt:rememberOriginal $btn $original $sourceFile}
    } on error {message options} {
        catch {destroy $btn}
        unset -nocomplain hlt_file_payload($btn)
        return -options $options $message
    }
    return 1
}
proc hlt:insert_embedded_button {w pos ftype data {tokenValue ""} {original {}} {sourceFile ""}} {
    global hlt_widget_seq hlt_embedded_payload hlt_embedded_token
    set btn "${w}.hltbtn[incr hlt_widget_seq]"
    button $btn -text $ftype -relief flat -padx 0 -pady 0 -font {Consolas 10} -background #ccd3f7 -activebackground #a78737 -command [list hlt:show_embedded_popup $btn $ftype]
    try {
        $w window create $pos -window $btn
        set hlt_embedded_payload($btn) $data
        set hlt_embedded_token($btn) $tokenValue
        if {$original ne ""} {hlt:rememberOriginal $btn $original $sourceFile}
    } on error {message options} {
        catch {destroy $btn}
        unset -nocomplain hlt_embedded_payload($btn) hlt_embedded_token($btn)
        return -options $options $message
    }
    return 1
}
proc hlt:show_opaque_popup {btn reason} {
    global hlt_opaque_token
    if {![info exists hlt_opaque_token($btn)]} {return}
    set value $hlt_opaque_token($btn)
    set preview $value
    if {[string length $preview]>8192} {
        set preview "[string range $preview 0 8191]\n... (full raw token retained)"
    }
    hlt:popup_text "Opaque HLT record" "$reason\n\n$preview"
}
proc hlt:insert_opaque_button {w pos pair sourceFile reason} {
    global hlt_widget_seq hlt_opaque_token
    set btn "${w}.hltbtn[incr hlt_widget_seq]"
    set label [string map [list "\n" " " "\r" " " "\t" " "] [lindex $pair 0]]
    set label [string range $label 0 29]
    button $btn -text "Opaque:$label" -relief flat -padx 1 -pady 0 -font {Consolas 10} -background #fff1c7 -activebackground #e2c06b -command [list hlt:show_opaque_popup $btn $reason]
    try {
        $w window create $pos -window $btn
        set hlt_opaque_token($btn) $pair
        hlt:rememberOriginal $btn $pair $sourceFile
    } on error {message options} {
        catch {destroy $btn}
        unset -nocomplain hlt_opaque_token($btn)
        return -options $options $message
    }
    return 1
}
# Same strict canonical base64 rule as the editor's named HLT
# restore. A malformed review token remains visible as Opaque data,
# not a silently truncated or interpreted attachment.
proc hlt:decodeEmbedded {value} {
    set compact [regsub -all {[ \t\r\n]} $value {}]
    if {[catch {set bytes [binary decode base64 -strict $compact]}] ||
        [binary encode base64 $bytes] ne $compact} {error "Invalid embedded HLT base64"}
    return $bytes
}
proc hlt:insert_embedded_record {w pos key value sourceFile} {
    set pair [list $key $value]
    if {[catch {
        set metadata ""
        switch -- $key {
            EN {set ftype N;set bytes [hlt:decodeEmbedded $value]}
            EC - EV - EG {
                if {[llength $value]!=3} {error "Invalid embedded metadata"}
                set ftype [string range $key 1 end]
                set metadata $value
                set bytes [hlt:decodeEmbedded [lindex $value 2]]
            }
            EM - EF {
                set ftype [lindex $value 0]
                set expected [string range $key 1 end]
                if {[llength $value]!=3 || $ftype ne $expected ||
                    ![regexp {\A[A-Za-z0-9_-]{1,64}\Z} [lindex $value 1]]} {error "Invalid embedded file metadata"}
                set metadata $value
                set bytes [hlt:decodeEmbedded [lindex $value 2]]
            }
            default {error "Unsupported embedded HLT record"}
        }
    }]} {
        return [hlt:insert_opaque_button $w $pos $pair $sourceFile "Invalid embedded payload or metadata"]
    }
    return [hlt:insert_embedded_button $w $pos $ftype $bytes $metadata $pair $sourceFile]
}
proc hlt:insert_image_file {w pos fname {original {}} {sourceFile ""}} {
    if {![file isfile $fname] || [catch {image create photo -file $fname} img]} {return 0}
    return [hlt:insert_thumbnail_image $w $pos $img [file tail $fname] [list I $fname] $original $sourceFile]
}
proc hlt:insert_image_record {w pos data64 sourceFile} {
    set pair [list EI $data64]
    if {[catch {set bytes [hlt:decodeEmbedded $data64];set img [image create photo -data $bytes]}]} {
        return [hlt:insert_opaque_button $w $pos $pair $sourceFile "Invalid embedded image"]
    }
    return [hlt:insert_thumbnail_image $w $pos $img "Embedded image" $pair $pair $sourceFile]
}
proc hlt:insert_image_base64 {w pos data64} {
    return [hlt:insert_image_record $w $pos $data64 ""]
}

proc linepad_tag {prefix line} {
    return "hltdiff_${prefix}_${line}"
}

proc linepad_set {widget prefix line padpx} {
    global g
    set tag [linepad_tag $prefix $line]
    set from "$line.0"
    set to "$line.end + 1c"
    if {[info exists g(linepad_val,$widget,$tag)] && $g(linepad_val,$widget,$tag) == $padpx} {
        return
    }
    if {$padpx > 0} {
        $widget tag configure $tag -spacing3 $padpx
        $widget tag add $tag $from $to
    } else {
        catch {$widget tag remove $tag $from $to}
    }
    set g(linepad_val,$widget,$tag) $padpx
}

proc linepad_clear_range {widget prefix from to} {
    global g
    if {$to < $from} {
        return
    }
    for {set line $from} {$line <= $to} {incr line} {
        set tag [linepad_tag $prefix $line]
        catch {$widget tag remove $tag "$line.0" "$line.end + 1c"}
        catch {unset g(linepad_val,$widget,$tag)}
    }
}

proc schedule-sync-line-heights {} {
    global g
    if {[info exists g(startup_sync_block)] && $g(startup_sync_block)} {
        return
    }
    if {[info exists g(sync_line_heights_pending)] && $g(sync_line_heights_pending)} {
        return
    }
    set g(sync_line_heights_pending) 1
    after idle run-sync-line-heights
}

proc run-sync-line-heights {} {
    global g
    set g(sync_line_heights_pending) 0
    set now [clock milliseconds]
    if {[info exists g(last_sync_line_heights_ms)] && ($now - $g(last_sync_line_heights_ms) < 10)} {
        set g(sync_line_heights_pending) 1
        after 10 run-sync-line-heights
        return
    }
    if {[info exists g(sync_line_heights_running)] && $g(sync_line_heights_running)} {
        set g(sync_line_heights_pending) 1
        return
    }
    set g(sync_line_heights_running) 1
    catch {sync-line-heights}
    set g(last_sync_line_heights_ms) [clock milliseconds]
    set g(sync_line_heights_running) 0
    if {[info exists g(sync_line_heights_pending)] && $g(sync_line_heights_pending)} {
        after idle run-sync-line-heights
    }
}

proc sync-line-heights {} {
    global w g
    if {[info exists g(sync_line_heights_inside)] && $g(sync_line_heights_inside)} {
        return
    }
    set g(sync_line_heights_inside) 1

    if {![info exists w(LeftText)] || ![winfo exists $w(LeftText)]} {
        set g(sync_line_heights_inside) 0
        return
    }
    if {![info exists w(RightText)] || ![winfo exists $w(RightText)]} {
        set g(sync_line_heights_inside) 0
        return
    }
    set topL [expr {int([$w(LeftText) index @0,0])}]
    set botL [expr {int([$w(LeftText) index @0,[winfo height $w(LeftText)]])}]
    set topR [expr {int([$w(RightText) index @0,0])}]
    set botR [expr {int([$w(RightText) index @0,[winfo height $w(RightText)]])}]
    set from [expr {min($topL, $topR)}]
    set to [expr {max($botL, $botR)}]
    # Hard cap per pass to keep UI responsive if geometry reports go wide.
    if {$to - $from > 300} {
        set to [expr {$from + 300}]
    }

    # If visible anchors didn't change, skip expensive re-tagging.
    if {[info exists g(last_sync_topL)] && [info exists g(last_sync_topR)] && \
        [info exists g(last_sync_botL)] && [info exists g(last_sync_botR)]} {
        if {$g(last_sync_topL) == $topL && $g(last_sync_topR) == $topR && \
            $g(last_sync_botL) == $botL && $g(last_sync_botR) == $botR} {
            set g(sync_line_heights_inside) 0
            return
        }
    }

    # Do not clear/repaint the entire previous viewport on every scroll tick.
    # We only update currently visible lines below; unchanged pad values are
    # no-ops via linepad_set caching.

    for {set line $from} {$line <= $to} {incr line} {
        set dliL [$w(LeftText) dlineinfo "$line.0"]
        set dliR [$w(RightText) dlineinfo "$line.0"]
        if {$dliL eq "" || $dliR eq ""} {
            continue
        }
        set hL [lindex $dliL 3]
        set hR [lindex $dliR 3]
        set hMax [expr {$hL > $hR ? $hL : $hR}]
        # First, match text panes to each other.
        set padLText [expr {$hMax - $hL}]
        set padRText [expr {$hMax - $hR}]
        linepad_set $w(LeftText) lpt $line $padLText
        linepad_set $w(RightText) rpt $line $padRText

        # Then, for each side, match gutter widgets to their side text target.
        set dliLI [$w(LeftInfo) dlineinfo "$line.0"]
        set dliLC [$w(LeftCB) dlineinfo "$line.0"]
        set dliRI [$w(RightInfo) dlineinfo "$line.0"]
        set dliRC [$w(RightCB) dlineinfo "$line.0"]

        set hLI [expr {$dliLI eq "" ? $hL : [lindex $dliLI 3]}]
        set hLC [expr {$dliLC eq "" ? $hL : [lindex $dliLC 3]}]
        set hRI [expr {$dliRI eq "" ? $hR : [lindex $dliRI 3]}]
        set hRC [expr {$dliRC eq "" ? $hR : [lindex $dliRC 3]}]

        set padLI [expr {$hMax - $hLI}]
        set padLC [expr {$hMax - $hLC}]
        set padRI [expr {$hMax - $hRI}]
        set padRC [expr {$hMax - $hRC}]

        linepad_set $w(LeftInfo) lpi $line $padLI
        linepad_set $w(LeftCB) lpc $line $padLC
        linepad_set $w(RightInfo) rpi $line $padRI
        linepad_set $w(RightCB) rpc $line $padRC
    }

    set g(linepad_from) $from
    set g(linepad_to) $to
    set g(last_sync_topL) $topL
    set g(last_sync_topR) $topR
    set g(last_sync_botL) $botL
    set g(last_sync_botR) $botR
    set g(sync_line_heights_inside) 0
}

# Projection is an aid, never write-back authority. A compact CRC
# and byte length groups candidates; exact local evidence distinguishes
# even collisions. Identical exact token/context keeps its session ID.
proc hlt:projectionIdentity {key value {sourceFile ""}} {
    global hlt_projection_collisions
    set reference ""
    if {$key in {I M N F}} {set reference $value}
    if {$key in {C V G EXT} && ![catch {llength $value} n]} {
        if {$key eq "EXT" && $n==2} {set reference [lindex $value 0]}
        if {$key ne "EXT" && $n==3} {set reference [lindex $value 2]}
    }
    if {$reference ne "" && $sourceFile ne "" && [file pathtype $reference] eq "relative"} {
        catch {set reference [file normalize [file join [file dirname $sourceFile] $reference]]}
    }
    set exact [list $key $value $reference]
    set bytes [encoding convertto utf-8 $exact]
    set signature [format "%08x-%d" [zlib crc32 $bytes] [string length $bytes]]
    if {![info exists hlt_projection_collisions($signature)]} {set hlt_projection_collisions($signature) {}}
    set bucket $hlt_projection_collisions($signature)
    set index [lsearch -exact $bucket $exact]
    if {$index<0} {
        set index [llength $bucket]
        lappend hlt_projection_collisions($signature) $exact
    }
    return "$signature-[expr {$index+1}]"
}
proc hlt:placeholder {key value {sourceFile ""}} {
    set label $key
    switch -- $key {
        I - M - N - F {if {![catch {file tail $value} tail]} {set label "$key:$tail"}}
        C {
            if {![catch {llength $value} n] && $n==3 && ![catch {file tail [lindex $value 2]} tail]} {set label "C:$tail"}
        }
        V - G {
            if {![catch {llength $value} n] && $n==3} {set label "$key:[lindex $value 0]"}
        }
    }
    set label [string map [list "\r" {\r} "\n" {\n} "\t" {\t} "\x00" {\0}] $label]
    if {[string length $label]>80} {set label "[string range $label 0 76]..."}
    return "<<$label#[hlt:projectionIdentity $key $value $sourceFile]>>"
}
proc hlt:to_plain_for_diff {save {sourceFile ""}} {
    set out ""
    foreach {key value} $save {
        switch -- $key {
            T {append out $value}
            default {
                if {$key ni {S /S P E BG DF}} {
                    append out [hlt:placeholder $key $value $sourceFile]
                }
            }
        }
    }
    return $out
}

proc hlt:to_review_projection {save {sourceFile ""}} {
    set styles {}
    foreach {key val} $save {
        if {$key ni {P E}} continue
        set spec [hlt:parseTagSpec $val]
        set tag [lindex $spec 0]
        foreach {option value} [lrange $spec 1 end] {dict set styles $tag $option $value}
    }
    set out ""
    foreach {key value} $save {
        switch -- $key {
            T {append out $value}
            S {
                set style [list $value]
                foreach option [hlt:tagOptions] {
                    if {[dict exists $styles $value $option]} {lappend style $option [dict get $styles $value $option]}
                }
                append out [hlt:placeholder STYLE $style]
            }
            /S {append out [hlt:placeholder STYLE-END $value]}
            P - E - BG - DF {}
            default {append out [hlt:placeholder $key $value $sourceFile]}
        }
    }
    return $out
}

proc hlt:prepare_side_for_diff {w fname} {
    global hlt_unverified_render
    unset -nocomplain hlt_unverified_render($w)
    hlt:resetRenderedStyles $w
    set effectiveRaw [hlt:reviewTempInput $fname [expr {![hlt:is_file $fname]}]]
    if {![hlt:is_file $fname]} {
        set cont [hlt:readReviewInput $fname]
        $w insert 1.0 $cont
        return [list $effectiveRaw 0 ""]
    }

    set cont [hlt:readReviewInput $fname]
    set snap [hlt:reviewSnapshot $fname]
    set invalid [dict get $snap documentMetadata error]
    if {$invalid ne ""} {
        set hlt_unverified_render($w) 1
        $w insert 1.0 $cont
        return [list $effectiveRaw 1 "Unverified document metadata: $invalid. Raw input shown; no merge or side write."]
    }
    set historical [dict get $snap historicalPathTokens]
    if {[llength $historical]} {
        # Exact raw evidence only. In particular do not call restore
        # which can otherwise decode a current/temporary path image.
        set hlt_unverified_render($w) 1
        $w insert 1.0 $cont
        return [list $effectiveRaw 1 "Historical HLT has unresolved external references or malformed data ($historical). Raw revision shown; attachment content has not been verified. No merge or side write."]
    }
    if {[catch {set save [concat $cont]} emsg]} {
        # malformed hlt; fall back to raw diff/display
        set hlt_unverified_render($w) 1
        $w insert 1.0 $cont
        return [list $effectiveRaw 1 "Failed to parse HLT stream in $fname: $emsg"]
    }

    if {[catch {hlt:restore $w $save loadingFromFile $fname;set proj [hlt:to_review_projection $save $fname]} emsg]} {
        set hlt_unverified_render($w) 1
        $w delete 1.0 end
        $w insert 1.0 $cont
        return [list $effectiveRaw 1 "Failed to render HLT stream in $fname: $emsg; rendered save blocked"]
    }
    # HLT and ordinary operands must use the same logical LF
    # encoding regardless of native Windows text translation.
    set projected [::spectral_tk_source_guard::logical $proj]
    set ptmp [hlt:materializeReviewBytes hltproj [encoding convertto utf-8 $projected]]
    return [list $ptmp 1 ""]
}


###############################################################################
# Compute differences (start over, basically).
###############################################################################
#

proc rediff {} {
    debug-info "rediff ()"
    global g
    global opts
    global finfo
    global w

    set g(diffReviewReady) 0
    set g(hltReviewReady) 0
    set g(returnValue) 2
    set g(diff) {}
    set g(count) 0
    set g(pos) 0
    array unset g diff3l*
    array unset g diff3r*
    set g(diff3l) {};set g(diff3r) {}
    global hlt_projection_collisions
    array unset hlt_projection_collisions
    array set hlt_projection_collisions {}

    buttons disabled

    hlt:beginReview
    # Read files into their widgets and build effective files for diff.
    array set effpath {}
    set hltWarnings {}
    foreach mod {1 2} {
        if {$mod == 1} {
            set text $w(LeftText)
        } else {
            set text $w(RightText)
        }
        show-info "reading $finfo(pth,$mod)..."
        if {[catch {set prepared [hlt:prepare_side_for_diff $text $finfo(pth,$mod)]} msg]} {
            error "Failed to prepare comparison input: $finfo(pth,$mod). $msg"
        }
        set effpath($mod) [lindex $prepared 0]
        set warn [lindex $prepared 2]
        if {$warn != ""} {
            lappend hltWarnings $warn
        }
    }

    # Both actual inputs go through a validated literal argv boundary.
    lassign [hlt:runNormalDiff $effpath(1) $effpath(2)] comparisonStatus headers
    set g(diff) $headers

    if {$g(ancfileset)} {
        set ancDiffPath $g(ancfile)
        if {![hlt:is_file $g(ancfile)]} {set ancDiffPath [hlt:reviewTempInput $g(ancfile) 1]}
        if {[hlt:is_file $g(ancfile)]} {
            set ancWidget .__hltAncTmp
            catch {destroy $ancWidget}
            text $ancWidget
            try {
                set ancPrepared [hlt:prepare_side_for_diff $ancWidget $g(ancfile)]
                set ancDiffPath [lindex $ancPrepared 0]
                set ancWarn [lindex $ancPrepared 2]
                if {$ancWarn != ""} {lappend hltWarnings $ancWarn}
            } finally {destroy $ancWidget}
        }

        # Both ancestor comparisons must succeed before choices get a
        # verified review. A failed second/third child never seals it.
        lassign [hlt:runNormalDiff $effpath(1) $ancDiffPath] leftStatus leftHeaders
        lassign [hlt:runNormalDiff $effpath(2) $ancDiffPath] rightStatus rightHeaders
        hlt:recordAncestorHeaders l $leftHeaders
        hlt:recordAncestorHeaders r $rightHeaders
    }

    # Mark up the two text widgets and go to the first diff (if there is one).
    draw-line-numbers

    show-info "Marking differences..."

    $w(LeftInfo) configure -state normal
    $w(RightInfo) configure -state normal
    $w(LeftCB) configure -state normal
    $w(RightCB) configure -state normal

    if {[mark-diffs]} {
        set g(pos) 1
        move 1 0 1
        buttons normal
    } else {
        if {[hlt:metadataChanged]} {
            after idle {show-info "Material lines identical; document metadata differs. Open Merge Preview."}
        } else {after idle {show-info "Files are identical"}}
        buttons disabled
    }

    # Prevent tampering in the line number widgets. The text
    # widgets are already taken care of
    $w(LeftInfo) configure -state disabled
    $w(RightInfo) configure -state disabled
    $w(LeftCB) configure -state disabled
    $w(RightCB) configure -state disabled
    catch {schedule-sync-line-heights}

    if {[llength $hltWarnings] > 0} {
        set g(hltReviewWarnings) $hltWarnings
        # Keep the raw fallback visible, but never authorize a review
        # from inputs whose source/render projection did not verify.
        set g(returnValue) 2
        do-error [join $hltWarnings "\n"]
        return 1
    }
    hlt:sealReview
    set g(returnValue) [expr {$comparisonStatus || [hlt:metadataChanged] ? 1 : 0}]
    set g(diffReviewReady) 1
    return 1
}

###############################################################################
# Set the X cursor to "watch" for a window and all of its descendants.
###############################################################################
proc watch-cursor {args} {
    #debug-info "watch-cursor ($args)"
    global current
    global w

    . configure -cursor watch
    $w(LeftText) configure -cursor watch
    $w(RightText) configure -cursor watch
    $w(combo) configure -cursor watch
    update idletasks
}

###############################################################################
# Restore the X cursor for a window and all of its descendants.
###############################################################################
proc restore-cursor {args} {
    #debug-info "restore-cursor ($args)"
    global current
    global w

    . configure -cursor {}
    $w(LeftText) configure -cursor {}
    $w(RightText) configure -cursor {}
    $w(combo) configure -cursor {}
    show-info ""
    update idletasks
}

###############################################################################
# Check if error was thrown by us or unexpected
###############################################################################
proc check-error {result output} {
    global g errorInfo

    if {$result && $output != "Fatal"} {
        error $result $errorInfo
    }
}


###############################################################################
# redo the current diff. Attempt to return to the same diff region,
# numerically speaking.
###############################################################################
proc recompute-diff {} {
    debug-info "recompute-diff ()"
    global g

    set current $g(pos)
    debug-info "current position $g(pos)"

    if {[do-diff]} {
        move $current 0 1
        center
    }
}


###############################################################################
# Flash the "rediff" button and then kick off a rediff.
###############################################################################
proc do-diff {{alreadyConfirmed 0}} {
    debug-info "do-diff ()"
    global g finfo map errorInfo
    global opts

    if {!$alreadyConfirmed && ![merge-confirm-abandon "Recompute the comparison"]} {return 0}
    set g(diffReviewReady) 0
    set g(hltReviewReady) 0
    set g(returnValue) 2
    set result [catch {
        wipe-window
        update idletasks
        if {$g(mapheight)} {
            ## FIXME this could better a catch
            catch {$map blank}
        }

        rediff
        merge-read-file
        if {![merge-add-marks]} {error "Merge preview could not be verified."}

        # If a map exists, recreate it
        if {$opts(showmap)} {
            set g(mapheight) -1
            map-resize
        }

    } output]

    if {$result} {
        set g(diffReviewReady) 0
        set g(hltReviewReady) 0
        set g(returnValue) 2
        set g(count) 0;set g(pos) 0;set g(diff) {}
        buttons disabled
        do-error "Comparison not completed: $output\nNo review is authorized; correct the problem and recompute."
        return 0
    }
    if {$g(mergefileset) || ([hlt:metadataChanged] && !$g(count)) || [hlt:metadataPending]} {
        do-show-merge 1
    }
    return 1
}

proc maximize-main-window {} {
    global g

    catch {wm deiconify .}
    if {[info exists g(windowingSystem)] && $g(windowingSystem) == "win32"} {
        if {![catch {wm state . zoomed}]} {
            return
        }
    }
    if {![catch {wm attributes . -zoomed 1}]} {
        return
    }
    set sw [winfo screenwidth .]
    set sh [winfo screenheight .]
    catch {wm geometry . "${sw}x${sh}+0+0"}
}

###############################################################################
# Get things going...
###############################################################################
proc main {} {
    debug-info "main"
    global w
    global g errorInfo
    global startupError
    global opts
    global waitvar
    global tk_version

    wm withdraw .
    set g(startup_sync_block) 1
    wm protocol . WM_DELETE_WINDOW do-exit
    wm title . "$g(name) $g(version)"

    if {![catch {set windowingsystem [tk windowingsystem]}]} {
        if {$windowingsystem == "x11"} {
            # All this nonsense is necessary to use an icon bitmap that's
            # not in a separate file.
            toplevel .icw
            if {[string first "color" [winfo visual .]] >= 0} {
                label .icw.l -image deltaGif
            } else {
                label .icw.l -image delta48
            }

            pack .icw.l
            bind .icw <Button-1> "wm deiconify ."
            wm iconwindow . .icw
        }
    }

    if {$g(windowingSystem) == "x11"} {
        if {[get_gtk_params]} {
           debug-info "gtk"
        } elseif {[get_cde_params]} {
           debug-info "cde"
        } else {
           debug-info "x11 fallback"
           set hlbg "#4a6984"
           set hlfg "#ffffff"
           #set w(selcolor) $hlbg
           if {$tk_version >= 8.5} {
             option add *Menu.selectColor $w(foreground)
             option add *Checkbutton.selectColor ""
             option add *Radiobutton.selectColor ""
           } else {
             option add *selectColor $hlbg
           }
        }
    }
    if {$g(windowingSystem) == "aqua"} {
        get_aqua_params
    }

    set g(started) 1
    wipe

    set cmd_empty [commandline]
    if {! $cmd_empty} {
        if {[assemble-args] != 0} {do-exit 2;return}
    } else {
        # At startup only, cancellation ends the empty application.
        if {![newDiffDialog]} {do-exit; return}
        if {[assemble-args] != 0} {return}
        set cmd_empty 0
    }

    create-display

    update

    do-show-linenumbers
    do-show-map

    # evaluate any custom code the user has
    if {[info exists opts(customCode)]} {
        if {[catch [list uplevel \#0 $opts(customCode)] error]} {
            set startupError "Error in custom code: \n\n$error"
        } else {
            update
        }
    }

    if {$cmd_empty} {
        do-new-diff
    }
    move first 1 1

    # this forces all of the various scrolling windows (line numbers,
    # change bars, etc) to get in sync.
    set yview [$w(RightText) yview]
    vscroll-sync [list $w(RightInfo) $w(LeftInfo)] 2 [lindex $yview 0] \
      [lindex $yview 1]

    wm deiconify .
    catch {maximize-main-window}
    after 50 {catch {maximize-main-window}}
    update idletasks
    set g(startup_sync_block) 0
    catch {schedule-sync-line-heights}

    if {[info exists startupError]} {
        tk_messageBox -icon warning -type ok -title "$g(name) - Error in \
          Startup File" -message $startupError
    }
}

###############################################################################
# Erase tmp files (if necessary) and destroy the application.
###############################################################################
proc del-tmp {} {
    global g

    foreach f $g(tempfiles) {
        file delete $f
    }
}

###############################################################################
# Put up a window with formatted text
###############################################################################
proc do-text-info {w title text} {
    global g

    catch "destroy $w"
    toplevel $w

    wm group $w .
    wm transient $w .
    wm title $w "$g(name) Help - $title"

    if {$g(windowingSystem) == "aqua"} {
        setAquaDialogStyle $w
    }

    set width 64
    set height 32

    frame $w.f -bd 2 -relief sunken
    pack $w.f -side top -fill both -expand y

    text $w.f.title -highlightthickness 0 -bd 0 -height 2 -wrap word \
      -width 50 -background white -foreground black

    text $w.f.text -wrap word -setgrid true -padx 20 -highlightthickness 0 \
      -bd 0 -width $width -height $height -yscroll [list $w.f.vsb set] \
      -background white -foreground black
    scrollbar $w.f.vsb -borderwidth 1 -command [list $w.f.text yview] \
      -orient vertical

    pack $w.f.vsb -side right -fill y -expand n
    pack $w.f.title -side top -fill x -expand n
    pack $w.f.text -side left -fill both -expand y

    focus $w.f.text

    button $w.done -text Dismiss -command "destroy $w"
    pack $w.done -side right -fill none -pady 5 -padx 5

    put-text $w.f.title "<ttl>$title</ttl>"
    put-text $w.f.text $text
    $w.f.text configure -state disabled

    wm geometry $w ${width}x${height}
    update idletasks
    raise $w
}

###############################################################################
# centers window w over parent
###############################################################################
proc centerWindow {w {size {}}} {
    update
    set parent .

    if {[llength $size] > 0} {
        set wWidth [lindex $size 0]
        set wHeight [lindex $size 1]
    } else {
        set wWidth [winfo reqwidth $w]
        set wHeight [winfo reqheight $w]
    }

    set pWidth [winfo reqwidth $parent]
    set pHeight [winfo reqheight $parent]
    set pX [winfo rootx $parent]
    set pY [winfo rooty $parent]

    set centerX [expr {$pX +($pWidth / 2)}]
    set centerY [expr {$pY +($pHeight / 2)}]

    set x [expr {$centerX -($wWidth / 2)}]
    set y [expr {$centerY -($wHeight / 2)}]

    if {[llength $size] > 0} {
        wm geometry $w "=${wWidth}x${wHeight}+${x}+${y}"
    } else {
        wm geometry $w "=+${x}+${y}"
    }
    update
}

###############################################################################
# The "New Diff" dialog
# In order to be able to enter only one filename if it's a revision-controlled
# file, the dialog now collects the arguments and sends them through the
# command line parser.
###############################################################################
proc newDiffDialog {} {
    debug-info "newDiffDialog"
    global g w waitvar
    global finfo

    set g(mergefile) ""
    set g(mergefileset) 0

    set waitvar {}
    set w(newDiffPopup) .newDiffPopup

    if {[winfo exists $w(newDiffPopup)]} {
        debug-info " $w(newDiffPopup) already exists, just centering"
    } else {
        debug-info " creating $w(newDiffPopup)"
        toplevel $w(newDiffPopup)

        wm group $w(newDiffPopup) .
        # Won't start as the first window on Windows if it's transient
        if {[winfo exists .client]} {
            wm transient $w(newDiffPopup) .
        }
        wm title $w(newDiffPopup) "New Diff"

        if {$g(windowingSystem) == "aqua"} {
            setAquaDialogStyle $w(newDiffPopup)
        }

        wm protocol $w(newDiffPopup) WM_DELETE_WINDOW {set waitvar 0}
        wm withdraw $w(newDiffPopup)

        set simple [frame $w(newDiffPopup).simple -borderwidth 2 -relief groove]

        label $simple.l1 -text "File 1:"
        label $simple.l2 -text "File 2:"
        entry $simple.e1 -textvariable finfo(f,1)
        entry $simple.e2 -textvariable finfo(f,2)

        label $simple.lr1 -text "-r"
        label $simple.lr2 -text "-r"
        entry $simple.er1 -textvariable finfo(revs,1)
        entry $simple.er2 -textvariable finfo(revs,2)

        set w(newDiffPopup,entry1) $simple.e1
        set w(newDiffPopup,entry2) $simple.e2

        # we want these buttons to be the same height as
        # the entry, so we'll try to force the issue...
        button $simple.b1 -borderwidth 1 -highlightthickness 0 \
          -text "Browse..." -command [list newDiffBrowse "File 1" $simple.e1]
        button $simple.b2 -borderwidth 1 -highlightthickness 0 \
          -text "Browse..." -command [list newDiffBrowse "File 2" $simple.e2]


        # we'll use the grid geometry manager to get things lined up right...
        grid $simple.l1 -row 0 -column 0 -sticky e
        grid $simple.e1 -row 0 -column 1 -columnspan 4 -sticky nsew -pady 4
        grid $simple.b1 -row 0 -column 5 -sticky nsew -padx 4 -pady 4

        grid $simple.lr1 -row 1 -column 1
        grid $simple.er1 -row 1 -column 2
        grid $simple.lr2 -row 1 -column 3
        grid $simple.er2 -row 1 -column 4

        grid $simple.l2 -row 2 -column 0 -sticky e
        grid $simple.e2 -row 2 -column 1 -columnspan 4 -sticky nsew -pady 4
        grid $simple.b2 -row 2 -column 5 -sticky nsew -padx 4 -pady 4

        grid columnconfigure $simple 0 -weight 0

        set options [frame $w(newDiffPopup).options -borderwidth 2 \
          -relief groove]

        button $options.more -text "More" -command open-more-options

        label $options.ml -text "Merge Output"
        entry $options.me -textvariable g(mergefile)
        label $options.al -text "Ancestor"
        entry $options.ae -textvariable g(ancfile)
        label $options.l1l -text "Label for File 1"
        entry $options.l1e -textvariable finfo(userlbl,1)
        label $options.l2l -text "Label for File 2"
        entry $options.l2e -textvariable finfo(userlbl,2)

        grid $options.more -column 0 -row 0 -sticky nw
        grid columnconfigure $options -0 -weight 0

        # here are the buttons for this dialog...
        set commands [frame $w(newDiffPopup).buttons]

        button $commands.ok -text "Ok" -width 5 -default active -command {
            if {$g(mergefile) == ""} {
                set g(mergefileset) 0
            } else {
                set g(mergefileset) 1
            }
            if {$g(ancfile) == ""} {
                set g(ancfileset) 0
            } else {
                set g(ancfileset) 1
            }
            set waitvar 1
        }
        button $commands.cancel -text "Cancel" -width 5 -default normal \
          -command {
            set waitvar 0
        }
        pack $commands.ok $commands.cancel -side left -fill none -expand y \
          -pady 4

        catch {$commands.ok -default 1}

        # pack this crud in...
        pack $commands -side bottom -fill x -expand n
        pack $simple -side top -fill both -ipady 20 -ipadx 20 -padx 5 -pady 5

        pack $options -side top -fill both -ipady 5 -ipadx 5 -padx 5 -pady 5

        bind $w(newDiffPopup) <Return> [list $commands.ok invoke]
        bind $w(newDiffPopup) <Escape> [list $commands.cancel invoke]

    }
    if {[winfo exists .client]} {
      centerWindow $w(newDiffPopup)
    } else {
      update
    }
    wm deiconify $w(newDiffPopup)
    raise $w(newDiffPopup)
    focus $w(newDiffPopup,entry1)
    # Keep the active merge draft inaccessible while changing input paths.
    set priorGrab [grab current $w(newDiffPopup)]
    grab set $w(newDiffPopup)
    try {tkwait variable waitvar} finally {
        grab release $w(newDiffPopup)
        if {$priorGrab ne "" && [winfo exists $priorGrab]} {grab set $priorGrab}
        wm withdraw $w(newDiffPopup)
    }
    return [expr {$waitvar eq "1"}]
}

proc open-more-options {} {
    global w

    grid $w(newDiffPopup).options.ml -row 0 -column 1 -sticky e
    grid $w(newDiffPopup).options.me -row 0 -column 2 -sticky nsew -pady 4
    grid $w(newDiffPopup).options.al -row 1 -column 1 -sticky e
    grid $w(newDiffPopup).options.ae -row 1 -column 2 -sticky nsew -pady 4
    grid $w(newDiffPopup).options.l1l -row 2 -column 1 -sticky e
    grid $w(newDiffPopup).options.l1e -row 2 -column 2 -sticky nsew -pady 4
    grid $w(newDiffPopup).options.l2l -row 3 -column 1 -sticky e
    grid $w(newDiffPopup).options.l2e -row 3 -column 2 -sticky nsew -pady 4

    $w(newDiffPopup).options.more configure -text "Less" \
      -command close-more-options
    set x [winfo width $w(newDiffPopup)]
    set y [winfo height $w(newDiffPopup)]
    set yi [winfo reqheight $w(newDiffPopup).options]
    set newy [expr $y + $yi]
    if {[winfo exists .client]} {
       centerWindow $w(newDiffPopup)
    } else {
       update
    }
}

proc close-more-options {} {
    global w
    global finfo

    grid remove $w(newDiffPopup).options.ml
    grid remove $w(newDiffPopup).options.me
    grid remove $w(newDiffPopup).options.al
    grid remove $w(newDiffPopup).options.ae
    grid remove $w(newDiffPopup).options.l1l
    grid remove $w(newDiffPopup).options.l1e
    grid remove $w(newDiffPopup).options.l2l
    grid remove $w(newDiffPopup).options.l2e

    set g(mergefileset) ""
    set g(conflictset) ""
    set g(ancfileset) ""
    set g(ancfile) ""
    set finfo(userlbl,1) ""
    set finfo(userlbl,2) ""

    $w(newDiffPopup).options.more configure -text "More" \
      -command open-more-options
}

###############################################################################
# File browser for the "New Diff" dialog
###############################################################################
proc newDiffBrowse {title widget} {
    global w
    global opts

    debug-info "newDiffBrowse($title $widget)"
    set n [string index $widget end]
    set widgroot [string range $widget 0 end-1]
    if {$n == 1} { set other 2 } elseif { $n == 2} { set other 1 }
    set entrystuff [$widget get]
    debug-info "$n: entrystuff $entrystuff"
    if {$entrystuff != ""} {
      set initialdir [file dirname $entrystuff]
    } else {
      set otherentrystuff [${widgroot}$other get]
      if {$otherentrystuff != ""} {
        set initialdir [file dirname $otherentrystuff]
      } else {
        set initialdir [pwd]
      }
    }
    debug-info "initialdir $initialdir"
    set initialfile [file tail $entrystuff]
    set filename [tk_getOpenFile -title $title \
      -filetypes $opts(filetypes) \
      -initialfile $initialfile \
      -initialdir $initialdir]
    if {[string length $filename] > 0} {
        $widget delete 0 end
        $widget insert 0 $filename
        $widget selection range 0 end
        $widget xview end
        focus $widget
        return $filename
    } else {
        after idle {raise $w(newDiffPopup)}
        return {}
    }
}

###############################################################################
# all the code to handle the report writing dialog.
###############################################################################
proc write-report {command args} {
    global g
    global w
    global report
    global finfo

    set w(reportPopup) .reportPopup
    switch -- $command {
    popup {
            if {![winfo exists $w(reportPopup)]} {
                write-report build
            }
            set report(filename) [file join [pwd] $report(filename)]
            write-report update

            centerWindow $w(reportPopup)
            wm deiconify $w(reportPopup)
            raise $w(reportPopup)
        }
    cancel {
            wm withdraw $w(reportPopup)
        }
    update {

            set stateLeft "disabled"
            set stateRight "disabled"
            if {$report(doSideLeft)} {
                set stateLeft "normal"
            }
            if {$report(doSideRight)} {
                set stateRight "normal"
            }

            $w(reportLinenumLeft) configure -state $stateLeft
            $w(reportCMLeft) configure -state $stateLeft
            $w(reportTextLeft) configure -state $stateLeft

            $w(reportLinenumRight) configure -state $stateRight
            $w(reportCMRight) configure -state $stateRight
            $w(reportTextRight) configure -state $stateRight

        }
    save {
            set leftLines [lindex [split [$w(LeftText) index end-1lines] .] 0]
            set rightLines [lindex [split [$w(RightText) index end-1lines] .] 0]

            # number of lines of the largest window...
            set maxlines [max $leftLines $rightLines]

            # probably ought to catch this, in case it fails. Maybe later...
            set handle [open $report(filename) w]

            puts $handle "$g(name) $g(version) report"

            # write the file names
            if {$report(doSideLeft) == 1 && $report(doSideRight) == 1} {
                puts $handle "\nFile A: $finfo(lbl,1)\nFile B:  $finfo(lbl,2)\n"
            } elseif {$report(doSideLeft) == 1} {
                puts $handle "\nFile: $finfo(lbl,1)"
            } else {
                puts $handle "\nFile: $finfo(lbl,2)"
            }

            puts $handle "number of diffs: $g(count)"

            set acount [set ccount [set dcount 0]]
            for {set i 1} {$i <= $g(count)} {incr i} {
                foreach {line s1 e1 s2 e2 type} $g(scrdiff,$i) { }
                switch -- $type {
                "d" {
                        incr dcount
                    }
                "a" {
                        incr acount
                    }
                "c" {
                        incr ccount
                    }
                }
            }

            puts $handle [format "    %6d regions were deleted" $dcount]
            puts $handle [format "    %6d regions were added" $acount]
            puts $handle [format "    %6d regions were changed" $ccount]

            puts $handle "\n"
            for {set i 1} {$i <= $maxlines} {incr i} {
                set out(Left) [set out(Right) ""]
                foreach side {Left Right} {

                    if {$side == "Left" && $i > $leftLines} break

                    if {$side == "Right" && $i > $rightLines} break


                    if {$report(doLineNumbers$side)} {
                        set widget $w(${side}Info)
                        set number [string trimright [$widget get "$i.0" \
                          "$i.0 lineend"]]

                        append out($side) [format "%6s " $number]
                    }

                    if {$report(doChangeMarkers$side)} {
                        set widget $w(${side}CB)
                        set data [$widget get "$i.0" "$i.1"]
                        append out($side) "$data "
                    }

                    if {$report(doText$side)} {
                        set widget $w(${side}Text)
                        append out($side) [string trimright [$widget get \
                          "$i.0" "$i.0 lineend"]]
                    }
                }

                if {$report(doSideLeft) == 1 && $report(doSideRight) == 1} {
                    set output [format "%-90s%-90s" $out(Left) $out(Right)]

                } elseif {$report(doSideRight) == 1} {
                    set output $out(Right)

                } elseif {$report(doSideLeft) == 1} {
                    set output $out(Left)

                } else {
                    # what a wasted effort!
                    set output ""
                }
                puts $handle [string trimright $output]
            }
            close $handle

            wm withdraw $w(reportPopup)
        }
    browse {
            set path [tk_getSaveFile \
              -initialfile $report(filename)]

            if {[string length $path] > 0} {
                set report(filename) $path
            }
        }
    build {
            catch {destroy $w(reportPopup)}
            toplevel $w(reportPopup)
            wm group $w(reportPopup) .
            wm transient $w(reportPopup) .
            wm title $w(reportPopup) "$g(name) - Generate Report"
            wm protocol $w(reportPopup) WM_DELETE_WINDOW [list write-report \
              cancel]
            wm withdraw $w(reportPopup)

            if {$g(windowingSystem) == "aqua"} {
                setAquaDialogStyle $w(reportPopup)
            }

            set cf [frame $w(reportPopup).clientFrame -bd 2 -relief groove]
            set bf [frame $w(reportPopup).buttonFrame -bd 0]
            pack $cf -side top -fill both -expand y -padx 5 -pady 5
            pack $bf -side bottom -fill x -expand n

            # buttons...
            set w(reportSave) $bf.save
            set w(reportCancel) $bf.cancel

            button $w(reportSave) -text "Save" -underline 0 -command \
              [list write-report save] -width 6
            button $w(reportCancel) -text "Cancel" -underline 0 \
              -command [list write-report cancel] -width 6

            pack $w(reportCancel) -side right -pady 5 -padx 5
            pack $w(reportSave) -side right -pady 5

            # client area.
            set col(Left) 0
            set col(Right) 1
            foreach side [list Left Right] {
                set choose [checkbutton $cf.choose$side]
                set linenum [checkbutton $cf.linenum$side]
                set cm [checkbutton $cf.changemarkers$side]
                set text [checkbutton $cf.text$side]

                $choose configure -text "$side Side" \
                  -variable report(doSide$side) -command [list write-report \
                  update]

                $linenum configure -text "Line Numbers" \
                  -variable report(doLineNumbers$side)
                $cm configure -text "Change Markers" \
                  -variable report(doChangeMarkers$side)
                $text configure -text "Text" -variable report(doText$side)

                grid $choose -row 0 -column $col($side) -sticky w
                grid $linenum -row 1 -column $col($side) -sticky w -padx 10
                grid $cm -row 2 -column $col($side) -sticky w -padx 10
                grid $text -row 3 -column $col($side) -sticky w -padx 10

                # save the widget paths for later use...
                set w(reportChoose$side) $choose
                set w(reportLinenum$side) $linenum
                set w(reportCM$side) $cm
                set w(reportText$side) $text
            }

            # the entry, label and button for the filename will get
            # stuffed into a frame for convenience...
            frame $cf.fileFrame -bd 0
            grid $cf.fileFrame -row 4 -columnspan 2 -sticky ew -padx 5

            label $cf.fileFrame.l -text "File:"
            entry $cf.fileFrame.e -textvariable report(filename) -width 30
            button $cf.fileFrame.b -text "Browse..." -pady 0 \
              -highlightthickness 0 -borderwidth 1 -command \
              [list write-report browse]

            pack $cf.fileFrame.l -side left -pady 4
            pack $cf.fileFrame.b -side right -pady 4 -padx 2
            pack $cf.fileFrame.e -side left -fill x -expand y -pady 4

            grid rowconfigure $cf 0 -weight 0
            grid rowconfigure $cf 1 -weight 0
            grid rowconfigure $cf 2 -weight 0
            grid rowconfigure $cf 3 -weight 0

            grid columnconfigure $cf 0 -weight 1
            grid columnconfigure $cf 1 -weight 1

            # make sure the widgets are in the proper state
            write-report update
        }
    }
}

###############################################################################
# Report the version of wish
###############################################################################
proc about_wish {} {
  global tk_patchLevel

  set version $tk_patchLevel
  set whichwish [info nameofexecutable]

  set about_string "$whichwish\n\n"
  append about_string "Tk version  $version"

  tk_messageBox -title "About Wish" \
    -message $about_string \
    -parent . \
    -type ok
}

###############################################################################
# Report the version of diff
###############################################################################
proc about_diff {} {

  set whichdiff [auto_execok diff]
  if {[llength $whichdiff]} {
    set whichdiff [join $whichdiff]
    set commandline "diff -v"
    catch {eval "exec $commandline"} output
    set message "$whichdiff\n$output"
  } else {
    set message "diff was not found in your path!"
  }

  tk_messageBox -title "About Diff" \
    -message $message \
    -parent . \
    -type ok
}

###############################################################################
# Throw up an "about" window.
###############################################################################
proc do-about {} {
    global g

    set title "About $g(name)"
    set text {
<hdr>$g(name) $g(version)</hdr>

<itl>$g(name)</itl> is a Tcl/Tk front-end to <itl>diff</itl> for Unix and \
      Windows, and is Copyright (C) 1994-2005 by John M. Klassa.

Many of the toolbar icons were created by Dean S. Jones and used with his \
      permission. The icons have the following copyright:

Copyright(C) 1998 by Dean S. Jones
dean@gallant.com
http://www.gallant.com/icons.htm
http://www.javalobby.org/jfa/projects/icons/

<bld>This program is free software; you can redistribute it and/or modify it \
      under the terms of the GNU General Public License as published by the \
      Free Software Foundation; either version 2 of the License, or (at your \
      option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT \
      ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or \
      FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License \
      for more details.

You should have received a copy of the GNU General Public License along with \
      this program; if not, write to the Free Software Foundation, Inc., 59 \
      Temple Place, Suite 330, Boston, MA 02111-1307 USA</bld>
    }

    set text [subst -nobackslashes -nocommands $text]
    do-text-info .about $title $text
}

###############################################################################
# Throw up a "command line usage" window.
###############################################################################
proc do-usage {mode} {
    debug-info "do-usage ($mode)"
    global g

    set usage {
    $g(name) may be started in any of the following ways:

    Interactive selection of files to compare:
     	tkdiff

    Plain files:
     	tkdiff FILE1 FILE2

    Plain file with conflict markers:
     	tkdiff -conflict FILE

    Source control (AccuRev, BitKeeper, ClearCase, CVS, Git, Mercurial, \
      Perforce, PVCS, RCS, SCCS, Subversion)
     	tkdiff FILE
	tkdiff -rREV FILE
	tkdiff -rREV1 -rREV2 FILE
        tkdiff OLD-URL[@OLDREV] NEW-URL[@NEWREV] (Subversion)

    Additional optional parameters:
	-a ANCESTORFILE 
	-o MERGEOUTPUTFILE 
	-L LEFT_FILE_LABEL [-L RIGHT_FILE_LABEL]
        -d debug
    }

    set usage [subst -nobackslashes -nocommands $usage]

    set text {
$g(name) detects and supports RCS, CVS, Subversion and SCCS by looking for a \
      directory with the same name. It detects and supports PVCS by looking \
      for a vcs.cfg file. It detects and supports AccuRev, Perforce and \
      ClearCase by looking for the environment variables named ACCUREV_BIN, \
      P4CLIENT, and CLEARCASE_ROOT respectively. It detects Git by looking \
      for a .git directory, but will only work when started in Git work-tree. \
      Mercurial is supported by looking for a directory named ".hg" in the current \
      directory or any of its ancestor directories.

In the first form, tkdiff will present a dialog to allow you to choose the \
      files to diff interactively. At present this dialog only supports a \
      diff between two files that already exist. There is no way to do a diff \
      against a file under souce code control (unless the previous versions \
      can be found on disk via a standard file selection dialog).

In the second form, at least one of the arguments must be the name of a plain \
      text file.  Symbolic links are acceptable, but at least one of the \
      filename arguments must point to a real file rather than to a directory.

In the remaining forms, <cmp>REV</cmp> (or <cmp>REV1</cmp> and \
      <cmp>REV2</cmp>) must be a valid revision number for <cmp>FILE</cmp>. \
      When a source control system (RCS, CVS, etc.) is detected (see above) \
      but no revision number is specified, <cmp>FILE</cmp> is compared with \
      the revision most recently checked in.

Git <cmp>REV</cmp> (see man git-rev-parse):
  -r <cmp>FILE</cmp>                   [compare with <cmp>HEAD</cmp>]
  -r <cmp>HEAD</cmp> <cmp>FILE</cmp>        [compare with <cmp>HEAD</cmp>]
  -r <cmp>HEAD^</cmp> <cmp>FILE</cmp>      [compare with parent of <cmp>HEAD</cmp>]
  -r <cmp>HEAD~5</cmp> <cmp>FILE</cmp>    [compare with 5th parent of <cmp>HEAD</cmp>]
  -r <cmp>HEAD~20</cmp> -r <cmp>HEAD^</cmp> <cmp>FILE</cmp>   [compare 20th parent and parent of <cmp>HEAD</cmp>]
  -r 29329e <cmp>FILE</cmp>    [compare with commit 29329e (full/partial SHA1)]
  -r v1.2.3 <cmp>FILE</cmp>      [compare with tag (UNTESTED)]

To merge a file with conflict markers generated by "<cmp>merge</cmp>", \
      "<cmp>cvs</cmp>", or "<cmp>vmrg</cmp>", use \
      "<cmp>tkdiff -conflict FILE</cmp>". The file is split into two temporary \
      files which you can merge as usual (see below).

If the merge output filename is not specified, tkdiff will present a dialog \
      to allow you to choose the name of the merge output file.

Note further that anything with a leading dash that isn\'t recognized as a \
      $g(name) option is passed through to diff.  This permits you to \
      temporarily alter the way diff is called, without resorting to a change \
      in your preferences file.
}

    if {$mode == "cline"} {
        puts $usage
        exit 0
    }
    set text [subst -nobackslashes -nocommands $text]
    append usage $text
    do-text-info .usage "$g(name) Usage" $usage
}

###############################################################################
# Throw up a help window.
###############################################################################
proc do-help {} {
    global g

    set title "How to use the $g(name) GUI"
    set text {
<hdr>Layout</hdr>

The top row contains the File, Edit, View, Mark, Merge and Help menus. The \
      second row contains the labels which identify the contents of each text \
      window. Below that is a toolbar which contains\
      navigation and merge selection tools.

The left-most text widget displays the contents of <cmp>FILE1</cmp>, the most \
      recently checked-in revision, <cmp>REV</cmp> or <cmp>REV1</cmp>, \
      respectively (as per the startup options described in\
      the "On Command Line" help). The right-most widget displays the \
      contents of <cmp>FILE2</cmp>, <cmp>FILE</cmp> or <cmp>REV2</cmp>, \
      respectively. Clicking the right mouse button over either of\
      these windows will give you a context sensitive menu with actions that \
      will act on the window you clicked over. For example, if you click \
      right over the right hand window and select\
      "Edit", the file displayed on the right hand side will be loaded into a \
      text editor.

At the bottom of the display is a two line window called the \
      "Line Comparison" window. This will show the "current line" from the \
      left and right windows, one on top of the other. The "current line"\
      is defined by the line that has the blinking insertion cursor, which \
      can be set by merely clicking on any line in the display. This window \
      may be hidden if the <btn>View</btn> menu item\
      <btn>Show Line Comparison</btn> is deselected.
All difference regions (DRs) are highlighted to set them apart from the \
      surrounding text. The <itl>current difference region</itl>, or \
      <bld>CDR</bld>, is further set apart so that it can be\
      correlated to its partner in the other text widget (that is, the CDR on \
      the left matches the CDR on the right).

<hdr>Changing the CDR</hdr>

The CDR can be changed in a sequential manner by means of the <btn>Next</btn> \
      and <btn>Previous</btn> buttons. The <btn>First</btn> and \
      <btn>Last</btn> buttons allow you to quickly navigate to the\
      first or last CDR, respectively. For random access to the DRs, use the \
      dropdown listbox in the toolbar or the diff map, described below.

By clicking right over a window and using the popup menu you can select \
      <btn>Find Nearest Diff</btn> to find the diff record nearest the point \
      where you clicked.

You may also select any highlighted diff region as the current diff region by \
      double-clicking on it.

<hdr>Operations</hdr>

1. From the <btn>File</btn> menu:

The <btn>New...</btn> button displays a dialog where you may choose two files \
      to compare. Selecting "Ok" from the dialog will diff the two files. The \
      <btn>Recompute Diffs</btn> button recomputes the\
      differences between the two files whose names appear at the top of the \
      <itl>$g(name)</itl> window. The <btn>Write Report...</btn> lets you \
      create a report file that contains the information\
      visible in the windows. Lastly, the <btn>Exit</btn> button terminates \
      <itl>$g(name)</itl>.

2. From the <btn>Edit</btn> menu:

<btn>Copy</btn> copies the currently selected text to the system clipboard. \
      <btn>Find</btn> pops up a dialog to let you search either text window \
      for a specified text string. <btn>Edit File 1</btn> and <btn>Edit File \
      2</btn> launch an editor on the files displayed in the left- and \
      right-hand panes.  <btn>Preferences</btn> pops up a dialog box from \
      which display (and other) options can be
changed and saved.

3. From the <btn>View</btn> menu:

<btn>Show Line Numbers</btn> toggles the display of line numbers in the text \
      widgets. If <btn>Synchronize Scrollbars</btn> is on, the left and right \
      text widgets are synchronized i.e. scrolling one\
      of the windows scrolls the other. If <btn>Auto Center</btn> is on, \
      pressing the Next or Prev buttons centers the new CDR automatically. \
      <btn>Show Diff Map</btn> toggles the display of the diff\
      map (see below) on or off. <btn>Show Merge Preview</btn> shows or hides \
      the merge preview (see below). <btn>Show Line Comparison</btn> toggles \
      the display of the "line comparison" window at\
      the bottom of the display.

4. From the <btn>Mark</btn> menu:

The <btn>Mark Current Diff</btn> creates a new toolbar button that will jump \
      to the current diff region. The <btn>Clear Current Diff Mark</btn> will \
      remove the toolbar mark button associated with\
      the current diff region, if one exists.

5. From the <btn>Merge</btn> menu:

The <btn>Show Merge Window</btn> button pops up a window with the current \
      merged version of the two files. The <btn>Write Merge File</btn> button \
      will allow you to save the contents of that window\
      to a file.

6. From the <btn>Help</btn> menu:

The <btn>About $g(name)</btn> button displays copyright and author \
      information. The <btn>On GUI</btn> button generates this window. The \
      <btn>On Command Line</btn> button displays help on the\
      $g(name) command line options. The <btn>On Preferences</btn> button \
      displays help on the user-settable preferences.

7. From the toolbar:

The first tool is a dropdown list of all of the differences in a standard \
      diff-type format. You may use this list to go directly to any diff \
      record. The <btn>Next</btn> and <btn>Previous</btn>\
      buttons take you to the "next" and "previous" DR, respectively. The \
      <btn>First</btn> and <btn>Last</btn> buttons take you to the \
      "first" and "last" DR. The <btn>Center</btn> button centers the\
      CDRs in their respective text windows. You can set <btn>Auto \
      Center</btn> in <btn>Preferences</btn> to do this automatically for you \
      as you navigate through the diff records.

<hdr>Keyboard Navigation</hdr>

When a text widget has the focus, you may use the following shortcut keys:
<cmp>
	f	First diff
	c	Center current diff
	l	Last diff
	n	Next diff
	p	Previous diff
	1	Merge Choice 1
	2	Merge Choice 2
</cmp>
The cursor, Home, End, PageUp and PageDown keys work as expected, adjusting \
      the view in whichever text window has the focus. Note that if \
      <btn>Synchronize Scrollbars</btn> is set in\
      <btn>Preferences</btn>, both windows will scroll at the same time.

<hdr>Scrolling</hdr>

To scroll the text widgets independently, make sure <btn>Synchronize \
      Scrollbars</btn> in <btn>Preferences</btn> is off. If it is on, \
      scrolling any text widget scrolls all others. Scrolling does not\
      change the current diff record (CDR).

<hdr>Diff Marks</hdr>

You can set "markers" at specific diff regions for easier navigation. To do \
      this, click on the <btn>Set Mark</btn> button. It will create a new \
      toolbar button that will jump back to this diff\
      region. To clear a diff mark, go to that diff record and click on the \
      <btn>Clear Mark</btn> button.

<hdr>Diff Map</hdr>

The diff map is a map of all the diff regions. It is shown in the middle of \
      the main window if "Diff Map" on the View menu is on. The map is a \
      miniature of the file's diff regions from top to\
      bottom. Each diff region is rendered as a patch of color, Delete as \
      red, Insert as green and Change as blue. In the case of a 3-way merge, \
      overlap regions are marked in yellow. The height of each patch \
      corresponds to the relative size of the diff region. A\
      thumb lets you interact with the map as if it were a scrollbar.
All diff regions are drawn on the map even if too small to be visible. For \
      large files with small diff regions, this may result in patches \
      overwriting each other.

<hdr>Merging</hdr>

To merge the two files, go through the difference regions (via "Next", \
      "Prev" or whatever other means you prefer) and select "Left" or \
      "Right" (next to the "Merge Choice:" label) for each. Selecting\
      "Left" means that the the left-most file's version of the difference \
      will be used in creating the final result; choosing "Right" means that \
      the right-most file's difference will be used. Each\
      choice is recorded, and can be changed arbitrarily many times. To \
      commit the final, merged result to disk, choose "Write Merge File..." \
      from the <btn>Merge</btn> menu.

<hdr>Merge Preview</hdr>

To see a preview of the file that would be written by "Write Merge File...", \
      select "Show Merge Window" in the View menu. A separate window is shown \
      containing the preview. It is updated as you\
      change merge choices. It is synchronized with the other text widgets if \
      "Synchronize Scrollbars" is on.

<hdr>Author</hdr>
John M. Klassa

<hdr>Comments</hdr>
Questions and comments should be sent to the TkDiff mailing list at \
      tkdiff-discuss@lists.sourceforge.net.
    }

    set text [subst -nobackslashes -nocommands $text]
    do-text-info .help $title $text
}

######################################################################
# display help on the preferences
######################################################################
proc do-help-preferences {} {
    global g
    global pref

    customize-initLabels

    set title "$g(name) Preferences"
    set text {
<hdr>Overview</hdr>

Preferences are stored in a file in your home directory (identified by the \
      environment variable <cmp>HOME</cmp>.) If the environment variable \
      <cmp>HOME</cmp> is not set the platform-specific variant\
      of "/" will be used. If you are on a Windows platform the file will be \
      named <cmp>_tkdiff.rc</cmp> and will have the attribute "hidden". For \
      all other platforms the file will be named\
      ".tkdiffrc". You may override the name and location of this file by \
      setting the environment variable <cmp>TKDIFFRC</cmp> to whatever \
      filename you wish.

Preferences are organized into three categories: General, Display and \
      Appearance.

<hdr>General</hdr>

<bld>$pref(diffcmd)</bld>

This is the trusted local executable and ordinary options as a Tcl list. \
      Typically this is "diff". Use braces around a path containing spaces. \
      Ignore-blanks options and two absolute file operands are appended as \
      literal arguments. Pipelines/redirections/background operators are \
      not supported. The command must return complete normal diff output.

<bld>$pref(ignoreblanksopt)</bld>

Arguments to send with the diff command to tell it how to ignore whitespace. \
      If you are using gnu diff, "-b" or "--ignore-space-change" ignores \
      changes in the amount of whitespace, while "-w" or \
      "--ignore-all-space" ignores all white space.

<bld>$pref(tmpdir)</bld>

The name of a directory for files that are temporarily created while $g(name) \
      is running.

<bld>$pref(editor)</bld>

The name of an external editor program to use when editing a file (ie: when \
      you select "Edit" from the popup menu). If this value is blank, a \
      simple editor built in to $g(name) will be used. For\
      windows users you might want to set this to "notepad". Unix users may \
      want to set this to "xterm -e vi" or perhaps "gnuclient". When run, the \
      name of the file to edit will be appened as the\
      last argument on the command line.
If the supplied string contains the string "\$file", it\'s treated as a whole \
      command line, where the following parameters can be used:
 \$file: the file of your choice
 \$line: the starting line of the current diff
For example, in the case of NEdit or Emacs you can use "nc -line \$line \
     \$file" and "emacs +\$line \$file" respectively.

<bld>$pref(filetypes)</bld>

The choice of file suffixes you want to see in the file open and save dialogs \
       A list of the form { {{All Files} *} {{Text Files} .txt} } and so on.


<bld>$pref(geometry)</bld>

This defines the default size, in characters of the two text windows. The \
      format should be <cmp>WIDTHxHEIGHT</cmp>. For example, "80x40".

<bld>$pref(fancyButtons)</bld>

If set, toolbar buttons will mimic the visual behavior of typical Microsoft \
      Windows applications. Buttons will initially be flat until the cursor \
      moves over them, at which time they will be raised.
If unset, toolbar buttons will always appear raised.
This feature is not supported in MacOSX.

<bld>$pref(toolbarIcons)</bld>

If set, the toolbar buttons will use icons instead of text labels.
If unset, the toolbar buttons will use text labels instead of icons.

<bld>$pref(autocenter)</bld>

If set, whenever a new diff record becomes the current diff record (for \
      example, when pressing the next or previous buttons), the diff record \
      will be automatically centered on the screen.
If unset, no automatic scrolling will occur.

<bld>$pref(syncscroll)</bld>

If set, scrolling either text window will result in both windows scrolling.
If not set, the windows will scroll independent of each other.

<bld>$pref(autoselect)</bld>

If set, automatically select the nearest visible diff region when scrolling.
If not set, the current diff region will not change during scrolling.
This only takes effect if <bld>$pref(syncscroll)</bld> is set.

<hdr>Display</hdr>

<bld>$pref(showln)</bld>

If set, line numbers will be displayed alongside each line of each file.
If not set, no line numbers will appear.

<bld>$pref(tagln)</bld>

If set, line numbers are highlighted with the options defined in the \
       Appearance section of the preferences.
If not set, line numbers won\'t be highlighted.

<bld>$pref(showcbs)</bld>

If set, change bars will be displayed alongside each line of each file.
If not set, no change bars will appear.

<bld>$pref(tagcbs)</bld>

If set, change indicators will be highlighted. If <itl>$pref(colorcbs)</itl> \
      is set they will appear as solid colored bars that match the colors \
      used in the diff map. If <itl>$pref(colorcbs)</itl>\
      is not set, the change indicators will be highlighted according to the \
      options defined in the Appearance section of preferences.

<bld>$pref(showmap)</bld>

If set, colorized, graphical "diff map" will be displayed between the two \
      files, showing regions that have changed. Red is used to show deleted \
      lines, green for added lines, blue for changed\
      lines, and yellow for overlapping lines during a 3-way merge.
If not set, the diff map will not be shown.

<bld>$pref(showlineview)</bld>

If set, show a window at the bottom of the display that shows the current \
      line from each file, one on top of the other. This window is most \
      useful to do a byte-by-byte comparison of a line that has\
      changed.
If not set, the window will not be shown.

<bld>$pref(showinline1)</bld>

If set, show inline diffs in the main window. This is useful to see what the \
      actual diffs are within a large diff region. \
If not set, the inline diffs are neither computed nor shown.  This is the \
      simpler approach, where byte-by-byte comparisons \
are used.

<bld>$pref(showinline2)</bld>

If set, show inline diffs in the main window. This is useful to see what the \
      actual diffs are within a large diff region. \
If not set, the inline diffs are neither computed nor shown.  This approach \
      is more complex, but should give more pleasing \
results for source code and written text files.  This is the \
      Ratcliff/Obershelp pattern matching algorithm which recursively \
finds the largest common substring, and recursively repeats on the left and \
      right remainders.

<bld>$pref(tagtext)</bld>

If set, the file contents will be highlighted with the options defined in the \
       Appearance section of the preferences.
If not set, the file contents won\'t be highlighted.

<bld>$pref(colorcbs)</bld>

If set, the change bars will display as solid bars of color that match the \
      colors used by the diff map.
If not set, the change bars will display a "+" for lines that exist in only \
      one file, a "-" for lines that are missing from only one file, and \
      "!" for lines that are different between the two files.

<hdr>Appearance</hdr>

<bld>$pref(textopt)</bld>

This is a list of Tk text widget options that are applied to each of the two \
      text windows in the main display. If you have Tk installed on your \
      machine these will be documented in the "Text.n" man\
      page.

<bld>$pref(difftag)</bld>

This is a list of Tk text widget tag options that are applied to all diff \
      regions. Use this option to make diff regions stand out from regular text.

<bld>$pref(deltag)</bld>

This is a list of Tk text widget tag options that are applied to the current \
      diff region. These options have a higher priority than those for all \
      diff regions. So, for example, if you set the\
      forground for all diff regions to be black and set the foreground for \
      the current diff region to be blue, the current diff region foreground \
      color will be used.

<bld>$pref(instag)</bld>

This is a list of Tk text widget tag options that are applied to regions that \
      have been inserted. These options have a higher priority than those for \
      all diff regions.

<bld>$pref(chgtag)</bld>

This is a list of Tk text widget tag options that are applied to regions that \
      have been changed. These options have a higher priority than those for \
      all diff regions.

<bld>$pref(currtag)</bld>

This is a list of Tk text widget tag options that are applied to the current \
      diff region. These tags have a higher priority than those for all diff \
      regions, and a higher priority than the change,\
      inserted and deleted diff regions.

<bld>$pref(inlinetag)</bld>

This is a list of Tk text widget tag options that are applied to differences \
      within lines in a diff region. These tags have a higher priority than \
      those for all diff regions, and a higher priority than the change,\
      inserted and deleted diff regions.

<bld>$pref(bytetag)</bld>

This is a list of Tk text widget tag options that are applied to individual \
      characters in the line view. These options do not affect the main text \
      displays.

<bld>$pref(tabstops)</bld>

This defines the number of characters for each tabstop in the main display \
      windows. The default is 8.
    }

    # since we have embedded references to the preference labels in
    # the text, we need to perform substitutions. Because of this, if
    # you edit the above text, be sure to properly escape any dollar
    # signs that are not meant to be treated as a variable reference

    set text [subst -nocommands $text]
    do-text-info .help-preferences $title $text
}

######################################################################
#
# text formatting routines derived from Klondike
# Reproduced here with permission from their author.
#
# Copyright (C) 1993,1994 by John Heidemann <johnh@ficus.cs.ucla.edu>
# All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
# 1. Redistributions of source code must retain the above copyright
#    notice, this list of conditions and the following disclaimer.
# 2. Redistributions in binary form must reproduce the above copyright
#    notice, this list of conditions and the following disclaimer in the
#    documentation and/or other materials provided with the distribution.
# 3. The name of John Heidemann may not be used to endorse or promote products
#    derived from this software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY JOHN HEIDEMANN ``AS IS'' AND
# ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
# ARE DISCLAIMED.  IN NO EVENT SHALL JOHN HEIDEMANN BE LIABLE
# FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
# DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
# OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
# HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
# LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
# OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
# SUCH DAMAGE.
#
######################################################################
proc put-text {tw txt} {

    tk_messageBox -message "JMTODO put-text"
    $tw configure -font {Fixed 12}

    $tw configure -font -*-Times-Medium-R-Normal-*-14-*

    $tw tag configure bld -font -*-Times-Bold-R-Normal-*-14-*
    $tw tag configure cmp -font -*-Courier-Medium-R-Normal-*-12-*
    $tw tag configure hdr -font -*-Helvetica-Bold-R-Normal-*-16-* -underline 1
    $tw tag configure itl -font -*-Times-Medium-I-Normal-*-14-*
    $tw tag configure ttl -font -*-Helvetica-Bold-R-Normal-*-18-*
    #$tw tag configure h3 -font -*-Helvetica-Bold-R-Normal-*-14-*
    #$tw tag configure itl -font -*-Times-Medium-I-Normal-*-14-*
    #$tw tag configure rev -foreground white -background black


    $tw mark set insert 0.0

    set t $txt

    while {[regexp -indices {<([^@>]*)>} $t match inds] == 1} {

        set start [lindex $inds 0]
        set end [lindex $inds 1]
        set keyword [string range $t $start $end]

        set oldend [$tw index end]

        $tw insert end [string range $t 0 [expr {$start - 2}]]

        purge-all-tags $tw $oldend insert

        if {[string range $keyword 0 0] == "/"} {
            set keyword [string trimleft $keyword "/"]
            if {[info exists tags($keyword)] == 0} {
                error "end tag $keyword without beginning"
            }
            $tw tag add $keyword $tags($keyword) insert
            unset tags($keyword)
        } else {
            if {[info exists tags($keyword)] == 1} {
                error "nesting of begin tag $keyword"
            }
            set tags($keyword) [$tw index insert]
        }

        set t [string range $t [expr {$end + 2}] end]
    }

    set oldend [$tw index end]
    $tw insert end $t
    purge-all-tags $tw $oldend insert
}

proc purge-all-tags {w start end} {
    foreach tag [$w tag names $start] {
        $w tag remove $tag $start $end
    }
}

# Open one of the diffed files in an editor if possible
proc do-edit {} {
    debug-info "do-edit ()"
    global g
    global opts
    global finfo
    global w

    if {$g(activeWindow) == $w(LeftText)} {
        set fileno 1
    } elseif {$g(activeWindow) == $w(RightText)} {
        set fileno 2
    } else {
        set fileno 1
    }

    if {$finfo(tmp,$fileno)} {
        do-error "This file is not editable"
    } else {
        if {[string length [string trim $opts(editor)]] == 0} {
            simpleEd open $finfo(pth,$fileno)
        } elseif {[regexp "\\\$file" "$opts(editor)"] == 1} {
            set line [lindex [extract $g(currdiff)] [expr {($fileno-1) *2+1}]]
            set file $finfo(pth,$fileno)
            eval set commandline \"$opts(editor) &\"
            debug-info "exec $commandline"
            eval exec $commandline
        } else {
            debug-info "exec $opts(editor) \"{$finfo(pth,$fileno)}\" &"
            eval exec $opts(editor) "{$finfo(pth,$fileno)}" &
        }
    }
}

###############################################################################
# Save one of the editable diff panels.
###############################################################################
proc save-panel {side} {
    global finfo g w
    switch -- $side {
        left {set fileno 1;set widget $w(LeftText)}
        right {set fileno 2;set widget $w(RightText)}
        default {do-error "Unknown side \"$side\"";return 0}
    }
    if {$finfo(tmp,$fileno)} {
        do-error "This side is backed by a temporary/revision file and cannot be saved in place."
        return 0
    }
    if {$finfo(pth,$fileno) eq ""} {do-error "No target file is associated with this side.";return 0}
    if {[info exists g(diffReviewReady)] && !$g(diffReviewReady)} {
        do-error "No successful comparison; recompute before saving."
        return 0
    }
    if {[catch {set outcome [hlt:commitSide $side $fileno $widget]} msg]} {
        do-error "Cannot save reviewed side: $msg"
        return 0
    }
    if {$outcome eq "already-current"} {
        show-info "Side already current; original file untouched"
    } else {
        show-info "Side saved; recompute comparison before merging"
    }
    return 1
}

##########################################################################
# platform-specific stuff
##########################################################################
proc setAquaDialogStyle {toplevel} {
    if {[catch {tk::unsupported::MacWindowStyle style $toplevel moveableModal}] } {
        tk::unsupported::MacWindowStyle style $toplevel movableDBoxProc
    }
}

##########################################################################
# A simple editor, from Bryan Oakley.
##########################################################################
proc simpleEd {command args} {
    debug-info "simpleEd ($command $args)"
    global textfont

    switch -- $command {
    open {
            set filename [lindex $args 0]

            set w .editor
            set count 0
            while {[winfo exists ${w}$count]} {
                incr count 1
            }
            set w ${w}$count

            toplevel $w -borderwidth 2 -relief sunken
            wm title $w "$filename - Simple Editor"
            wm group $w .

            menu $w.menubar
            $w configure -menu $w.menubar
            $w.menubar add cascade -label "File" -menu $w.menubar.fileMenu
            $w.menubar add cascade -label "Edit" -menu $w.menubar.editMenu

            menu $w.menubar.fileMenu
            menu $w.menubar.editMenu

            $w.menubar.fileMenu add command -label "Save" -underline 1 \
              -command [list simpleEd save $filename $w]
            $w.menubar.fileMenu add command -label "Save As..." -underline 1 \
              -command [list simpleEd saveAs $filename $w]
            $w.menubar.fileMenu add separator
            $w.menubar.fileMenu add command -label "Exit" -underline 1 \
              -command [list simpleEd exit $w]

            $w.menubar.editMenu add command -label "Cut" -command [list event \
              generate $w.text <<Cut>>]
            $w.menubar.editMenu add command -label "Copy" -command \
              [list event generate $w.text <<Copy>>]
            $w.menubar.editMenu add command -label "Paste" -command \
              [list event generate $w.text <<Paste>>]

            text $w.text -wrap none -xscrollcommand [list $w.hsb set] \
              -yscrollcommand [list $w.vsb set] -borderwidth 0 -font $textfont
            scrollbar $w.vsb -orient vertical -command [list $w.text yview]
            scrollbar $w.hsb -orient horizontal -command [list $w.text xview]

            grid $w.text -row 0 -column 0 -sticky nsew
            grid $w.vsb -row 0 -column 1 -sticky ns
            grid $w.hsb -row 1 -column 0 -sticky ew

            grid columnconfigure $w 0 -weight 1
            grid columnconfigure $w 1 -weight 0
            grid rowconfigure $w 0 -weight 1
            grid rowconfigure $w 1 -weight 0

            set fd [open $filename]
            $w.text insert 1.0 [read $fd]
            close $fd
        }
    save {
            set filename [lindex $args 0]
            set w [lindex $args 1]
            set fd [open $filename w]
            puts $fd [$w.text get 1.0 "end-1c"]
            close $fd
        }
    saveAs {
            set filename [lindex $args 0]
            set w [lindex $args 1]
            set filename [tk_getSaveFile -initialfile $filename]
            if {$filename != ""} {
                simpleEd save $filename $w
            }
        }
    exit {
            set w [lindex $args 0]
            destroy $w
        }
    }
}

# end of simpleEd

# Copyright (c) 1998-2005, Bryan Oakley
# All Rights Reservered
#
# Bryan Oakley
# oakley@bardo.clearlight.com
#
# combobox v2.2.2 September 22, 2002
#
# a combobox / dropdown listbox (pick your favorite name) widget
# written in pure tcl
#
# this code is freely distributable without restriction, but is
# provided as-is with no warranty expressed or implied.
#
# thanks to the following people who provided beta test support or
# patches to the code (in no particular order):
#
# Scott Beasley     Alexandre Ferrieux      Todd Helfter
# Matt Gushee       Laurent Duperval        John Jackson
# Fred Rapp         Christopher Nelson
# Eric Galluzzo     Jean-Francois Moine
#
# A special thanks to Martin M. Hunt who provided several good ideas,
# and always with a patch to implement them. Jean-Francois Moine,
# Todd Helfter and John Jackson were also kind enough to send in some
# code patches.
#
# ... and many others over the years.

package provide combobox 2.2.2

namespace eval ::combobox {

    # this is the public interface
    namespace export combobox

    # these contain references to available options
    variable widgetOptions

    # these contain references to available commands and subcommands
    variable widgetCommands
    variable scanCommands
    variable listCommands
}

# ::combobox::combobox --
#
#     This is the command that gets exported. It creates a new
#     combobox widget.
#
# Arguments:
#
#     w        path of new widget to create
#     args     additional option/value pairs (eg: -background white, etc.)
#
# Results:
#
#     It creates the widget and sets up all of the default bindings
#
# Returns:
#
#     The name of the newly create widget

proc ::combobox::combobox {w args} {
    variable widgetOptions
    variable widgetCommands
    variable scanCommands
    variable listCommands

    # perform a one time initialization
    if {![info exists widgetOptions]} {
        Init
    }

    # build it...
    eval Build $w $args

    # set some bindings...
    SetBindings $w

    # and we are done!
    return $w
}

# ::combobox::Init --
#
#     Initialize the namespace variables. This should only be called
#     once, immediately prior to creating the first instance of the
#     widget
#
# Arguments:
#
#    none
#
# Results:
#
#     All state variables are set to their default values; all of
#     the option database entries will exist.
#
# Returns:
#
#     empty string

proc ::combobox::Init {} {
    variable widgetOptions
    variable widgetCommands
    variable scanCommands
    variable listCommands
    variable defaultEntryCursor

    array set widgetOptions [list -background \
      {background          Background} -bd -borderwidth -bg -background \
      -borderwidth {borderWidth         BorderWidth} -command \
      {command Command} -commandstate {commandState        State} \
      -cursor {cursor              Cursor} \
      -disabledbackground {disabledBackground  DisabledBackground} \
      -disabledforeground {disabledForeground  DisabledForeground} \
      -dropdownwidth {dropdownWidth       DropdownWidth} -editable \
      {editable            Editable} -fg -foreground -font \
      {font                Font} -foreground {foreground          Foreground} \
      -height {height              Height} \
      -highlightbackground {highlightBackground HighlightBackground} \
      -highlightcolor {highlightColor      HighlightColor} \
      -highlightthickness {highlightThickness  HighlightThickness} \
      -image {image               Image} -maxheight \
      {maxHeight           Height} -opencommand {opencommand         Command} \
      -relief {relief              Relief} \
      -selectbackground {selectBackground    Foreground} \
      -selectborderwidth {selectBorderWidth   BorderWidth} \
      -selectforeground {selectForeground    Background} -state \
      {state               State} -takefocus {takeFocus           TakeFocus} \
      -textvariable {textVariable        Variable} -value \
      {value               Value} -width {width               Width} \
      -xscrollcommand {xScrollCommand      ScrollCommand}]


    set widgetCommands [list bbox cget configure curselection delete get \
      icursor index insert list scan selection xview select toggle open close]

    set listCommands [list delete get index insert size]

    set scanCommands [list mark dragto]

    # why check for the Tk package? This lets us be sourced into
    # an interpreter that doesn't have Tk loaded, such as the slave
    # interpreter used by pkg_mkIndex. In theory it should have no
    # side effects when run
    if {[lsearch -exact [package names] "Tk"] != -1} {

        ##################################################################
        #- this initializes the option database. Kinda gross, but it works
        #- (I think).
        ##################################################################

        # the image used for the button...
        if {$::tcl_platform(platform) == "windows"} {
            image create bitmap ::combobox::bimage -data {
                #define down_arrow_width 12
                #define down_arrow_height 12
                static char down_arrow_bits[] = {
                    0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,
                    0xfc,0xf1,0xf8,0xf0,0x70,0xf0,0x20,0xf0,
                    0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00;
                }
            }
        } else {
            image create bitmap ::combobox::bimage -data {
                #define down_arrow_width 15
                #define down_arrow_height 15
                static char down_arrow_bits[] = {
                    0x00,0x80,0x00,0x80,0x00,0x80,0x00,0x80,
                    0x00,0x80,0xf8,0x8f,0xf0,0x87,0xe0,0x83,
                    0xc0,0x81,0x80,0x80,0x00,0x80,0x00,0x80,
                    0x00,0x80,0x00,0x80,0x00,0x80
                }
            }
        }

        # compute a widget name we can use to create a temporary widget
        set tmpWidget ".__tmp__"
        set count 0
        while {[winfo exists $tmpWidget] == 1} {
            set tmpWidget ".__tmp__$count"
            incr count
        }

        # get the scrollbar width. Because we try to be clever and draw our
        # own button instead of using a tk widget, we need to know what size
        # button to create. This little hack tells us the width of a scroll
        # bar.
        #
        # NB: we need to be sure and pick a window  that doesn't already
        # exist...
        scrollbar $tmpWidget
        set sb_width [winfo reqwidth $tmpWidget]
        destroy $tmpWidget

        # steal options from the entry widget
        # we want darn near all options, so we'll go ahead and do
        # them all. No harm done in adding the one or two that we
        # don't use.
        entry $tmpWidget
        foreach foo [$tmpWidget configure] {
            # the cursor option is special, so we'll save it in
            # a special way
            if {[lindex $foo 0] == "-cursor"} {
                set defaultEntryCursor [lindex $foo 4]
            }
            if {[llength $foo] == 5} {
                set option [lindex $foo 1]
                set value [lindex $foo 4]
                option add *Combobox.$option $value widgetDefault

                # these options also apply to the dropdown listbox
                if {[string compare $option "foreground"] == 0 || \
                  [string compare $option "background"] == 0 || \
                  [string compare $option "font"] == 0} {
                    option add *Combobox*ComboboxListbox.$option $value \
                      widgetDefault
                }
            }
        }
        destroy $tmpWidget

        # these are unique to us...
        option add *Combobox.dropdownWidth {} widgetDefault
        option add *Combobox.openCommand {} widgetDefault
        option add *Combobox.cursor {} widgetDefault
        option add *Combobox.commandState normal widgetDefault
        option add *Combobox.editable 1 widgetDefault
        option add *Combobox.maxHeight 10 widgetDefault
        option add *Combobox.height 0
    }

    # set class bindings
    SetClassBindings
}

# ::combobox::SetClassBindings --
#
#    Sets up the default bindings for the widget class
#
#    this proc exists since it's The Right Thing To Do, but
#    I haven't had the time to figure out how to do all the
#    binding stuff on a class level. The main problem is that
#    the entry widget must have focus for the insertion cursor
#    to be visible. So, I either have to have the entry widget
#    have the Combobox bindtag, or do some fancy juggling of
#    events or some such. What a pain.
#
# Arguments:
#
#    none
#
# Returns:
#
#    empty string

proc ::combobox::SetClassBindings {} {

    # make sure we clean up after ourselves...
    bind Combobox <Destroy> [list ::combobox::DestroyHandler %W]

    # this will (hopefully) close (and lose the grab on) the
    # listbox if the user clicks anywhere outside of it. Note
    # that on Windows, you can click on some other app and
    # the listbox will still be there, because tcl won't see
    # that button click
    set this {[::combobox::convert %W -W]}
    bind Combobox <Any-ButtonPress> "$this close"
    bind Combobox <Any-ButtonRelease> "$this close"

    # this helps (but doesn't fully solve) focus issues. The general
    # idea is, whenever the frame gets focus it gets passed on to
    # the entry widget
    #bind Combobox <FocusIn> {::combobox::tkTabToWindow \
        #[::combobox::convert %W -W].entry}

    # this closes the listbox if we get hidden
    bind Combobox <Unmap> {[::combobox::convert %W -W] close}

    return ""
}

# ::combobox::SetBindings --
#
#    here's where we do most of the binding foo. I think there's probably
#    a few bindings I ought to add that I just haven't thought
#    about...
#
#    I'm not convinced these are the proper bindings. Ideally all
#    bindings should be on "Combobox", but because of my juggling of
#    bindtags I'm not convinced thats what I want to do. But, it all
#    seems to work, its just not as robust as it could be.
#
# Arguments:
#
#    w    widget pathname
#
# Returns:
#
#    empty string

proc ::combobox::SetBindings {w} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    # juggle the bindtags. The basic idea here is to associate the
    # widget name with the entry widget, so if a user does a bind
    # on the combobox it will get handled properly since it is
    # the entry widget that has keyboard focus.
    bindtags $widgets(entry) [concat $widgets(this) [bindtags $widgets(entry)]]

    bindtags $widgets(button) [concat $widgets(this) \
      [bindtags $widgets(button)]]

    # override the default bindings for tab and shift-tab. The
    # focus procs take a widget as their only parameter and we
    # want to make sure the right window gets used (for shift-
    # tab we want it to appear as if the event was generated
    # on the frame rather than the entry.
    #bind $widgets(entry) <Tab> "::combobox::tkTabToWindow \[tk_focusNext \
        #$widgets(entry)\]; break"
    #bind $widgets(entry) <Shift-Tab> \
        #"::combobox::tkTabToWindow \[tk_focusPrev $widgets(this)\]; break"

    # this makes our "button" (which is actually a label)
    # do the right thing
    bind $widgets(button) <ButtonPress-1> [list $widgets(this) toggle]

    # this lets the autoscan of the listbox work, even if they
    # move the cursor over the entry widget.
    bind $widgets(entry) <B1-Enter> "break"

    bind $widgets(listbox) <ButtonRelease-1> "::combobox::Select \
      [list $widgets(this)] \[$widgets(listbox) nearest %y\]; break"

    bind $widgets(vsb) <ButtonPress-1> {continue}
    bind $widgets(vsb) <ButtonRelease-1> {continue}

    bind $widgets(listbox) <Any-Motion> {
        %W selection clear 0 end
        %W activate @%x,%y
        %W selection anchor @%x,%y
        %W selection set @%x,%y @%x,%y
        # need to do a yview if the cursor goes off the top
        # or bottom of the window... (or do we?)
    }

    # these events need to be passed from the entry widget
    # to the listbox, or otherwise need some sort of special
    # handling.
    foreach event [list <Up> <Down> <Tab> <Return> <Escape> <Next> <Prior> \
      <Double-1> <1> <Any-KeyPress> <FocusIn> <FocusOut>] {
        bind $widgets(entry) $event [list ::combobox::HandleEvent \
          $widgets(this) $event]
    }

    # like the other events, <MouseWheel> needs to be passed from
    # the entry widget to the listbox. However, in this case we
    # need to add an additional parameter
    catch {
        bind $widgets(entry) <MouseWheel> [list ::combobox::HandleEvent \
          $widgets(this) <MouseWheel> %D]
    }
}

# ::combobox::Build --
#
#    This does all of the work necessary to create the basic
#    combobox.
#
# Arguments:
#
#    w        widget name
#    args     additional option/value pairs
#
# Results:
#
#    Creates a new widget with the given name. Also creates a new
#    namespace patterened after the widget name, as a child namespace
#    to ::combobox
#
# Returns:
#
#    the name of the widget

proc ::combobox::Build {w args} {
    variable widgetOptions

    if {[winfo exists $w]} {
        error "window name \"$w\" already exists"
    }

    # create the namespace for this instance, and define a few
    # variables
    namespace eval ::combobox::$w {

        variable ignoreTrace 0
        variable oldFocus {}
        variable oldGrab {}
        variable oldValue {}
        variable options
        variable this
        variable widgets

        set widgets(foo) foo ;# coerce into an array
        set options(foo) foo ;# coerce into an array

        unset widgets(foo)
        unset options(foo)
    }

    # import the widgets and options arrays into this proc so
    # we don't have to use fully qualified names, which is a
    # pain.
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    # this is our widget -- a frame of class Combobox. Naturally,
    # it will contain other widgets. We create it here because
    # we need it in order to set some default options.
    set widgets(this) [frame $w -class Combobox -takefocus 0]
    set widgets(entry) [entry $w.entry -takefocus 1]
    set widgets(button) [label $w.button -takefocus 0]

    # this defines all of the default options. We get the
    # values from the option database. Note that if an array
    # value is a list of length one it is an alias to another
    # option, so we just ignore it
    foreach name [array names widgetOptions] {
        if {[llength $widgetOptions($name)] == 1} continue

        set optName [lindex $widgetOptions($name) 0]
        set optClass [lindex $widgetOptions($name) 1]

        set value [option get $w $optName $optClass]
        set options($name) $value
    }

    # a couple options aren't available in earlier versions of
    # tcl, so we'll set them to sane values. For that matter, if
    # they exist but are empty, set them to sane values.
    if {[string length $options(-disabledforeground)] == 0} {
        set options(-disabledforeground) $options(-foreground)
    }
    if {[string length $options(-disabledbackground)] == 0} {
        set options(-disabledbackground) $options(-background)
    }

    # if -value is set to null, we'll remove it from our
    # local array. The assumption is, if the user sets it from
    # the option database, they will set it to something other
    # than null (since it's impossible to determine the difference
    # between a null value and no value at all).
    if {[info exists options(-value)] && [string length $options(-value)] == \
      0} {
        unset options(-value)
    }

    # we will later rename the frame's widget proc to be our
    # own custom widget proc. We need to keep track of this
    # new name, so we'll define and store it here...
    set widgets(frame) ::combobox::${w}::$w

    # gotta do this sooner or later. Might as well do it now
    pack $widgets(entry) -side left -fill both -expand yes
    pack $widgets(button) -side right -fill y -expand no

    # I should probably do this in a catch, but for now it's
    # good enough... What it does, obviously, is put all of
    # the option/values pairs into an array. Make them easier
    # to handle later on...
    array set options $args

    # now, the dropdown list... the same renaming nonsense
    # must go on here as well...
    set widgets(dropdown) [toplevel $w.top]
    set widgets(listbox) [listbox $w.top.list]
    set widgets(vsb) [scrollbar $w.top.vsb]

    pack $widgets(listbox) -side left -fill both -expand y

    # fine tune the widgets based on the options (and a few
    # arbitrary values...)

    # NB: we are going to use the frame to handle the relief
    # of the widget as a whole, so the entry widget will be
    # flat. This makes the button which drops down the list
    # to appear "inside" the entry widget.

    $widgets(vsb) configure -command "$widgets(listbox) yview" \
      -highlightthickness 0

    $widgets(button) configure -highlightthickness 0 -borderwidth 1 \
      -relief raised -width [expr {[winfo reqwidth $widgets(vsb)] - 2}]

    $widgets(entry) configure -borderwidth 0 -relief flat -highlightthickness 0

    $widgets(dropdown) configure -borderwidth 1 -relief sunken

    $widgets(listbox) configure -selectmode browse \
      -background [$widgets(entry) cget -bg] -yscrollcommand \
      "$widgets(vsb) set" -exportselection false -borderwidth 0


    # do some window management foo on the dropdown window
    # There seems to be some order dependency here on some platforms
    wm transient $widgets(dropdown) [winfo toplevel $w]
    wm group $widgets(dropdown) [winfo parent $w]
    wm resizable $widgets(dropdown) 0 0
    wm overrideredirect $widgets(dropdown) 1
    wm withdraw $widgets(dropdown)

    # this moves the original frame widget proc into our
    # namespace and gives it a handy name
    rename ::$w $widgets(frame)

    # now, create our widget proc. Obviously (?) it goes in
    # the global namespace. All combobox widgets will actually
    # share the same widget proc to cut down on the amount of
    # bloat.
    proc ::$w {command args} "eval ::combobox::WidgetProc $w \$command \$args"


    # ok, the thing exists... let's do a bit more configuration.
    if {[catch "::combobox::Configure [list $widgets(this)] [array get \
      options]" error]} {
        catch {destroy $w}
        error "internal error: $error"
    }

    return ""
}

# ::combobox::HandleEvent --
#
#    this proc handles events from the entry widget that we want
#    handled specially (typically, to allow navigation of the list
#    even though the focus is in the entry widget)
#
# Arguments:
#
#    w       widget pathname
#    event   a string representing the event (not necessarily an
#            actual event)
#    args    additional arguments required by particular events

proc ::combobox::HandleEvent {w event args} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options
    upvar ::combobox::${w}::oldValue oldValue

    # for all of these events, if we have a special action we'll
    # do that and do a "return -code break" to keep additional
    # bindings from firing. Otherwise we'll let the event fall
    # on through.
    switch -- $event {
    "<MouseWheel>" {
            if {[winfo ismapped $widgets(dropdown)]} {
                set D [lindex $args 0]
                # the '120' number in the following expression has
                # it's genesis in the tk bind manpage, which suggests
                # that the smallest value of %D for mousewheel events
                # will be 120. The intent is to scroll one line at a time.
                $widgets(listbox) yview scroll [expr {-($D/120)}] units
            }
        }
    "<Any-KeyPress>" {
            # if the widget is editable, clear the selection.
            # this makes it more obvious what will happen if the
            # user presses <Return> (and helps our code know what
            # to do if the user presses return)
            if {$options(-editable)} {
                $widgets(listbox) see 0
                $widgets(listbox) selection clear 0 end
                $widgets(listbox) selection anchor 0
                $widgets(listbox) activate 0
            }
        }
    "<FocusIn>" {
            set oldValue [$widgets(entry) get]
        }
    "<FocusOut>" {
            if {![winfo ismapped $widgets(dropdown)]} {
                # did the value change?
                set newValue [$widgets(entry) get]
                if {$oldValue != $newValue} {
                    CallCommand $widgets(this) $newValue
                }
            }
        }
    "<1>" {
            set editable [::combobox::GetBoolean $options(-editable)]
            if {!$editable} {
                if {[winfo ismapped $widgets(dropdown)]} {
                    $widgets(this) close
                    return -code break
                } else {
                    if {$options(-state) != "disabled"} {
                        $widgets(this) open
                        return -code break
                    }
                }
            }
        }
    "<Double-1>" {
            if {$options(-state) != "disabled"} {
                $widgets(this) toggle
                return -code break
            }
        }
    "<Tab>" {
            if {[winfo ismapped $widgets(dropdown)]} {
                ::combobox::Find $widgets(this) 0
                return -code break
            } else {
                ::combobox::SetValue $widgets(this) [$widgets(this) get]
            }
        }
    "<Escape>" {
            #            $widgets(entry) delete 0 end
            #            $widgets(entry) insert 0 $oldValue
            if {[winfo ismapped $widgets(dropdown)]} {
                $widgets(this) close
                return -code break
            }
        }
    "<Return>" {
            # did the value change?
            set newValue [$widgets(entry) get]
            if {$oldValue != $newValue} {
                CallCommand $widgets(this) $newValue
            }

            if {[winfo ismapped $widgets(dropdown)]} {
                ::combobox::Select $widgets(this) \
                  [$widgets(listbox) curselection]
                return -code break
            }

        }
    "<Next>" {
            $widgets(listbox) yview scroll 1 pages
            set index [$widgets(listbox) index @0,0]
            $widgets(listbox) see $index
            $widgets(listbox) activate $index
            $widgets(listbox) selection clear 0 end
            $widgets(listbox) selection anchor $index
            $widgets(listbox) selection set $index

        }
    "<Prior>" {
            $widgets(listbox) yview scroll -1 pages
            set index [$widgets(listbox) index @0,0]
            $widgets(listbox) activate $index
            $widgets(listbox) see $index
            $widgets(listbox) selection clear 0 end
            $widgets(listbox) selection anchor $index
            $widgets(listbox) selection set $index
        }
    "<Down>" {
            if {[winfo ismapped $widgets(dropdown)]} {
                ::combobox::tkListboxUpDown $widgets(listbox) 1
                return -code break
            } else {
                if {$options(-state) != "disabled"} {
                    $widgets(this) open
                    return -code break
                }
            }
        }
    "<Up>" {
            if {[winfo ismapped $widgets(dropdown)]} {
                ::combobox::tkListboxUpDown $widgets(listbox) -1
                return -code break
            } else {
                if {$options(-state) != "disabled"} {
                    $widgets(this) open
                    return -code break
                }
            }
        }
    }

    return ""
}

# ::combobox::DestroyHandler {w} --
#
#    Cleans up after a combobox widget is destroyed
#
# Arguments:
#
#    w    widget pathname
#
# Results:
#
#    The namespace that was created for the widget is deleted,
#    and the widget proc is removed.

proc ::combobox::DestroyHandler {w} {

    # if the widget actually being destroyed is of class Combobox,
    # crush the namespace and kill the proc. Get it? Crush. Kill.
    # Destroy. Heh. Danger Will Robinson! Oh, man! I'm so funny it
    # brings tears to my eyes.
    if {[string compare [winfo class $w] "Combobox"] == 0} {
        upvar ::combobox::${w}::widgets widgets
        upvar ::combobox::${w}::options options

        # delete the namespace and the proc which represents
        # our widget
        namespace delete ::combobox::$w
        rename $w {}
    }

    return ""
}

# ::combobox::Find
#
#    finds something in the listbox that matches the pattern in the
#    entry widget and selects it
#
#    N.B. I'm not convinced this is working the way it ought to. It
#    works, but is the behavior what is expected? I've also got a gut
#    feeling that there's a better way to do this, but I'm too lazy to
#    figure it out...
#
# Arguments:
#
#    w      widget pathname
#    exact  boolean; if true an exact match is desired
#
# Returns:
#
#    Empty string

proc ::combobox::Find {w {exact 0}} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    ## *sigh* this logic is rather gross and convoluted. Surely
    ## there is a more simple, straight-forward way to implement
    ## all this. As the saying goes, I lack the time to make it
    ## shorter...

    # use what is already in the entry widget as a pattern
    set pattern [$widgets(entry) get]

    if {[string length $pattern] == 0} {
        # clear the current selection
        $widgets(listbox) see 0
        $widgets(listbox) selection clear 0 end
        $widgets(listbox) selection anchor 0
        $widgets(listbox) activate 0
        return
    }

    # we're going to be searching this list...
    set list [$widgets(listbox) get 0 end]

    # if we are doing an exact match, try to find,
    # well, an exact match
    set exactMatch -1
    if {$exact} {
        set exactMatch [lsearch -exact $list $pattern]
    }

    # search for it. We'll try to be clever and not only
    # search for a match for what they typed, but a match for
    # something close to what they typed. We'll keep removing one
    # character at a time from the pattern until we find a match
    # of some sort.
    set index -1
    while {$index == -1 && [string length $pattern]} {
        set index [lsearch -glob $list "$pattern*"]
        if {$index == -1} {
            regsub {.$} $pattern {} pattern
        }
    }

    # this is the item that most closely matches...
    set thisItem [lindex $list $index]

    # did we find a match? If so, do some additional munging...
    if {$index != -1} {

        # we need to find the part of the first item that is
        # unique WRT the second... I know there's probably a
        # simpler way to do this...

        set nextIndex [expr {$index + 1}]
        set nextItem [lindex $list $nextIndex]

        # we don't really need to do much if the next
        # item doesn't match our pattern...
        if {[string match $pattern* $nextItem]} {
            # ok, the next item matches our pattern, too
            # now the trick is to find the first character
            # where they *don't* match...
            set marker [string length $pattern]
            while {$marker <= [string length $pattern]} {
                set a [string index $thisItem $marker]
                set b [string index $nextItem $marker]
                if {[string compare $a $b] == 0} {
                    append pattern $a
                    incr marker
                } else {
                    break
                }
            }
        } else {
            set marker [string length $pattern]
        }

    } else {
        set marker end
        set index 0
    }

    # ok, we know the pattern and what part is unique;
    # update the entry widget and listbox appropriately
    if {$exact && $exactMatch == -1} {
        # this means we didn't find an exact match
        $widgets(listbox) selection clear 0 end
        $widgets(listbox) see $index

    } elseif {!$exact} {
        # this means we found something, but it isn't an exact
        # match. If we find something that *is* an exact match we
        # don't need to do the following, since it would merely
        # be replacing the data in the entry widget with itself
        set oldstate [$widgets(entry) cget -state]
        $widgets(entry) configure -state normal
        $widgets(entry) delete 0 end
        $widgets(entry) insert end $thisItem
        $widgets(entry) selection clear
        $widgets(entry) selection range $marker end
        $widgets(listbox) activate $index
        $widgets(listbox) selection clear 0 end
        $widgets(listbox) selection anchor $index
        $widgets(listbox) selection set $index
        $widgets(listbox) see $index
        $widgets(entry) configure -state $oldstate
    }
}

# ::combobox::Select --
#
#    selects an item from the list and sets the value of the combobox
#    to that value
#
# Arguments:
#
#    w      widget pathname
#    index  listbox index of item to be selected
#
# Returns:
#
#    empty string

proc ::combobox::Select {w index} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    # the catch is because I'm sloppy -- presumably, the only time
    # an error will be caught is if there is no selection.
    if {![catch {set data [$widgets(listbox) get [lindex $index 0]]}]} {
        ::combobox::SetValue $widgets(this) $data

        $widgets(listbox) selection clear 0 end
        $widgets(listbox) selection anchor $index
        $widgets(listbox) selection set $index

    }
    $widgets(entry) selection range 0 end

    $widgets(this) close

    return ""
}

# ::combobox::HandleScrollbar --
#
#    causes the scrollbar of the dropdown list to appear or disappear
#    based on the contents of the dropdown listbox
#
# Arguments:
#
#    w       widget pathname
#    action  the action to perform on the scrollbar
#
# Returns:
#
#    an empty string

proc ::combobox::HandleScrollbar {w {action "unknown"}} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    if {$options(-height) == 0} {
        set hlimit $options(-maxheight)
    } else {
        set hlimit $options(-height)
    }

    switch -- $action {
    "grow" {
            if {$hlimit > 0 && [$widgets(listbox) size] > $hlimit} {
                pack $widgets(vsb) -side right -fill y -expand n
            }
        }
    "shrink" {
            if {$hlimit > 0 && [$widgets(listbox) size] <= $hlimit} {
                pack forget $widgets(vsb)
            }
        }
    "crop" {
            # this means the window was cropped and we definitely
            # need a scrollbar no matter what the user wants
            pack $widgets(vsb) -side right -fill y -expand n
        }
    default {
            if {$hlimit > 0 && [$widgets(listbox) size] > $hlimit} {
                pack $widgets(vsb) -side right -fill y -expand n
            } else {
                pack forget $widgets(vsb)
            }
        }
    }

    return ""
}

# ::combobox::ComputeGeometry --
#
#    computes the geometry of the dropdown list based on the size of the
#    combobox...
#
# Arguments:
#
#    w     widget pathname
#
# Returns:
#
#    the desired geometry of the listbox

proc ::combobox::ComputeGeometry {w} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    if {$options(-height) == 0 && $options(-maxheight) != "0"} {
        # if this is the case, count the items and see if
        # it exceeds our maxheight. If so, set the listbox
        # size to maxheight...
        set nitems [$widgets(listbox) size]
        if {$nitems > $options(-maxheight)} {
            # tweak the height of the listbox
            $widgets(listbox) configure -height $options(-maxheight)
        } else {
            # un-tweak the height of the listbox
            $widgets(listbox) configure -height 0
        }
        update idletasks
    }

    # compute height and width of the dropdown list
    set bd [$widgets(dropdown) cget -borderwidth]
    set height [expr {[winfo reqheight $widgets(dropdown)] + $bd + $bd}]
    if {[string length $options(-dropdownwidth)] == 0 || \
      $options(-dropdownwidth) == 0} {
        set width [winfo width $widgets(this)]
    } else {
        set m [font measure [$widgets(listbox) cget -font] "m"]
        set width [expr {$options(-dropdownwidth) * $m}]
    }

    # figure out where to place it on the screen, trying to take into
    # account we may be running under some virtual window manager
    set screenWidth [winfo screenwidth $widgets(this)]
    set screenHeight [winfo screenheight $widgets(this)]
    set rootx [winfo rootx $widgets(this)]
    set rooty [winfo rooty $widgets(this)]
    set vrootx [winfo vrootx $widgets(this)]
    set vrooty [winfo vrooty $widgets(this)]

    # the x coordinate is simply the rootx of our widget, adjusted for
    # the virtual window. We won't worry about whether the window will
    # be offscreen to the left or right -- we want the illusion that it
    # is part of the entry widget, so if part of the entry widget is off-
    # screen, so will the list. If you want to change the behavior,
    # simply change the if statement... (and be sure to update this
    # comment!)
    set x [expr {$rootx + $vrootx}]
    if {0} {
        set rightEdge [expr {$x + $width}]
        if {$rightEdge > $screenWidth} {
            set x [expr {$screenWidth - $width}]
        }
        if {$x < 0} {
            set x 0
        }
    }

    # the y coordinate is the rooty plus vrooty offset plus
    # the height of the static part of the widget plus 1 for a
    # tiny bit of visual separation...
    set y [expr {$rooty + $vrooty + [winfo reqheight $widgets(this)] + 1}]
    set bottomEdge [expr {$y + $height}]

    if {$bottomEdge >= $screenHeight} {
        # ok. Fine. Pop it up above the entry widget isntead of
        # below.
        set y [expr {($rooty - $height - 1) + $vrooty}]

        if {$y < 0} {
            # this means it extends beyond our screen. How annoying.
            # Now we'll try to be real clever and either pop it up or
            # down, depending on which way gives us the biggest list.
            # then, we'll trim the list to fit and force the use of
            # a scrollbar

            # (sadly, for windows users this measurement doesn't
            # take into consideration the height of the taskbar,
            # but don't blame me -- there isn't any way to detect
            # it or figure out its dimensions. The same probably
            # applies to any window manager with some magic windows
            # glued to the top or bottom of the screen)

            if {$rooty > [expr {$screenHeight / 2}]} {
                # we are in the lower half of the screen --
                # pop it up. Y is zero; that parts easy. The height
                # is simply the y coordinate of our widget, minus
                # a pixel for some visual separation. The y coordinate
                # will be the topof the screen.
                set y 1
                set height [expr {$rooty - 1 - $y}]

            } else {
                # we are in the upper half of the screen --
                # pop it down
                set y [expr {$rooty + $vrooty + [winfo reqheight \
                  $widgets(this)] + 1}]
                set height [expr {$screenHeight - $y}]

            }

            # force a scrollbar
            HandleScrollbar $widgets(this) crop
        }
    }

    if {$y < 0} {
        # hmmm. Bummer.
        set y 0
        set height $screenheight
    }

    set geometry [format "=%dx%d+%d+%d" $width $height $x $y]

    return $geometry
}

# ::combobox::DoInternalWidgetCommand --
#
#    perform an internal widget command, then mung any error results
#    to look like it came from our megawidget. A lot of work just to
#    give the illusion that our megawidget is an atomic widget
#
# Arguments:
#
#    w           widget pathname
#    subwidget   pathname of the subwidget
#    command     subwidget command to be executed
#    args        arguments to the command
#
# Returns:
#
#    The result of the subwidget command, or an error

proc ::combobox::DoInternalWidgetCommand {w subwidget command args} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    set subcommand $command
    set command [concat $widgets($subwidget) $command $args]
    if {[catch $command result]} {
        # replace the subwidget name with the megawidget name
        regsub $widgets($subwidget) $result $widgets(this) result

        # replace specific instances of the subwidget command
        # with our megawidget command
        switch -- $subwidget,$subcommand {
        listbox,index {
                regsub "index" $result "list index" result
            }
        listbox,insert {
                regsub "insert" $result "list insert" result
            }
        listbox,delete {
                regsub "delete" $result "list delete" result
            }
        listbox,get {
                regsub "get" $result "list get" result
            }
        listbox,size {
                regsub "size" $result "list size" result
            }
        }
        error $result

    } else {
        return $result
    }
}


# ::combobox::WidgetProc --
#
#    This gets uses as the widgetproc for an combobox widget.
#    Notice where the widget is created and you'll see that the
#    actual widget proc merely evals this proc with all of the
#    arguments intact.
#
#    Note that some widget commands are defined "inline" (ie:
#    within this proc), and some do most of their work in
#    separate procs. This is merely because sometimes it was
#    easier to do it one way or the other.
#
# Arguments:
#
#    w         widget pathname
#    command   widget subcommand
#    args      additional arguments; varies with the subcommand
#
# Results:
#
#    Performs the requested widget command

proc ::combobox::WidgetProc {w command args} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options
    upvar ::combobox::${w}::oldFocus oldFocus
    upvar ::combobox::${w}::oldFocus oldGrab

    set command [::combobox::Canonize $w command $command]

    # this is just shorthand notation...
    set doWidgetCommand [list ::combobox::DoInternalWidgetCommand \
      $widgets(this)]

    if {$command == "list"} {
        # ok, the next argument is a list command; we'll
        # rip it from args and append it to command to
        # create a unique internal command
        #
        # NB: because of the sloppy way we are doing this,
        # we'll also let the user enter our secret command
        # directly (eg: listinsert, listdelete), but we
        # won't document that fact
        set command "list-[lindex $args 0]"
        set args [lrange $args 1 end]
    }

    set result ""

    # many of these commands are just synonyms for specific
    # commands in one of the subwidgets. We'll get them out
    # of the way first, then do the custom commands.
    switch -- $command {
    bbox -
    delete -
    get -
    icursor -
    index -
    insert -
    scan -
    selection -
    xview {
            set result [eval $doWidgetCommand entry $command $args]
        }
    list-get {
            set result [eval $doWidgetCommand listbox get $args]
        }
    list-index {
            set result [eval $doWidgetCommand listbox index $args]
        }
    list-size {
            set result [eval $doWidgetCommand listbox size $args]
        }
    select {
            if {[llength $args] == 1} {
                set index [lindex $args 0]
                set result [Select $widgets(this) $index]
            } else {
                error "usage: $w select index"
            }
        }
    subwidget {
            set knownWidgets [list button entry listbox dropdown vsb]
            if {[llength $args] == 0} {
                return $knownWidgets
            }

            set name [lindex $args 0]
            if {[lsearch $knownWidgets $name] != -1} {
                set result $widgets($name)
            } else {
                error "unknown subwidget $name"
            }
        }
    curselection {
            set result [eval $doWidgetCommand listbox curselection]
        }
    list-insert {
            eval $doWidgetCommand listbox insert $args
            set result [HandleScrollbar $w "grow"]
        }
    list-delete {
            eval $doWidgetCommand listbox delete $args
            set result [HandleScrollbar $w "shrink"]
        }
    toggle {
            # ignore this command if the widget is disabled...
            if {$options(-state) == "disabled"} return

            # pops down the list if it is not, hides it
            # if it is...
            if {[winfo ismapped $widgets(dropdown)]} {
                set result [$widgets(this) close]
            } else {
                set result [$widgets(this) open]
            }
        }
    open {

            # if this is an editable combobox, the focus should
            # be set to the entry widget
            if {$options(-editable)} {
                focus $widgets(entry)
                $widgets(entry) select range 0 end
                $widgets(entry) icur end
            }

            # if we are disabled, we won't allow this to happen
            if {$options(-state) == "disabled"} {
                return 0
            }

            # if there is a -opencommand, execute it now
            if {[string length $options(-opencommand)] > 0} {
                # hmmm... should I do a catch, or just let the normal
                # error handling handle any errors? For now, the latter...
                uplevel \#0 $options(-opencommand)
            }

            # compute the geometry of the window to pop up, and set
            # it, and force the window manager to take notice
            # (even if it is not presently visible).
            #
            # this isn't strictly necessary if the window is already
            # mapped, but we'll go ahead and set the geometry here
            # since its harmless and *may* actually reset the geometry
            # to something better in some weird case.
            set geometry [::combobox::ComputeGeometry $widgets(this)]
            wm geometry $widgets(dropdown) $geometry
            update idletasks

            # if we are already open, there's nothing else to do
            if {[winfo ismapped $widgets(dropdown)]} {
                return 0
            }

            # save the widget that currently has the focus; we'll restore
            # the focus there when we're done
            set oldFocus [focus]

            # ok, tweak the visual appearance of things and
            # make the list pop up
            $widgets(button) configure -relief sunken
            raise $widgets(dropdown)
            wm deiconify $widgets(dropdown)
            tkwait visibility $widgets(dropdown)
            focus -force $widgets(dropdown)

            # force focus to the entry widget so we can handle keypress
            # events for traversal
            focus -force $widgets(entry)

            # select something by default, but only if its an
            # exact match...
            ::combobox::Find $widgets(this) 1

            # save the current grab state for the display containing
            # this widget. We'll restore it when we close the dropdown
            # list
            set status "none"
            set grab [grab current $widgets(this)]
            if {$grab != ""} {
                set status [grab status $grab]
            }
            set oldGrab [list $grab $status]
            unset grab status

            # *gasp* do a global grab!!! Mom always told me not to
            # do things like this, but sometimes a man's gotta do
            # what a man's gotta do.
            raise $widgets(dropdown)
            grab -global $widgets(this)

            # fake the listbox into thinking it has focus. This is
            # necessary to get scanning initialized properly in the
            # listbox.
            event generate $widgets(listbox) <B1-Enter>

            return 1
        }
    close {
            # if we are already closed, don't do anything...
            if {![winfo ismapped $widgets(dropdown)]} {
                return 0
            }

            # restore the focus and grab, but ignore any errors...
            # we're going to be paranoid and release the grab before
            # trying to set any other grab because we really really
            # really want to make sure the grab is released.
            catch {focus $oldFocus} result
            catch {grab release $widgets(this)}
            catch {
                set status [lindex $oldGrab 1]
                if {$status == "global"} {
                    grab -global [lindex $oldGrab 0]
                } elseif {$status == "local"} {
                    grab [lindex $oldGrab 0]
                }
                unset status
            }

            # hides the listbox
            $widgets(button) configure -relief raised
            wm withdraw $widgets(dropdown)

            # select the data in the entry widget. Not sure
            # why, other than observation seems to suggest that's
            # what windows widgets do.
            set editable [::combobox::GetBoolean $options(-editable)]
            if {$editable} {
                $widgets(entry) selection range 0 end
                $widgets(button) configure -relief raised
            }


            # magic tcl stuff (see tk.tcl in the distribution
            # lib directory)
            ::combobox::tkCancelRepeat

            return 1
        }
    cget {
            if {[llength $args] != 1} {
                error "wrong # args: should be $w cget option"
            }
            set opt [::combobox::Canonize $w option [lindex $args 0]]

            if {$opt == "-value"} {
                set result [$widgets(entry) get]
            } else {
                set result $options($opt)
            }
        }
    configure {
            set result [eval ::combobox::Configure {$w} $args]
        }
    default {
            error "bad option \"$command\""
        }
    }

    return $result
}

# ::combobox::Configure --
#
#    Implements the "configure" widget subcommand
#
# Arguments:
#
#    w      widget pathname
#    args   zero or more option/value pairs (or a single option)
#
# Results:
#
#    Performs typcial "configure" type requests on the widget

proc ::combobox::Configure {w args} {
    variable widgetOptions
    variable defaultEntryCursor

    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    if {[llength $args] == 0} {
        # hmmm. User must be wanting all configuration information
        # note that if the value of an array element is of length
        # one it is an alias, which needs to be handled slightly
        # differently
        set results {}
        foreach opt [lsort [array names widgetOptions]] {
            if {[llength $widgetOptions($opt)] == 1} {
                set alias $widgetOptions($opt)
                set optName $widgetOptions($alias)
                lappend results [list $opt $optName]
            } else {
                set optName [lindex $widgetOptions($opt) 0]
                set optClass [lindex $widgetOptions($opt) 1]
                set default [option get $w $optName $optClass]
                if {[info exists options($opt)]} {
                    lappend results [list $opt $optName $optClass $default \
                      $options($opt)]
                } else {
                    lappend results [list $opt $optName $optClass $default ""]
                }
            }
        }

        return $results
    }

    # one argument means we are looking for configuration
    # information on a single option
    if {[llength $args] == 1} {
        set opt [::combobox::Canonize $w option [lindex $args 0]]

        set optName [lindex $widgetOptions($opt) 0]
        set optClass [lindex $widgetOptions($opt) 1]
        set default [option get $w $optName $optClass]
        set results [list $opt $optName $optClass $default $options($opt)]
        return $results
    }

    # if we have an odd number of values, bail.
    if {[expr {[llength $args]%2}] == 1} {
        # hmmm. An odd number of elements in args
        error "value for \"[lindex $args end]\" missing"
    }

    # Great. An even number of options. Let's make sure they
    # are all valid before we do anything. Note that Canonize
    # will generate an error if it finds a bogus option; otherwise
    # it returns the canonical option name
    foreach {name value} $args {
        set name [::combobox::Canonize $w option $name]
        set opts($name) $value
    }

    # process all of the configuration options
    # some (actually, most) options require us to
    # do something, like change the attributes of
    # a widget or two. Here's where we do that...
    #
    # note that the handling of disabledforeground and
    # disabledbackground is a little wonky. First, we have
    # to deal with backwards compatibility (ie: tk 8.3 and below
    # didn't have such options for the entry widget), and
    # we have to deal with the fact we might want to disable
    # the entry widget but use the normal foreground/background
    # for when the combobox is not disabled, but not editable either.

    set updateVisual 0
    foreach option [array names opts] {
        set newValue $opts($option)
        if {[info exists options($option)]} {
            set oldValue $options($option)
        }

        switch -- $option {
        -background {
                set updateVisual 1
                set options($option) $newValue
            }
        -borderwidth {
                $widgets(frame) configure -borderwidth $newValue
                set options($option) $newValue
            }
        -command {
                # nothing else to do...
                set options($option) $newValue
            }
        -commandstate {
                # do some value checking...
                if {$newValue != "normal" && $newValue != "disabled"} {
                    set options($option) $oldValue
                    set message "bad state value \"$newValue\";"
                    append message " must be normal or disabled"
                    error $message
                }
                set options($option) $newValue
            }
        -cursor {
                $widgets(frame) configure -cursor $newValue
                $widgets(entry) configure -cursor $newValue
                $widgets(listbox) configure -cursor $newValue
                set options($option) $newValue
            }
        -disabledforeground {
                set updateVisual 1
                set options($option) $newValue
            }
        -disabledbackground {
                set updateVisual 1
                set options($option) $newValue
            }
        -dropdownwidth {
                set options($option) $newValue
            }
        -editable {
                set updateVisual 1
                if {$newValue} {
                    # it's editable...
                    $widgets(entry) configure -state normal \
                      -cursor $defaultEntryCursor
                } else {
                    $widgets(entry) configure -state disabled \
                      -cursor $options(-cursor)
                }
                set options($option) $newValue
            }
        -font {
                $widgets(entry) configure -font $newValue
                $widgets(listbox) configure -font $newValue
                set options($option) $newValue
            }
        -foreground {
                set updateVisual 1
                set options($option) $newValue
            }
        -height {
                $widgets(listbox) configure -height $newValue
                HandleScrollbar $w
                set options($option) $newValue
            }
        -highlightbackground {
                $widgets(frame) configure -highlightbackground $newValue
                set options($option) $newValue
            }
        -highlightcolor {
                $widgets(frame) configure -highlightcolor $newValue
                set options($option) $newValue
            }
        -highlightthickness {
                $widgets(frame) configure -highlightthickness $newValue
                set options($option) $newValue
            }
        -image {
                if {[string length $newValue] > 0} {
                    $widgets(button) configure -image $newValue
                } else {
                    $widgets(button) configure -image ::combobox::bimage
                }
                set options($option) $newValue
            }
        -maxheight {
                # ComputeGeometry may dork with the actual height
                # of the listbox, so let's undork it
                $widgets(listbox) configure -height $options(-height)
                HandleScrollbar $w
                set options($option) $newValue
            }
        -opencommand {
                # nothing else to do...
                set options($option) $newValue
            }
        -relief {
                $widgets(frame) configure -relief $newValue
                set options($option) $newValue
            }
        -selectbackground {
                $widgets(entry) configure -selectbackground $newValue
                $widgets(listbox) configure -selectbackground $newValue
                set options($option) $newValue
            }
        -selectborderwidth {
                $widgets(entry) configure -selectborderwidth $newValue
                $widgets(listbox) configure -selectborderwidth $newValue
                set options($option) $newValue
            }
        -selectforeground {
                $widgets(entry) configure -selectforeground $newValue
                $widgets(listbox) configure -selectforeground $newValue
                set options($option) $newValue
            }
        -state {
                if {$newValue == "normal"} {
                    set updateVisual 1
                    # it's enabled

                    set editable [::combobox::GetBoolean $options(-editable)]
                    if {$editable} {
                        $widgets(entry) configure -state normal
                        $widgets(entry) configure -takefocus 1
                    }

                    # note that $widgets(button) is actually a label,
                    # not a button. And being able to disable labels
                    # wasn't possible until tk 8.3. (makes me wonder
                    # why I chose to use a label, but that answer is
                    # lost to antiquity)
                    if {[info patchlevel] >= 8.3} {
                        $widgets(button) configure -state normal
                    }

                } elseif {$newValue == "disabled"} {
                    set updateVisual 1
                    # it's disabled
                    $widgets(entry) configure -state disabled
                    $widgets(entry) configure -takefocus 0
                    # note that $widgets(button) is actually a label,
                    # not a button. And being able to disable labels
                    # wasn't possible until tk 8.3. (makes me wonder
                    # why I chose to use a label, but that answer is
                    # lost to antiquity)
                    if {$::tcl_version >= 8.3} {
                        $widgets(button) configure -state disabled
                    }

                } else {
                    set options($option) $oldValue
                    set message "bad state value \"$newValue\";"
                    append message " must be normal or disabled"
                    error $message
                }

                set options($option) $newValue
            }
        -takefocus {
                $widgets(entry) configure -takefocus $newValue
                set options($option) $newValue
            }
        -textvariable {
                $widgets(entry) configure -textvariable $newValue
                set options($option) $newValue
            }
        -value {
                ::combobox::SetValue $widgets(this) $newValue
                set options($option) $newValue
            }
        -width {
                $widgets(entry) configure -width $newValue
                $widgets(listbox) configure -width $newValue
                set options($option) $newValue
            }
        -xscrollcommand {
                $widgets(entry) configure -xscrollcommand $newValue
                set options($option) $newValue
            }
        }

        if {$updateVisual} {
            UpdateVisualAttributes $w
        }
    }
}

# ::combobox::UpdateVisualAttributes --
#
# sets the visual attributes (foreground, background mostly)
# based on the current state of the widget (normal/disabled,
# editable/non-editable)
#
# why a proc for such a simple thing? Well, in addition to the
# various states of the widget, we also have to consider the
# version of tk being used -- versions from 8.4 and beyond have
# the notion of disabled foreground/background options for various
# widgets. All of the permutations can get nasty, so we encapsulate
# it all in one spot.
#
# note also that we don't handle all visual attributes here; just
# the ones that depend on the state of the widget. The rest are
# handled on a case by case basis
#
# Arguments:
#    w                widget pathname
#
# Returns:
#    empty string

proc ::combobox::UpdateVisualAttributes {w} {

    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    if {$options(-state) == "normal"} {

        set foreground $options(-foreground)
        set background $options(-background)

    } elseif {$options(-state) == "disabled"} {

        set foreground $options(-disabledforeground)
        set background $options(-disabledbackground)
    }

    $widgets(entry) configure -foreground $foreground -background $background
    $widgets(listbox) configure -foreground $foreground -background $background
    $widgets(button) configure -foreground $foreground
    $widgets(vsb) configure -background $background -troughcolor $background
    $widgets(frame) configure -background $background

    # we need to set the disabled colors in case our widget is disabled.
    # We could actually check for disabled-ness, but we also need to
    # check whether we're enabled but not editable, in which case the
    # entry widget is disabled but we still want the enabled colors. It's
    # easier just to set everything and be done with it.

    if {$::tcl_version >= 8.4} {
        $widgets(entry) configure -disabledforeground $foreground \
          -disabledbackground $background
        $widgets(button) configure -disabledforeground $foreground
        $widgets(listbox) configure -disabledforeground $foreground
    }
}

# ::combobox::SetValue --
#
#    sets the value of the combobox and calls the -command,
#    if defined
#
# Arguments:
#
#    w          widget pathname
#    newValue   the new value of the combobox
#
# Returns
#
#    Empty string

proc ::combobox::SetValue {w newValue} {

    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options
    upvar ::combobox::${w}::ignoreTrace ignoreTrace
    upvar ::combobox::${w}::oldValue oldValue

    if {[info exists options(-textvariable)] && [string length \
      $options(-textvariable)] > 0} {
        set variable ::$options(-textvariable)
        set $variable $newValue
    } else {
        set oldstate [$widgets(entry) cget -state]
        $widgets(entry) configure -state normal
        $widgets(entry) delete 0 end
        $widgets(entry) insert 0 $newValue
        $widgets(entry) configure -state $oldstate
    }

    # set our internal textvariable; this will cause any public
    # textvariable (ie: defined by the user) to be updated as
    # well
    #    set ::combobox::${w}::entryTextVariable $newValue

    # redefine our concept of the "old value". Do it before running
    # any associated command so we can be sure it happens even
    # if the command somehow fails.
    set oldValue $newValue


    # call the associated command. The proc will handle whether or
    # not to actually call it, and with what args
    CallCommand $w $newValue

    return ""
}

# ::combobox::CallCommand --
#
#   calls the associated command, if any, appending the new
#   value to the command to be called.
#
# Arguments:
#
#    w         widget pathname
#    newValue  the new value of the combobox
#
# Returns
#
#    empty string

proc ::combobox::CallCommand {w newValue} {
    upvar ::combobox::${w}::widgets widgets
    upvar ::combobox::${w}::options options

    # call the associated command, if defined and -commandstate is
    # set to "normal"
    if {$options(-commandstate) == "normal" && [string length \
      $options(-command)] > 0} {
        set args [list $widgets(this) $newValue]
        uplevel \#0 $options(-command) $args
    }
}


# ::combobox::GetBoolean --
#
#     returns the value of a (presumably) boolean string (ie: it should
#     do the right thing if the string is "yes", "no", "true", 1, etc
#
# Arguments:
#
#     value       value to be converted
#     errorValue  a default value to be returned in case of an error
#
# Returns:
#
#     a 1 or zero, or the value of errorValue if the string isn't
#     a proper boolean value

proc ::combobox::GetBoolean {value {errorValue 1}} {
    if {[catch {expr {([string trim $value]) ?1:0}} res]} {
        return $errorValue
    } else {
        return $res
    }
}

# ::combobox::convert --
#
#     public routine to convert %x, %y and %W binding substitutions.
#     Given an x, y and or %W value relative to a given widget, this
#     routine will convert the values to be relative to the combobox
#     widget. For example, it could be used in a binding like this:
#
#     bind .combobox <blah> {doSomething [::combobox::convert %W -x %x]}
#
#     Note that this procedure is *not* exported, but is intended for
#     public use. It is not exported because the name could easily
#     clash with existing commands.
#
# Arguments:
#
#     w     a widget path; typically the actual result of a %W
#           substitution in a binding. It should be either a
#           combobox widget or one of its subwidgets
#
#     args  should one or more of the following arguments or
#           pairs of arguments:
#
#           -x <x>      will convert the value <x>; typically <x> will
#                       be the result of a %x substitution
#           -y <y>      will convert the value <y>; typically <y> will
#                       be the result of a %y substitution
#           -W (or -w)  will return the name of the combobox widget
#                       which is the parent of $w
#
# Returns:
#
#     a list of the requested values. For example, a single -w will
#     result in a list of one items, the name of the combobox widget.
#     Supplying "-x 10 -y 20 -W" (in any order) will return a list of
#     three values: the converted x and y values, and the name of
#     the combobox widget.

proc ::combobox::convert {w args} {
    set result {}
    if {![winfo exists $w]} {
        error "window \"$w\" doesn't exist"
    }

    while {[llength $args] > 0} {
        set option [lindex $args 0]
        set args [lrange $args 1 end]

        switch -exact -- $option {
        -x {
                set value [lindex $args 0]
                set args [lrange $args 1 end]
                set win $w
                while {[winfo class $win] != "Combobox"} {
                    incr value [winfo x $win]
                    set win [winfo parent $win]
                    if {$win == "."} break
                }
                lappend result $value
            }
        -y {
                set value [lindex $args 0]
                set args [lrange $args 1 end]
                set win $w
                while {[winfo class $win] != "Combobox"} {
                    incr value [winfo y $win]
                    set win [winfo parent $win]
                    if {$win == "."} break
                }
                lappend result $value
            }
        -w -
        -W {
                set win $w
                while {[winfo class $win] != "Combobox"} {
                    set win [winfo parent $win]
                    if {$win == "."} break

                }
                lappend result $win
            }
        }
    }
    return $result
}

# ::combobox::Canonize --
#
#    takes a (possibly abbreviated) option or command name and either
#    returns the canonical name or an error
#
# Arguments:
#
#    w        widget pathname
#    object   type of object to canonize; must be one of "command",
#             "option", "scan command" or "list command"
#    opt      the option (or command) to be canonized
#
# Returns:
#
#    Returns either the canonical form of an option or command,
#    or raises an error if the option or command is unknown or
#    ambiguous.

proc ::combobox::Canonize {w object opt} {
    variable widgetOptions
    variable columnOptions
    variable widgetCommands
    variable listCommands
    variable scanCommands

    switch -- $object {
    command {
            if {[lsearch -exact $widgetCommands $opt] >= 0} {
                return $opt
            }

            # command names aren't stored in an array, and there
            # isn't a way to get all the matches in a list, so
            # we'll stuff the commands in a temporary array so
            # we can use [array names]
            set list $widgetCommands
            foreach element $list {
                set tmp($element) ""
            }
            set matches [array names tmp ${opt}*]
        }
    {list command} {
            if {[lsearch -exact $listCommands $opt] >= 0} {
                return $opt
            }

            # command names aren't stored in an array, and there
            # isn't a way to get all the matches in a list, so
            # we'll stuff the commands in a temporary array so
            # we can use [array names]
            set list $listCommands
            foreach element $list {
                set tmp($element) ""
            }
            set matches [array names tmp ${opt}*]
        }
    {scan command} {
            if {[lsearch -exact $scanCommands $opt] >= 0} {
                return $opt
            }

            # command names aren't stored in an array, and there
            # isn't a way to get all the matches in a list, so
            # we'll stuff the commands in a temporary array so
            # we can use [array names]
            set list $scanCommands
            foreach element $list {
                set tmp($element) ""
            }
            set matches [array names tmp ${opt}*]
        }
    option {
            if {[info exists widgetOptions($opt)] && \
              [llength $widgetOptions($opt)] == 2} {
                return $opt
            }
            set list [array names widgetOptions]
            set matches [array names widgetOptions ${opt}*]
        }
    }

    if {[llength $matches] == 0} {
        set choices [HumanizeList $list]
        error "unknown $object \"$opt\"; must be one of $choices"

    } elseif {[llength $matches] == 1} {
        set opt [lindex $matches 0]

        # deal with option aliases
        switch -- $object {
        option {
                set opt [lindex $matches 0]
                if {[llength $widgetOptions($opt)] == 1} {
                    set opt $widgetOptions($opt)
                }
            }
        }

        return $opt

    } else {
        set choices [HumanizeList $list]
        error "ambiguous $object \"$opt\"; must be one of $choices"
    }
}

# ::combobox::HumanizeList --
#
#    Returns a human-readable form of a list by separating items
#    by columns, but separating the last two elements with "or"
#    (eg: foo, bar or baz)
#
# Arguments:
#
#    list    a valid tcl list
#
# Results:
#
#    A string which as all of the elements joined with ", " or
#    the word " or "

proc ::combobox::HumanizeList {list} {

    if {[llength $list] == 1} {
        return [lindex $list 0]
    } else {
        set list [lsort $list]
        set secondToLast [expr {[llength $list] -2}]
        set most [lrange $list 0 $secondToLast]
        set last [lindex $list end]

        return "[join $most {, }] or $last"
    }
}

# This is some backwards-compatibility code to handle TIP 44
# (http://purl.org/tcl/tip/44.html). For all private tk commands
# used by this widget, we'll make duplicates of the procs in the
# combobox namespace.
#
# I'm not entirely convinced this is the right thing to do. I probably
# shouldn't even be using the private commands. Then again, maybe the
# private commands really should be public. Oh well; it works so it
# must be OK...
foreach command {TabToWindow CancelRepeat ListboxUpDown} {
    if {[llength [info commands ::combobox::tk$command]] == 1} break


    set tmp [info commands tk$command]
    set proc ::combobox::tk$command
    if {[llength [info commands tk$command]] == 1} {
        set command [namespace which [lindex $tmp 0]]
        proc $proc {args} "uplevel $command \$args"
    } else {
        if {[llength [info commands ::tk::$command]] == 1} {
            proc $proc {args} "uplevel ::tk::$command \$args"
        }
    }
}

# end of combobox.tcl


######################################################################
# icon image data.
######################################################################
image create bitmap delta48 -data {
  #define delta48_width 48
  #define delta48_height 48
  static char delta48_bits[] = {
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x0f, 0x00, 0x00, 0x00, 0x00, 0x80, 0x13, 0x00, 0x00,
  0x00, 0x00, 0xc0, 0x10, 0x00, 0x00, 0x00, 0x00, 0x40, 0x08, 0x00, 0x00,
  0x00, 0x00, 0x20, 0x08, 0x00, 0x00, 0x00, 0x00, 0x30, 0x0c, 0x00, 0x00,
  0x00, 0x00, 0x10, 0x04, 0x00, 0x00, 0x00, 0x00, 0x0c, 0x0e, 0x00, 0x00,
  0x00, 0x00, 0x04, 0x1b, 0x00, 0x00, 0x00, 0x00, 0x06, 0x1b, 0x00, 0x00,
  0x00, 0x00, 0x02, 0x33, 0x00, 0x00, 0x00, 0x00, 0x03, 0x2e, 0x00, 0x00,
  0x00, 0x00, 0x11, 0x6c, 0x00, 0x00, 0x00, 0x00, 0x11, 0x68, 0x00, 0x00,
  0x00, 0x80, 0x10, 0xc8, 0x00, 0x00, 0x00, 0x80, 0x10, 0xa8, 0x01, 0x00,
  0x00, 0x80, 0x08, 0x08, 0x01, 0x00, 0x00, 0x80, 0x08, 0xac, 0x03, 0x00,
  0x00, 0x80, 0x09, 0x06, 0x02, 0x00, 0x00, 0xc0, 0x09, 0xaa, 0x06, 0x00,
  0x00, 0x40, 0x09, 0x01, 0x04, 0x00, 0x00, 0xe0, 0x93, 0xae, 0x0a, 0x00,
  0x00, 0x30, 0x92, 0x06, 0x18, 0x00, 0x00, 0xb0, 0x92, 0xad, 0x1a, 0x00,
  0x00, 0x18, 0x53, 0x04, 0x30, 0x00, 0x00, 0xa8, 0x11, 0xac, 0x2a, 0x00,
  0x00, 0x0c, 0x12, 0x04, 0x60, 0x00, 0x00, 0xac, 0x12, 0xac, 0x6a, 0x00,
  0x00, 0x02, 0x14, 0x04, 0x80, 0x00, 0x00, 0xab, 0x0a, 0xae, 0xaa, 0x01,
  0x00, 0x01, 0x28, 0x02, 0x00, 0x01, 0x80, 0xab, 0x3a, 0xaf, 0xaa, 0x03,
  0x80, 0x00, 0x70, 0x0c, 0x00, 0x02, 0xc0, 0xaa, 0x5a, 0xa8, 0xaa, 0x06,
  0x40, 0x00, 0xa0, 0x08, 0x00, 0x0c, 0xa0, 0xaa, 0xea, 0xac, 0xaa, 0x0a,
  0x30, 0x00, 0x80, 0x05, 0x00, 0x18, 0xb0, 0xaa, 0xaa, 0xab, 0xaa, 0x1a,
  0x08, 0x00, 0x00, 0x04, 0x00, 0x30, 0xfc, 0xff, 0xff, 0xbe, 0xff, 0x7f,
  0xfc, 0xff, 0xff, 0xbd, 0xff, 0x7f, 0x00, 0x00, 0x00, 0x70, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  }
}

image create photo deltaGif -format gif -data {
R0lGODlhMAAwAOcAAAIyRsQWGJ4eIIYrK0aK4jZ2yXIkKOJ2hhpKgqZ+isJW
Y1IuNpBebKJifi5qumpKUsQ0OE4ySkJiip5SXoZWXnpWahZGfp5GUideptrG
yopSWtpOVnp+kiY6XiVaoIJGTphKVjxMcJ45Pso6PiFWmgYyZt5SWroeHrau
tmaClu4eJsoeHlJmhts+Q3JCSi5Kepo2PpKGkiBSlqIiIuaWllY6QrQmJmJy
kjp6zk6W9h5Ojx4yPh1Cc5YeIspaatoiJvJcaE5eekpihpR2gMIiItteZz6C
2nZqfuY2Pu9MVG5aYq4iIutGTqJOXkY+SuKKkgc6c4YyMkqO6cZCUgI2Vipi
rV4iInI2Pq5yepIiIsIrK6ErLBpKhrY+RsozM052uhIuTsJqhrJebu5UWLRM
WopWbr4iIl5mjtpCRE6G2u5eatVibqwcHjZGVoAoKr52ftoSEmo2SsYmKlaS
5pYiItZWbrpucppialKO3m5GUscqKyBGfudKUc8yMyZKeh46YiZGag42Ts46
PjZyxKcqK+JCSMpCSu7Gxh5Skp5CRtU+Px9OiUI+YropKUSC2ppOWm4eHpIp
KbV/h85qcsYuLnZOYospKoZmcqlaY5ZWWnZiZuYoLl5Scm4qLlSW8jZCXpgm
KIJCStpibAI2TrYuMK4pKp4yNtpaZr58hk6O5t1GSNE2N85CRopSciJKfuY+
Rgo2UuJOWj5+1CpmsLJkcn4uNi5QgEWG4ZI+RBpGgNU6PEZOcpAyNL5OWoBQ
ZJJKZqpSYi5eovKWnmpaflea+CZSjjFuvU2K3couMLpkcnIqLuJaXnpyhupa
Zj5Gar4uLpIuMo4uLuFLT84qKk6S7JZZZ6klJ/ZKUuJmdjZGah5WorUqKqY2
QudOUpkqK4ZabnJaegI2XiNGdspqguJGS7IaHuJeZuJaYlKS7SpGbkyK5Op0
fN5CRY5mctZESDZShtZmbhpKir4qKi5mtAIyUtpGUuBYbh5KgIJ6im5+ltIe
IlpmgnpCSuIiJgY4Tv///yH5BAEKAP8ALAAAAAAwADAAAAj+AP8JHEiwoMGD
CBMqXJgwFMOHEA0usIJpSMSLC10oMzCAFsaPBx/0yOJmwBuQKAXmccNmgBte
WFKCrFFLgIABlkRckvmRwoByloJO4PmxUxY2lgww+kI04hVILGdAiyPDGLWm
DD8M2FoOFLcLw4LJIoZVIS6c0U54AwWjQrFZUsoi1MDLUqQlS7ZYYxDiHQkc
6OQafBQtkrcA1rZ0wQQi2b0q6gQXTBTJMBxr1kpZs1FHCIlBniQLZCDCmzdr
AQiV2rbtmah8izDcCiwZk6ktW2ysWL1NHqU1N7ggchBXMjDchIiY2dZIXiNk
ayRwiecBB1m5+MhsUa2vUXM9lFb+jVuEQDhkwczIqN72Q54WLZT0CEJ1LxeC
eCQK0MZ6ptfqRv3IAx4llLByBAL2caGDbGVRw4ICpDQihwrwUYIMBJeIg8CG
uXBRVQ5YGWELLRA0oscmyCDjBSXV8MAhhzp4YAQeRKEzzyKVGKLFNJtYiEwy
QQCSzYZECjfPVTJ5IgsJ8YSggBd9IOGFF2vEkIIkkyBo34b4yZKKTARUoUMu
PHyzQR+veLGKKKjYMQI2RCJYng5V3JKSFIOQwEUuEfCjSB98rLKKIl4go0sR
RNqX4GfFfeQIBotwcQ8IpOixyhiCrqKLLoogumWiCzoCEjUOILInAmW404cX
mG7KqS7+9myp6IbCOfDlRcfI4kGkG3JyiqBJbKpICy3oYk6csk7ngSzHXCTF
LDqcmosrDUjThzRocKoIGvU88WKcc84SGUTEFMDkt9mEUY8qfCiyLTvL7APu
rPfldx1Dt2Aw5ry7iMJOEu/qQoO89M6qIIMMoWOMDNK+mAs4zSTBDhrsrLOP
OOJ8imx5Ve2XkBEeRJtoos6okQQ57MQiTDoJSJKOnDDTGqMRzSZEzTymahyn
M+e4wwTK6xQRywEvjCxngjrMM+5BqSwZj6ww27eHL7FcQw450rRQCCp7OLxx
l0gadAu0XHzrtTitAMGENFgXMoTZZis4i50GEZNn2RrrjMCzHmXwwUc30sBj
y8h50yrDIHMUlEa+vG589NG/MKGKCRzo/TiCXMR2SxoESWEMIhaELvropIf+
BzdqNMFD6ayLPlyjnuCACBQl1F57OLbnrnsHU/gAhu7A6w4FIjjULIs2UNAz
CgCjNN8888s7Lz0ATtijhD/RQy/9883TA4U2svzjCPLhUGH++einnz4sl4ji
yw6B+KP+/OF8LypRbWgiBjwKVPOJaA+5Ay4yAcACGhAiAQEAOw==
}

image create photo findImage -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAjUAAMIHEiwoEF3
AOQpXMiQIQB3ARC6a6fO3buHAiVWfAcPYwB1AN6pa/fQnUkAIy+qEwiy3bp07DqaPPmS3TqS
Kz/SA8ATQDyB8XoCoJczI4B2F+VBjCjvocyBCNOVS9cxAE+rUqliRHhznbunEY96dbl15kyC
Zs8OrDgzJ1uTRVnSYzcO5M8AQeu6I0oQ5DukAOAJlglPJVR5gBMifNjUqTyoAM6NK1f1auTJ
YDuuOxdTKM/NneGFHVkRLEKKE0GeFGzRdODWMhd7Xipb6FKDuAsGBAA7
}

image create photo centerDiffsImage -format gif -data {
R0lGODlhFAAUAPcAAAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAAAiUAAMIHBjAHYCD
ANwRHHjOncOHBgkRSgjRYUOEGAEYMpQRoUMA/8SJFGdwY0JyKFFSBGCuZcuSHN25bLmyo0aO
Nj+GJAkg0caNiU6q/DjToE9DQWW6rNkxUdCcBneONHhy5FCDM106zErzo82vB3XuTEm27Equ
aJd6BQsVpFSRZcmeTYuWKduM7hpW3Lv33MK/gAUGBAA7
}

image create photo firstDiffImage -format gif -data {
R0lGODlhFAAUAPcAAAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAAAiUAAMIdFevoMGD
Bd0JXBig3j9ChAxJnDixHkOBDilqlGjxIkGEIBVevHjOnbtzI1MKLAkAwEmVJN0BIKTIJUqY
AVgS+neo5kuVOv9J7Gkzpc5BFIn+XHg06SGlN1fKbDlTYiKqRRmWNFnV0FWTS7XqtGoz6six
XrMClRkxbdizbMm+jQngUKK7ao1OxTo3JliTZgUGBAA7
}

image create photo prevDiffImage -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAiGAAMIHCjwnDt3
5wgqLHjQHQBChgwlAtAw4cIABh9GnIjwIsOH/yIeUkTR4sWMECWW9DgQJcmOJx0SGhRR5KGR
Kxei3JjT406VMH06BECUaFCWGXsilfkP51GCKGnWdGryY9GUE4s+xfiT47mqCrsq1SmT51ao
ZYGCDevwUKK3Y8k2PLg2IAA7
}

image create photo nextDiffImage -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAiGAAMIHHjOncGD
5wYqVFgQACFDhhIBcJdwIUN3DgsdUjSxokWBDR9G7PixIYCTIiWeJGmx4T9ChA6x/BggJESJ
FGnWtDmSoseLGSFC3DizJMaiNE2uRLrQ5U2mQFNCJYhRak6dPHH+vGjQ4VOETasWEmrokFmO
V6OOLYt2a1iHbXWGTbswIAA7
}

image create photo lastDiffImage -format gif -data {
R0lGODlhFAAUAPcAAAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAAAiTAAMIHHjOncGD
5wYqVFgQgMOH7hIuZOgOwD9ChA4BiDiRokVDhhJtlNgxQENCIEVyLGmyIsqQI1meO5lyJEmK
BgG8VGnwZsuHOmtCvHmyEEiQh5IqiumRkNGjh5auXFgUqVSfTQtFZSrT5VWWHrmCFVhwakl3
9dKqXZvW3cR6F18enVvv7b+5eEHWXYiWrV+3AgMCADs=
}

image create photo rediffImage -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQCrPQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAicAAMIHEiwoMF0
7AD0euVKl8OHrhjqAgDvnDsAGDOmG2jR3TmDIAVaxFiRoMJXKF/1ypgR5UqPIWOCTIfQnc2b
ABpS/Bgg3cmUQIOqBHBxIUpYADYKLEqUp8ynUKMatFgy5LmrWEdOrDoQIcuvrnSWPJfQqFCg
YhPCAtqrrduUL8/9fIWUJs2LQ2EGmFt34MWmBNPdvKlUquEAAQEAOw==
}

image create photo markSetImage -format gif -data {
R0lGODlhFAAUAPcAAAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1Pjisd/UjtHJ
a8O4SL2qJcWqAK+SAJN6AGJiAEpKADIyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAAAiZAAMIHEhQoLqD
CAsqFAigIQB3Dd0tNKjOXSxXrmABWBABgLqCByECuAir5EYJHimKvOgqFqxXrzZ2lBhgJUaY
LV/GOpkSIqybOF3ClPlQIEShMF/lfLVzAcqPRhsKXRqTY1GCFaUy1ckTKkiRGhtapTkxa82u
ExUSJZs2qtOUbQ2ujTsQ4luvbdXNpRtA712+UeEC7ou3YEAAADt=
}

image create photo markClearImage -format gif -data {
R0lGODlhFAAUAPcAAAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1Pjisd/UjtHJ
a8O4SL2qJcWqAK+SAJN6AGJiAEpKADIyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAAAiwAAMIHEhQoLqD
CAsCWKhwIbyFANwNXBiD4UF3sVw9rLhQXQCKNTguzLgxZMePMWqo5OgqVkmVNwAIXHhDpUl3
7gCkhMkwJ02bHHfWiCkzQM5YP1cKJepRoM+kNoculEhQXc6cNW3GzNm0oFWdUSviLDgRbFST
RRsuzYpWrVaoHMsujYgVKMOPUYkCWPCQbY2iP/UuiACgr9S0NDvulQBAXd+7ZYv6bPowLdmB
By8LDAgAOw==
}

image create photo mergeChoice1Image -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAiIAAMIHEiwYMFz
7gAQ+meoIaGHECEeAuDuoDt35wxqFIgQAMWMGzkmVHRooseTKD1WPAgy5MCOhAZRvEizJsaR
hxrq3LkzEcWXIz+eG0qUqMujSJMixJg0AEyhRYuKVDjIUMqrMxUy5MnVkM+bAEgaOpSorNmz
X6eSnGmzZkunCT825fh2btKAADt=
}

image create photo mergeChoice2Image -format gif -data {
R0lGODdhFAAUAPf/AAAAAIAAAACAAICAAAAAgIAAgACAgMDAwMDcwKbK8P/w1P/isf/Ujv/G
a/+4SP+qJf+qANySALl6AJZiAHNKAFAyAP/j1P/Hsf+rjv+Pa/9zSP9XJf9VANxJALk9AJYx
AHMlAFAZAP/U1P+xsf+Ojv9ra/9ISP8lJf4AANwAALkAAJYAAHMAAFAAAP/U4/+xx/+Oq/9r
j/9Ic/8lV/8AVdwASbkAPZYAMXMAJVAAGf/U8P+x4v+O1P9rxv9IuP8lqv8AqtwAkrkAepYA
YnMASlAAMv/U//+x//+O//9r//9I//8l//4A/twA3LkAuZYAlnMAc1AAUPDU/+Kx/9SO/8Zr
/7hI/6ol/6oA/5IA3HoAuWIAlkoAczIAUOPU/8ex/6uO/49r/3NI/1cl/1UA/0kA3D0AuTEA
liUAcxkAUNTU/7Gx/46O/2tr/0hI/yUl/wAA/gAA3AAAuQAAlgAAcwAAUNTj/7HH/46r/2uP
/0hz/yVX/wBV/wBJ3AA9uQAxlgAlcwAZUNTw/7Hi/47U/2vG/0i4/yWq/wCq/wCS3AB6uQBi
lgBKcwAyUNT//7H//47//2v//0j//yX//wD+/gDc3AC5uQCWlgBzcwBQUNT/8LH/4o7/1Gv/
xkj/uCX/qgD/qgDckgC5egCWYgBzSgBQMtT/47H/x47/q2v/j0j/cyX/VwD/VQDcSQC5PQCW
MQBzJQBQGdT/1LH/sY7/jmv/a0j/SCX/JQD+AADcAAC5AACWAABzAABQAOP/1Mf/sav/jo//
a3P/SFf/JVX/AEncAD25ADGWACVzABlQAPD/1OL/sdT/jsb/a7j/SKr/Jar/AJLcAHq5AGKW
AEpzADJQAP//1P//sf//jv//a///SP//Jf7+ANzcALm5AJaWAHNzAFBQAPLy8ubm5tra2s7O
zsLCwra2tqqqqp6enpKSkoaGhnp6em5ubmJiYlZWVkpKSj4+PjIyMiYmJhoaGg4ODv/78KCg
pICAgP8AAAD/AP//AAAA//8A/wD//////yH5BAEAAAEALAAAAAAUABQAQAiNAAMIHEiwYEF3
AP79GzSIkMOHhAwZKkQIgLtzBguec3cxo8eNACxiHIgwpMmTIQ8dUiTSo8aRBDdynEkTIcWW
ARBGlMizJ8+VFgOcG0q0KEKWHV0qXcp0qUyYA4tKBVkxaU6UWAFMrIoR4SCfYCXe5AjgUKKz
aNMeMgT0osyaNMsihfqxpNWmQ5s2DQgAOw==
}

image create photo mergeChoice12Image -format gif -data {
R0lGODlhFAAUAPMHAAAAAAB6uQCS3CWq/0i4/47U/7Hi/////729vQAAAAAAAAAAAAAAAAAAAAAA
AAAAACH5BAEAAAgALAAAAAAUABQAAAT+ECGEECgAIYQQggghhBBCCIFiAEQIIYQQQgghhCACxRAA
AAAAAAABAAghUA4hpBRYSimllAEQAuVAQgghhBBCCCECAoRAGIQQQgghkBBCiAAIIRAGgUMIIYQQ
QggBEEQIgTAGAAAAACAAAACEEEIgDAARQgghhBBCCCGIEAIBIIQQQghBhBBCCCGEEEIIIgQKQAgh
hBBCECGEEEIImAIQggghAAAAAAAAAATEFIAQQmCUUmAppZRCCDkFIAQREIQQQgghhBBIyCkAISAI
IYRAQgghhJARAEIACiGEEEIIIQYZMACEEAAAAAAAgACAMQJACCGEEEQIIYQQAiMAhCAPQgghhBBC
CCEEQQAIIYQiADs=
}

image create photo mergeChoice21Image -format gif -data {
R0lGODlhFAAUAPMHAAAAAAB6uQCS3CWq/0i4/47U/7Hi/////729vQAAAAAAAAAAAAAAAAAAAAAA
AAAAACH5BAEAAAgALAAAAAAUABQAAAT+ECGEEEIIIYRAgQAhhBBCCCGEEEQIIWAKQAghBCAAAAAA
AACAmAIBQgiBUUoppRRYCiHkFIAQAoJAQgghhBBCCDkFAoSAIIQQQgghkBBCRgAIASGEgEIIIYQY
ZASAEEQAAAAAAAAAMOAIACGEEEIIIQQRQgiMABBCCCGIEEIIIYQQCABBhBBCCCEECkAIIoQQQggh
hBBCEBQDEEIIIYQQggghhEAxBAAAAAQAAAAAQgiUQyAhpZRSSillAAQRKIcQQgghhBBICBEAIRAG
IYRAQgghhBAiAEIIgjDIEEIIIYQQUAiAEEIgjAEAgAAAAAAAACGEEARhAIQQQgghhCAPQgghhEAA
CCEEEUIIIYQiADs=
}

image create photo nullImage

image create bitmap resize -data {
    #define resize_width 14
    #define resize_height 11
    static char resize_bits[] = {
        0x20, 0x01, 0x30, 0x03, 0x38, 0x07, 0x3c, 0x0f, 0x3e, 0x1f, 0x3f, 0x3f,
        0x3e, 0x1f, 0x3c, 0x0f, 0x38, 0x07, 0x30, 0x03, 0x20, 0x01
    }
}

# Tooltip popups

#
# tooltips version 0.1
# Paul Boyer
# Science Applications International Corp.
#

##############################
# set_tooltips gets a button's name and the tooltip string as
# arguments and creates the proper bindings for entering
# and leaving the button
##############################
proc set_tooltips {widget name} {
    global g

    bind $widget <Enter> "
    catch { after 500 { internal_tooltips_PopUp %W $name } }  g(tooltip_id)
  "
    bind $widget <Leave> "internal_tooltips_PopDown"
    bind $widget <Button-1> "internal_tooltips_PopDown"
}

##############################
# internal_tooltips_PopUp is used to activate the tooltip window
##############################
proc internal_tooltips_PopUp {wid name} {
    global g

    # get rid of other existing tooltips
    catch {destroy .tooltips_wind}

    toplevel .tooltips_wind -class ToolTip
    set size_changed 0
    set bg [option get .tooltips_wind background background]
    set fg [option get .tooltips_wind foreground foreground]

    # get the cursor position
    set X [winfo pointerx $wid]
    set Y [winfo pointery $wid]

    # add a slight offset to make tooltips fall below cursor
    set Y [expr {$Y + 20}]

    # Now pop up the new widgetLabel
    wm overrideredirect .tooltips_wind 1
    wm geometry .tooltips_wind +$X+$Y
    label .tooltips_wind.l -text $name -border 2 -relief raised \
      -background $bg -foreground $fg
    pack .tooltips_wind.l

    # make invisible
    wm withdraw .tooltips_wind
    update idletasks

    # adjust for bottom of screen
    if {($Y + [winfo reqheight .tooltips_wind]) > [winfo screenheight .]} {
        set Y [expr {$Y - [winfo reqheight .tooltips_wind] - 25}]
        set size_changed 1
    }
    # adjust for right border of screen
    if {($X + [winfo reqwidth .tooltips_wind]) > [winfo screenwidth .]} {
        set X [expr {[winfo screenwidth .] - [winfo reqwidth .tooltips_wind]}]
        set size_changed 1
    }
    # reset position
    if {$size_changed == 1} {
        wm geometry .tooltips_wind +$X+$Y
    }
    # make visible
    wm deiconify .tooltips_wind

    # make tooltip dissappear after 5 sec
    set g(tooltip_id) [after 5000 { internal_tooltips_PopDown }]
}

proc internal_tooltips_PopDown {} {
    global g

    after cancel $g(tooltip_id)
    catch {destroy .tooltips_wind}
}

proc get_gtk_params { } {
    global w
    global tk_version
  
    if {! [llength [auto_execok xrdb]]} {
      return 0
    }
    set pipe [open "|xrdb -q" r]
    while {[gets $pipe ln] > -1} {
      switch -glob -- $ln {
        {\*Toplevel.background:*} {
          #puts $ln
          set bg [lindex $ln 1]
        }
        {\*Toplevel.foreground:*} {
          #puts $ln
          set fg [lindex $ln 1]
        }
        {\*Text.background:*} {
          #puts $ln
          set textbg [lindex $ln 1]
        }
        {\*Text.foreground:*} {
          #puts $ln
          set textfg [lindex $ln 1]
        }
        {\*Text.selectBackground:*} {
          #puts $ln
          set hlbg [lindex $ln 1]
        }
        {\*Text.selectForeground:*} {
          #puts $ln
        set hlfg [lindex $ln 1]
        }
      }
    }
    close $pipe
  
    if {! [info exists bg] || ! [info exists fg]} {
        return 0
    }
    set w(selcolor) $hlbg
    option add *Entry.Background $textbg
    option add *Entry.Foreground $textfg
    option add *Entry.selectBackground $hlbg
    option add *Entry.selectForeground $hlfg
    option add *Entry.readonlyBackground $bg
    option add *Listbox.background $textbg
    option add *Listbox.selectBackground $hlbg
    option add *Listbox.selectForeground $hlfg
    option add *Text.Background $textbg
    option add *Text.Foreground $textfg
    option add *Text.selectBackground $hlbg
    option add *Text.selectForeground $hlfg
    # Menu checkboxes
    if {$tk_version >= 8.5} {
       option add *Menu.selectColor $fg
       option add *Checkbutton.selectColor ""
       option add *Radiobutton.selectColor ""
    } else {
       option add *selectColor $w(selcolor)
    }

    return 1
}

proc get_cde_params {} {
    global tk_version
    global w

    # Set defaults for all the necessary things
    set bg [option get . background background]
    set fg [option get . foreground foreground]
    set guifont [option get . buttonFontList buttonFontList]
    set txtfont [option get . FontSet FontSet]
    set listfont [option get . textFontList textFontList]

    set textbg white
    set textfg black

    # If any of these aren't set, I don't think we're in CDE after all
    if {![string length $fg]} { return 0 }
    if {![string length $bg]} { return 0 }
    if {![string length $guifont]} {
      # For AIX
      set guifont [option get . FontList FontList]
    }
    if {![string length $guifont]} { return 0 }
    if {![string length $txtfont]} { return 0 }

    set guifont [string trimright $guifont ":"]
    set txtfont [string trimright $txtfont ":"]
    set listfont [string trimright $txtfont ":"]
    regsub {medium} $txtfont "bold" dlgfont

    # They don't tell us the slightly darker color they use for the
    # scrollbar backgrounds and graphics backgrounds, so we'll make
    # one up.
    set rgb_bg [winfo rgb . $bg]
    set shadow [format #%02x%02x%02x [expr {(9*[lindex $rgb_bg 0]) /2560}] \
      [expr {(9*[lindex $rgb_bg 1]) /2560}] [expr {(9*[lindex $rgb_bg 2]) \
      /2560}]]

    # If we can find the user's dt.resources file, we can find out the
    # palette and background/foreground colors
    set fh ""
    set palette ""
    set cur_rsrc ~/.dt/sessions/current/dt.resources
    set hom_rsrc ~/.dt/sessions/home/dt.resources
    if {[file readable $cur_rsrc] && [file readable $hom_rsrc]} {
        # Both exist.  Use whichever is newer
        if {[file mtime $cur_rsrc] > [file mtime $hom_rsrc]} {
            if {[catch {open $cur_rsrc r} fh]} {
                set fh ""
            }
        } else {
            if {[catch {open $hom_rsrc r} fh]} {
                set fh ""
            }
        }
    } elseif {[file readable $cur_rsrc]} {
        if {[catch {open $cur_rsrc r} fh]} {
            set fh ""
        }
    } elseif {[file readable $hom_rsrc]} {
        if {[catch {open $hom_rsrc r} fh]} {
            set fh ""
        }
    }
    if {[string length $fh]} {
        set palf ""
        while {[gets $fh ln] != -1} {
            regexp "^\\*background:\[ \t]*(.*)\$" $ln nil textbg
            regexp "^\\*foreground:\[ \t]*(.*)\$" $ln nil textfg
            regexp "^\\*0\\*ColorPalette:\[ \t]*(.*)\$" $ln nil palette
            regexp "^Window.Color.Background:\[ \t]*(.*)\$" $ln nil textbg
            regexp "^Window.Color.Foreground:\[ \t]*(.*)\$" $ln nil textfg
        }
        catch {close $fh}
        #
        # If the *0*ColorPalette setting was found above, try to find the
        # indicated file in ~/.dt, $DTHOME, or /usr/dt.
        #
        if {[string length $palette]} {
            foreach dtdir {/usr/dt /etc/dt ~/.dt} {
                # This uses the last palette that we find
                if {[file readable [file join $dtdir palettes $palette]]} {
                    set palf [file join $dtdir palettes $palette]
                }
            }
            # debug-info "Using palette $palf"
            if {[string length $palf]} {
                if {![catch {open $palf r} fh]} {
                    gets $fh activetitle
                    gets $fh inactivetitle
                    gets $fh wkspc1
                    gets $fh textbg
                    gets $fh guibg ;#(*.background) - default for tk under cde
                    gets $fh menubg
                    gets $fh wkspc4
                    gets $fh iconbg ;#control panel bg too
                    close $fh

                    option add *Text.highlightColor $wkspc4
                    option add *Dialog.Background $menubg
                    option add *Menu.Background $menubg
                    option add *Menu.activeBackground $menubg
                    option add *Menu.activeForeground $fg
                    option add *Menubutton.Background $menubg
                    option add *Menubutton.activeBackground $menubg
                    option add *Menubutton.activeForeground $fg
                }
            }
        }
    } else {
        puts stderr "Neither ~/.dt/sessions/current/dt.resources nor"
        puts stderr "        ~/.dt/sessions/home/dt.resources was readable"
        puts stderr "   Falling back to plain X"
        return 0
    }

    if {[info exists activetitle]} {
      set hlbg $activetitle
    } else {
      set hlbg "#b24d7a"
    }
    set w(selcolor) $hlbg
    option add *Button.activeBackground $bg
    option add *Button.activeForeground $fg
    option add *Canvas.Background $shadow
    option add *Canvas.Foreground black
    option add *Entry.Background $textbg
    option add *Entry.Foreground $textfg
    option add *Entry.readonlyBackground $bg
    option add *Entry.highlightBackground $bg
    option add *Entry.highlightColor $hlbg
    option add *Listbox.background $textbg
    option add *Listbox.selectBackground $w(selcolor)
    option add *Listbox.selectForeground $fg
    option add *Menu.borderWidth 1
    option add *Scrollbar.activeBackground $bg
    option add *Scrollbar.troughColor $shadow
    option add *Text.Background $textbg
    option add *Text.Foreground $textfg
    option add *Text.highlightBackground $bg

    # Menu checkboxes
    if {$tk_version >= 8.5} {
      # This makes it look like the native CDE checkbox
      option add *Menu.selectColor $fg
      option add *Checkbutton.offRelief sunken
      option add *Checkbutton.selectColor ""
      option add *Radiobutton.selectColor ""
      option add *Checkbutton.activeBackground $bg
      option add *Checkbutton.activeForeground $fg
    } else {
      option add *selectColor $w(selcolor)
    }

    # Suppress the border
    option add *HighlightThickness 0 userDefault
    # Add it back for text and entry widgets
    option add *Text.HighlightThickness 2 userDefault
    option add *Entry.HighlightThickness 1 userDefault

    return 1
}

# Maybe this could be enhanced to get configs from themes and so on?
# Right now it just sets colors so everything isn't blinding white.
proc get_aqua_params {} {
    global w

    # button highlightbackground has to be the same as background
    # or else there are little white boxes around the button "pill"
    option add *background #ebebeb userDefault
    option add *Button.highlightBackground #ebebeb userDefault
    # That totally screws up the menus unless you fix it with this
    option add *Menu.Background white
    option add *Menu.Foreground black

    option add *Entry.HighlightThickness 2 userDefault
    option add *Entry.highlightBackground $w(selcolor) userDefault
    option add *Canvas.background #eeeeee userDefault
    option add *Entry.background #ffffff userDefault
    option add *Text.background white userDefault
}

###############################################################################

# run the main proc unless explicitly disabled (used by regression tests)
if {![info exists ::hltdiff_skip_main] || !$::hltdiff_skip_main} {
    main
}

    # During startup/layout bootstrap, skip expensive sync logic.
    if {[info exists g(startup_sync_block)] && $g(startup_sync_block)} {
        return
    }


