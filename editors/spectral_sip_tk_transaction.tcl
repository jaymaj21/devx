# Candidate native note transaction. No UI, listener, grant, source write
# or eval of received data. The trusted application adapter must supply
# binding/protected-rich evidence and fixed local place/owns/remove hooks.
source [file join [file dirname [file normalize [info script]]] spectral_sip_tk_sidecars.tcl]
namespace eval ::spectral_tk_transaction {}
proc ::spectral_tk_transaction::fail {message} {
    return -code error -errorcode {SIPTK TRANSACTION_REFUSED} $message
}
proc ::spectral_tk_transaction::uncertain {} {
    return -code error -errorcode {SIPTK TRANSACTION_UNCERTAIN} {Note insertion not proven; local draft and staged files preserved for recovery.}
}
proc ::spectral_tk_transaction::media {snapshot} {
    set out {}
    foreach seg [dict get $snapshot segments] {
        set k [dict get $seg kind]
        if {$k ne "text"} {
            lappend out [list [dict get $seg first] $k [dict get $seg value]]
        }
    }
    return $out
}
proc ::spectral_tk_transaction::compare {widget a b} {
    set i [dict get $a at];set j [dict get $b at]
    if {[$widget compare $i < $j]} {return -1}
    if {[$widget compare $i > $j]} {return 1}
    # New atom goes before an existing one at the same boundary.
    # Equal-position new atoms retain their original request order.
    expr {[dict get $a ordinal]-[dict get $b ordinal]}
}
proc ::spectral_tk_transaction::plan {widget snap items names} {
    if {[llength $items] != [llength $names] || [llength [lsort -unique $names]] != [llength $names]} {fail {Invalid local note names.}}
    set targets {};foreach item $items {lappend targets [::spectral_sip::field $item target]}
    set positions [::spectral_tk_anchor::resolveBatch $widget $snap $targets]
    set old {};set events {}
    foreach seg [dict get $snap segments] {
        if {[dict get $seg kind] ne "text"} {
            if {[dict get $seg value] in $names} {fail {Local widget name collision.}}
            lappend old [dict create at [dict get $seg start] ordinal 1000000 atom [list [dict get $seg first] [dict get $seg kind] [dict get $seg value]]]
        }
    }
    set ordinal 0
    foreach item $items name $names at $positions {
        set offset [lindex [::spectral_tk_anchor::targetOffset [dict get $snap text] [::spectral_sip::field $item target]] 0]
        lappend events [dict create at $at ordinal $ordinal atom [list $offset window $name] name $name]
        incr ordinal
    }
    set merged [lsort -command [list ::spectral_tk_transaction::compare $widget] [concat $old $events]]
    set descending [lreverse [lsort -command [list ::spectral_tk_transaction::compare $widget] $events]]
    dict create merged $merged descending $descending
}
proc ::spectral_tk_transaction::expected {plan applied} {
    set out {}
    foreach e [dict get $plan merged] {
        if {![dict exists $e name] || [dict get $e name] in $applied} {lappend out [dict get $e atom]}
    }
    return $out
}
proc ::spectral_tk_transaction::prove {widget snap inspect original owns plan applied} {
    # inspect excludes exactly the owned newly placed windows from its
    # protected-rich evidence, but includes every preexisting element,
    # source style and document-open generation. Fixed trusted callback.
    set now [::spectral_tk_anchor::capture $widget [dict get $snap path]]
    foreach k {path identity bytes text hash} {
        if {[dict get $now $k] ne [dict get $snap $k]} {fail {Clean source or binding changed.}}
    }
    set names {};foreach rec $applied {lappend names [dict get $rec name]}
    if {[media $now] ne [expected $plan $names] || [{*}$inspect $names] ne $original} {fail {Rich placement or protected state changed.}}
    foreach rec $applied {if {![{*}$owns $rec]} {fail {Local note ownership not verified.}}}
    # Catch changes occurring during trusted callback verification.
    ::spectral_tk_anchor::verifyCurrent $widget $now
    return $now
}
proc ::spectral_tk_transaction::execute {widget snap items nonce existingIds expectedEvidence inspect place owns remove {trustedSubfolder .spectral}} {
    # All callback prefixes and nonce selected locally, never from a
    # received frame. Place/remove MUST NOT process events or source
    # edits. A candidate is not a live SIP session until native parity.
    if {![regexp {\A[0-9a-f]{32}\Z} $nonce]} {fail {Invalid local nonce.}}
    if {![llength $items] || [llength $items]>64} {fail {Native protected batch exceeds capacity.}}
    foreach prefix [list $inspect $place $owns $remove] {if {![llength $prefix]} {fail {Trusted local hooks required.}}}
    set names {};set ordinal 0
    foreach item $items {lappend names "${widget}.sip_${nonce}_[incr ordinal]"}
    set original [{*}$inspect {}]
    if {$original ne $expectedEvidence} {fail {Bound document generation or protected-rich revision changed.}}
    set plan [plan $widget $snap $items $names]
    set applied {};set stage [::spectral_tk_sidecar::Stage new $snap $nonce $trustedSubfolder]
    try {
        prove $widget $snap $inspect $original $owns $plan $applied
        set paths [$stage stage $items $existingIds]
        # Stage may have written files, but no widget mutations yet.
        # Explicitly prove rollback of the staged files on this path;
        # a destructor alone cannot communicate preserved recovery.
        if {[catch {prove $widget $snap $inspect $original $owns $plan $applied} msg opts]} {
            set outcome [$stage rollback]
            if {[llength [dict get $outcome preserved]]} {uncertain}
            return -options $opts $msg
        }
        set safe 1
        try {
            foreach event [dict get $plan descending] {
                set rec [dict merge [lindex $paths [dict get $event ordinal]] $event]
                # A thrown callback may have partially inserted a note.
                # Only rollback when the previous state is still proven.
                set safe 0
                if {[catch {{*}$place $rec}]} {
                    if {![catch {prove $widget $snap $inspect $original $owns $plan $applied}]} {set safe 1}
                    fail {Local placement refused.}
                }
                lappend applied $rec
                prove $widget $snap $inspect $original $owns $plan $applied
                set safe 1
            }
            set out [$stage commit]
            # Local-only exact placements for a potential separately
            # invoked trusted undo. Never put plan/path data on the wire.
            return [dict create insertedIds [lmap r $out {dict get $r id}] localRecords $out localUndo [dict create plan $plan applied $applied]]
        } on error {} {
            # Never delete any stage file if unproven widget state could
            # still reference it. Rollback only in reverse placement
            # order, proving before and after *each* exact owned removal.
            if {$safe && ![catch {prove $widget $snap $inspect $original $owns $plan $applied}]} {
                foreach rec [lreverse $applied] {
                    if {[catch {
                        if {![{*}$owns $rec]} {error {unproven note ownership}}
                        {*}$remove $rec
                        set applied [lrange $applied 0 end-1]
                        prove $widget $snap $inspect $original $owns $plan $applied
                    }]} {set safe 0;break}
                }
                if {$safe} {
                    set outcome [$stage rollback]
                    if {![llength [dict get $outcome preserved]]} {fail {Insertion refused; verified prior state restored.}}
                    uncertain
                }
            }
            $stage preserve
            uncertain
        }
    } finally {
        $stage destroy
    }
}
