# Exact source projection and conservative Tk source-boundary planner.
# Defines helpers only; does not load Tk, open an editor, mutate widgets,
# create sidecars or grant a SIP session.
if {![llength [info commands ::spectral_sip::readJson]]} {
    source [file join [file dirname [file normalize [info script]]] spectral_sip_protocol.tcl]
}
namespace eval ::spectral_tk_anchor {
    variable hashPath [file join [file dirname [file normalize [info script]]] sip_hash_bytes.cjs]
}
proc ::spectral_tk_anchor::fail {message} {
    return -code error -errorcode {SIPTK UNMAPPABLE_TARGET} $message
}
proc ::spectral_tk_anchor::hashBytes {bytes} {
    variable hashPath
    if {[string length $bytes] > 4194304} {fail {Local digest input limit.}}
    set node [auto_execok node]
    if {![llength $node]} {fail {Local SHA-256 helper unavailable.}}
    set channel {}
    try {
        # Fixed trusted helper, bytes through a binary pipe, never as
        # executable text, path, or argument. Half-close supplies EOF.
        set channel [open [list | {*}$node $hashPath] r+]
        fconfigure $channel -encoding binary -translation binary
        puts -nonewline $channel $bytes
        flush $channel
        chan close $channel write
        set answer [read $channel 66]
        if {![regexp {\A[0-9a-f]{64}\n\Z} $answer] || ![eof $channel]} {error {invalid digest}}
        close $channel; set channel {}
        return [string range $answer 0 63]
    } on error {} {
        fail {Local source digest could not be verified.}
    } finally {
        if {$channel ne ""} {catch {close $channel}}
    }
}
proc ::spectral_tk_anchor::statIdentity {path} {
    file lstat $path st
    if {$st(type) ne "file" || $st(size) > 1048576} {fail {Bound source must be a bounded regular file.}}
    set value {}
    foreach k {dev ino size mtime ctime} {lappend value $st($k)}
    return $value
}
proc ::spectral_tk_anchor::readBoundSource {trustedPath} {
    # Only trusted local application code chooses this path. Normalize
    # before Tcl open (leading | is otherwise subprocess syntax).
    if {$trustedPath eq "" || [file pathtype $trustedPath] ne "absolute"} {fail {Named absolute source required.}}
    set channel {}
    try {
        # Reject a final-component symlink both before and after
        # normalization. An attacker replacing directory entries while
        # operating the local machine is outside this file proof.
        set before [statIdentity $trustedPath]
        set path [file normalize $trustedPath]
        if {[statIdentity $path] ne $before} {fail {Source path changed.}}
        if {$::tcl_platform(platform) eq "unix"} {
            set channel [open $path {RDONLY NONBLOCK}]
        } else {set channel [open $path rb]}
        fconfigure $channel -encoding binary -translation binary
        set bytes [read $channel 1048577]
        if {![eof $channel] || [string length $bytes] > 1048576} {fail {Source read incomplete or too large.}}
        close $channel; set channel {}
        if {[statIdentity $path] ne $before || [statIdentity $trustedPath] ne $before ||
            [string length $bytes] != [lindex $before 2]} {fail {Source changed while reading.}}
        return [dict create path $path bytes $bytes identity $before]
    } on error {} {
        fail {Bound source could not be read exactly.}
    } finally {
        if {$channel ne ""} {catch {close $channel}}
    }
}
proc ::spectral_tk_anchor::sourceProjection {bytes} {
    # Disk bytes authoritative. Treat a single UTF-8 BOM as encoding
    # metadata, never as an extra source character. Preserve exact raw
    # bytes/hash separately; logical CRLF/CR are one source newline.
    set bom [expr {[binary encode hex [string range $bytes 0 2]] eq "efbbbf"}]
    if {$bom} {set body [string range $bytes 3 end]} else {set body $bytes}
    if {[catch {set text [::spectral_sip::decodeUtf8 $body]}]} {fail {Source is not strict supported UTF-8.}}
    return [dict create text [string map [list "\r\n" "\n" "\r" "\n"] $text] bom $bom]
}
proc ::spectral_tk_anchor::scalarUnitOffset {text count} {
    # Lower bound on scalar-prefix length. Tcl 8.6 may use two units
    # for supplementary characters; choosing the FIRST equal prefix
    # ensures the result is never between the surrogates.
    set total [::spectral_sip::scalarLength $text]
    if {$count < 0 || $count > $total} {fail {Source scalar column out of range.}}
    set lo 0; set hi [string length $text]
    while {$lo < $hi} {
        set mid [expr {($lo+$hi)/2}]
        set n [::spectral_sip::scalarLength [string range $text 0 [expr {$mid-1}]]]
        if {$n < $count} {set lo [expr {$mid+1}]} else {set hi $mid}
    }
    return $lo
}
proc ::spectral_tk_anchor::decimal {digits} {
    if {![regexp {\A[0-9]+\Z} $digits]} {fail {Invalid source index integer.}}
    set trimmed [string trimleft $digits 0]
    if {$trimmed eq ""} {return 0}
    if {[string length $trimmed] > 10} {fail {Source index out of range.}}
    scan $trimmed %d value
    if {$value > 2147483647} {fail {Source index out of range.}}
    return $value
}
proc ::spectral_tk_anchor::lineOffset {source line column} {
    if {$line < 1} {fail {Source line out of range.}}
    set start 0
    for {set k 1} {$k < $line} {incr k} {
        set e [string first "\n" $source $start]
        if {$e < 0} {fail {Source line out of range.}}
        set start [expr {$e+1}]
    }
    set e [string first "\n" $source $start]
    if {$e < 0} {set e [string length $source]}
    set text [string range $source $start [expr {$e-1}]]
    if {$column eq "end"} {return $e}
    return [expr {$start+[scalarUnitOffset $text $column]}]
}
proc ::spectral_tk_anchor::targetOffset {source target} {
    # target is a trusted typed object produced by strict SIP parser.
    # Never forward its raw index to the widget.
    set kind [::spectral_sip::data [::spectral_sip::field $target kind]]
    if {$kind eq "editor-edge"} {
        set at [::spectral_sip::data [::spectral_sip::field $target at]]
        if {$at eq "start"} {return [list 0 before-rich start]}
        if {$at eq "end"} {return [list [string length $source] after-rich end]}
        fail {Invalid editor edge.}
    }
    set affinity [::spectral_sip::data [::spectral_sip::field $target affinity]]
    if {$affinity ni {before-rich after-rich}} {fail {Invalid source affinity.}}
    if {$kind eq "source"} {
        set line [::spectral_sip::data [::spectral_sip::field $target line]]
        set col [::spectral_sip::data [::spectral_sip::field $target column]]
        return [list [lineOffset $source $line $col] $affinity {}]
    }
    if {$kind ne "index" || [::spectral_sip::data [::spectral_sip::field $target space]] ne "source"} {fail {Unsupported index space.}}
    set index [::spectral_sip::data [::spectral_sip::field $target index]]
    if {$index eq "end"} {return [list [string length $source] $affinity {}]}
    if {![regexp {\A([1-9][0-9]*)\.([0-9]+|end)\Z} $index -> line col]} {fail {Invalid source index.}}
    set line [decimal $line]
    if {$col ne "end"} {set col [decimal $col]}
    return [list [lineOffset $source $line $col] $affinity {}]
}
proc ::spectral_tk_anchor::canonicalIndex {s} {
    if {![regexp {\A[1-9][0-9]*\.[0-9]+\Z} $s]} {fail {Native widget returned noncanonical index.}}
    return $s
}
proc ::spectral_tk_anchor::capture {widget trustedPath} {
    # Widget command and pathname are fixed by trusted local adapter.
    # No opening, writing or renaming source; only read and verify.
    set disk [readBoundSource $trustedPath]
    set bytes [dict get $disk bytes]
    set projection [sourceProjection $bytes]; set source [dict get $projection text]
    set start [canonicalIndex [$widget index 1.0]]
    set end [canonicalIndex [$widget index "end - 1 chars"]]
    # The synthetic Tk final newline is NOT in the source projection.
    if {$start ne "1.0" || [$widget get $start $end] ne $source} {
        fail {Widget does not exactly match clean logical source.}
    }
    set dump [$widget dump -text -window -image $start $end]
    if {[llength $dump] % 3 || [llength $dump] > 150000} {fail {Invalid or oversized widget dump.}}
    set segs {};set offset 0;set next $start
    for {set i 0} {$i < [llength $dump]} {incr i 3} {
        lassign [lrange $dump $i [expr {$i+2}]] kind value at
        set at [canonicalIndex $at]
        if {$i+3 < [llength $dump]} {set stop [lindex $dump [expr {$i+5}]]} else {set stop $end}
        set stop [canonicalIndex $stop]
        if {$at ne $next || ![$widget compare $at < $stop] || ![$widget compare $stop <= $end]} {fail {Noncontiguous widget dump.}}
        set got [$widget get $at $stop]
        set first $offset
        switch -- $kind {
            text {
                if {$value eq "" || $got ne $value} {fail {Widget text run differs from dump.}}
                incr offset [string length $value]
            }
            window - image {
                if {$got ne ""} {fail {Rich atom contributes compiler source.}}
                # Require exactly one native widget index for each atom.
                set one 0
                foreach unit {indices chars} {
                    if {![catch {set candidate [$widget index "$at + 1 $unit"]}] && $candidate eq $stop} {set one 1}
                }
                if {!$one} {fail {Cannot prove rich atom index width.}}
            }
            default {fail {Unknown widget dump component.}}
        }
        lappend segs [dict create kind $kind value $value start $at stop $stop first $first last $offset]
        set next $stop
    }
    if {$next ne $end || $offset != [string length $source]} {fail {Widget dump did not cover the logical source.}}
    # Independently reconstruct text, not just its length.
    set recovered ""
    foreach seg $segs {if {[dict get $seg kind] eq "text"} {append recovered [dict get $seg value]}}
    if {$recovered ne $source} {fail {Widget dump source mismatch.}}
    set hash [hashBytes $bytes]
    return [dict merge $disk $projection [dict create hash $hash start $start end $end dump $dump segments $segs]]
}
proc ::spectral_tk_anchor::verifyCurrent {widget snapshot} {
    set start [dict get $snapshot start];set end [dict get $snapshot end]
    if {[$widget index 1.0] ne $start || [$widget index "end - 1 chars"] ne $end ||
        [$widget get $start $end] ne [dict get $snapshot text] ||
        [$widget dump -text -window -image $start $end] ne [dict get $snapshot dump]} {
        fail {Widget changed since source snapshot.}
    }
    set now [readBoundSource [dict get $snapshot path]]
    if {[dict get $now identity] ne [dict get $snapshot identity] ||
        [dict get $now bytes] ne [dict get $snapshot bytes]} {fail {Authoritative source changed since snapshot.}}
}
proc ::spectral_tk_anchor::resolveSnapshot {widget snapshot target} {
    set source [dict get $snapshot text]
    lassign [targetOffset $source $target] offset affinity edge
    set start [dict get $snapshot start];set end [dict get $snapshot end]
    if {$edge eq "start"} {return $start}
    if {$edge eq "end"} {return $end}
    set candidates {}
    if {$offset == 0} {lappend candidates $start}
    if {$offset == [string length $source]} {lappend candidates $end}
    foreach seg [dict get $snapshot segments] {
        set first [dict get $seg first];set last [dict get $seg last]
        if {$offset < $first || $offset > $last} continue
        set at [dict get $seg start];set stop [dict get $seg stop]
        if {$offset == $first} {lappend candidates $at}
        if {$offset == $last} {lappend candidates $stop}
        if {$offset <= $first || $offset >= $last} continue
        if {[dict get $seg kind] ne "text"} {fail {Unexpected non-text internal boundary.}}
        set delta [expr {$offset-$first}]
        set prefix [string range [dict get $seg value] 0 [expr {$delta-1}]]
        set suffix [string range [dict get $seg value] $delta end]
        set possible {}
        # Tk8.6/9 and native char/index units may differ around astral
        # text. Try only locally derived unit/scalar counts; accept
        # solely an independently verified exact internal boundary.
        foreach n [lsort -integer -unique [list $delta [::spectral_sip::scalarLength $prefix]]] {
            foreach unit {indices chars} {
                if {[catch {set p [canonicalIndex [$widget index "$at + $n $unit"]]}]} continue
                if {[$widget compare $p > $at] && [$widget compare $p < $stop] &&
                    [$widget get $at $p] eq $prefix && [$widget get $p $stop] eq $suffix} {lappend possible $p}
            }
        }
        set possible [lsort -unique $possible]
        if {[llength $possible] != 1} {fail {Native internal scalar boundary is ambiguous or unmappable.}}
        lappend candidates [lindex $possible 0]
    }
    set candidates [lsort -unique $candidates]
    if {![llength $candidates]} {fail {No proven source boundary.}}
    set chosen [lindex $candidates 0]
    foreach p $candidates {
        if {[$widget get $start $p] ne [string range $source 0 [expr {$offset-1}]] ||
            [$widget get $p $end] ne [string range $source $offset end]} {fail {Candidate source prefix/suffix mismatch.}}
        if {($affinity eq "before-rich" && [$widget compare $p < $chosen]) ||
            ($affinity eq "after-rich" && [$widget compare $p > $chosen])} {set chosen $p}
    }
    return $chosen
}

# Batch planner: prove snapshot once on each side of all read-only
# resolutions, then require the transaction adapter to recheck just before
# mutation. Avoid rescanning disk+dump for every item in a large batch.
proc ::spectral_tk_anchor::resolveBatch {widget snapshot targets} {
    if {![llength $targets] || [llength $targets] > 128} {fail {Invalid source anchor batch.}}
    verifyCurrent $widget $snapshot
    set out {}
    foreach target $targets {lappend out [resolveSnapshot $widget $snapshot $target]}
    verifyCurrent $widget $snapshot
    return $out
}
proc ::spectral_tk_anchor::resolve {widget snapshot target} {
    return [lindex [resolveBatch $widget $snapshot [list $target]] 0]
}
