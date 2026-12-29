# Candidate trusted protected-rich evidence for native note transactions.
# No listener, grant, application hooks, script execution or source writes.
if {![llength [info commands ::spectral_tk_anchor::capture]]} {
    source [file join [file dirname [info script]] spectral_sip_tk_anchors.tcl]
}
if {![llength [info commands ::spectral_tk_source_guard::requireBound]]} {
    source [file join [file dirname [info script]] spectral_tk_source_guard.tcl]
}
namespace eval ::spectral_tk_protected {
    variable MAX_DUMP 150000
    variable MAX_BYTES 8388608
    variable MAX_ATOMS 512
}
proc ::spectral_tk_protected::fail {message} {
    return -code error -errorcode {SIPTK PROTECTED_STATE_REFUSED} $message
}
proc ::spectral_tk_protected::positions {widget source excluded} {
    # Each retained source unit and pre-existing rich atom advances
    # the protected coordinate; each newly owned window advances zero.
    # Unlike native Tk columns, this remains invariant across insertion.
    # Include the Tk sentinel newline for end-anchored tags/marks.
    variable MAX_DUMP
    variable MAX_ATOMS
    set end [::spectral_tk_anchor::canonicalIndex [$widget index end]]
    set dump [$widget dump -all 1.0 $end]
    if {[llength $dump]%3 || [llength $dump]>$MAX_DUMP ||
        [llength $excluded]>64 || [llength [lsort -unique $excluded]]!=[llength $excluded]} {
        fail {Protected widget dump or exclusion set exceeds limits.}
    }
    set groups {};set last {};set atom {}
    foreach {kind value at} $dump {
        set at [::spectral_tk_anchor::canonicalIndex $at]
        if {$last ne {} && $at ne $last} {
            if {![$widget compare $last < $at]} {fail {Unordered native dump.}}
            lappend groups [list $last $atom]
            set atom {}
        }
        set last $at
        switch -- $kind {
            text - image - window {
                if {$atom ne {}} {fail {Multiple native atoms at one index.}}
                set atom [list $kind $value]
            }
            mark - tagon - tagoff {}
            default {fail {Unrecognized protected dump component.}}
        }
    }
    if {$last ne {}} {lappend groups [list $last $atom]}
    if {![llength $groups] || [lindex $groups 0 0] ne "1.0"} {fail {Incomplete native dump start.}}
    set coords {};set retained {};set allNames {};set windows {};set images {};set skipped {};set units 0;set reconstructed ""
    set count [llength $groups]
    for {set i 0} {$i<$count} {incr i} {
        lassign [lindex $groups $i] at data
        dict set coords $at $units
        set stop [expr {$i+1<$count ? [lindex $groups [expr {$i+1}] 0] : $end}]
        if {$at eq $end} {
            if {$data ne {} || $i+1!=$count} {fail {Unexpected content past native end.}}
            continue
        }
        if {![$widget compare $at < $stop] || ![$widget compare $stop <= $end] || $data eq {}} {
            fail {Native dump does not cover intervening indices.}
        }
        lassign $data kind value
        set got [$widget get $at $stop]
        if {$kind eq "text"} {
            if {$value eq "" || $value ne $got} {fail {Protected native text disagrees with dump.}}
            append reconstructed $value
            incr units [string length $value]
        } else {
            if {$value eq "" || $value in $allNames || [llength $allNames]>=$MAX_ATOMS || $got ne "" ||
                [$widget index "$at + 1 indices"] ne $stop} {fail {Unmaterialized, duplicate or unproved rich atom.}}
            lappend allNames $value
            if {$kind eq "window"} {lappend windows $value} else {lappend images $value}
            if {$kind eq "window" && $value in $excluded} {
                lappend skipped $value
            } else {
                lappend retained [list $units $kind $value $at]
                incr units
            }
        }
    }
    dict set coords $end $units
    if {$reconstructed ne "${source}\n" || [lsort $skipped] ne [lsort $excluded]} {
        fail {Exact source or newly owned window set not verified.}
    }
    dict create coords $coords retained $retained windows [lsort $windows] images [lsort $images]
}
proc ::spectral_tk_protected::coordinate {widget coords index} {
    set at [::spectral_tk_anchor::canonicalIndex [$widget index $index]]
    if {![dict exists $coords $at]} {fail {Native mark or tag boundary missing from full dump.}}
    dict get $coords $at
}
proc ::spectral_tk_protected::ranges {widget coords tag} {
    set native [$widget tag ranges $tag];set out {}
    if {[llength $native]%2} {fail {Malformed native tag ranges.}}
    foreach {a b} $native {
        set first [coordinate $widget $coords $a];set last [coordinate $widget $coords $b]
        if {$first>$last} {fail {Inverted native tag range.}}
        # A tag exclusively on newly inserted windows disappears from
        # the comparison. Never erase an old rich atom: it has width 1.
        if {$first==$last} continue
        if {[llength $out] && $first<[lindex $out end]} {fail {Overlapping native tag ranges.}}
        if {[llength $out] && $first==[lindex $out end]} {
            lset out end $last
        } else {
            lappend out $first $last
        }
    }
    return $out
}
proc ::spectral_tk_protected::options {rows} {
    # Tk configure queries return option descriptor lists. Alias rows
    # contain no value. Preserve current values only; never eval values.
    set pairs {}
    if {[llength $rows]>256 || [string length $rows]>1048576} {fail {Native configure evidence exceeds bounds.}}
    foreach row $rows {
        if {[llength $row]==2} continue
        if {[llength $row]!=5} {fail {Unexpected native configure descriptor.}}
        lappend pairs [list [lindex $row 0] [lindex $row 4]]
    }
    lsort -index 0 $pairs
}
proc ::spectral_tk_protected::tagsAndMarks {widget coords} {
    set tags {};set marks {}
    if {[llength [$widget tag names]]>4096 || [llength [$widget mark names]]>4096} {fail {Too many protected tags or marks.}}
    # Tag names are in increasing priority order. Preserve that order.
    foreach tag [$widget tag names] {
        set bindings {}
        foreach event [lsort [$widget tag bind $tag]] {
            lappend bindings [list $event [$widget tag bind $tag $event]]
        }
        lappend tags [list $tag [options [$widget tag configure $tag]] [ranges $widget $coords $tag] $bindings]
    }
    foreach mark [lsort [$widget mark names]] {
        lappend marks [list $mark [coordinate $widget $coords $mark] [$widget mark gravity $mark]]
    }
    if {[string length [list $tags $marks]]>4194304} {fail {Protected tag and mark evidence exceeds bounds.}}
    list $tags $marks
}
proc ::spectral_tk_protected::mapState {trustedMapVars excluded} {
    # The first mapping is the general note/file mapping. Only its
    # exact locally-owned new keys can be omitted. Every other supplied
    # mapping entry is retained, including orphan entries.
    set out {};set seen {}
    set first 1
    foreach var $trustedMapVars {
        if {![regexp {\A::[A-Za-z_][A-Za-z0-9_:]*\Z} $var] || $var in $seen} {fail {Invalid trusted mapping name.}}
        lappend seen $var
        upvar #0 $var mapping
        if {![array exists mapping]} {fail {Expected trusted mapping array unavailable.}}
        set pairs {}
        if {[array size mapping]>8192} {fail {Protected mapping exceeds entry limit.}}
        foreach name [lsort [array names mapping]] {
            if {$first && $name in $excluded} continue
            lappend pairs [list $name $mapping($name)]
        }
        lappend out [list $var $pairs]
        set first 0
    }
    if {[string length $out]>4194304} {fail {Protected mapping evidence exceeds byte limit.}}
    return $out
}
proc ::spectral_tk_protected::readAttachment {path sourcePath limit} {
    # Legacy app local mappings can be relative to the current named
    # source. No request path or remote content can reach this helper.
    if {$path eq "" || $limit<0} {fail {Unverifiable retained attachment.}}
    if {[file pathtype $path] ne "absolute"} {set path [file join [file dirname $sourcePath] $path]}
    ::spectral_tk_source_guard::rawSnapshot $path 0 $limit
}
proc ::spectral_tk_protected::nativeAtom {widget kind name at remaining} {
    # Existing materialized buttons only. Never trigger a -create
    # script, invoke a button, or evaluate an existing binding.
    if {$kind eq "window"} {
        if {[$widget window cget $at -window] ne $name ||
            ![winfo exists $name] || [winfo class $name] ne "Button"} {
            fail {Retained window is not a materialized supported button.}
        }
        set bindings {}
        foreach event [lsort [bind $name]] {lappend bindings [list $event [bind $name $event]]}
        set result [list [options [$widget window configure $at]] [options [$name configure]] [bindtags $name] $bindings]
        # Audio/image button graphic, if any, is covered by its photo
        # bytes as well as by the mapped original file bytes.
        set photo [$name cget -image]
    } else {
        set result [list [options [$widget image configure $at]]]
        set photo [$widget image cget $at -image]
        if {$photo eq ""} {fail {Retained image has no photo.}}
    }
    if {$photo ne ""} {
        if {[image type $photo] ne "photo" || [image width $photo]*[image height $photo]>1048576 ||
            $remaining<0} {fail {Retained image exceeds supported evidence bounds.}}
        set png [$photo data -format png]
        if {[string length $png]>$remaining} {fail {Retained image evidence exceeds byte budget.}}
        lappend result [list $photo [image width $photo] [image height $photo] $png]
        set consumed [string length $png]
    } else {set consumed 0}
    list $result $consumed
}
proc ::spectral_tk_protected::nativeChildren {widget} {
    winfo children $widget
}
proc ::spectral_tk_protected::inventory {widget projection childInspect} {
    # No orphan children or detached media can silently disappear.
    # Legacy Spectral creates direct children; unknown native windows
    # (including siblings/ancestors) are outside this candidate scope.
    if {[lsort [$widget window names]] ne [dict get $projection windows] ||
        [lsort [$widget image names]] ne [dict get $projection images] ||
        [lsort [{*}$childInspect $widget]] ne [dict get $projection windows]} {
        fail {Unknown, orphaned or unmaterialized rich child detected.}
    }
}
proc ::spectral_tk_protected::capture {widget sourcePath generation trustedMapVars excluded {atomInspect ::spectral_tk_protected::nativeAtom} {childInspect ::spectral_tk_protected::nativeChildren}} {
    variable MAX_BYTES
    if {$generation eq "" || [llength $trustedMapVars]<3 || ![llength $atomInspect] || ![llength $childInspect]} {fail {Trusted open generation and mapping arrays required.}}
    set localGeneration [::spectral_tk_source_guard::bindingGeneration $sourcePath]
    set bound [::spectral_tk_source_guard::requireBound $sourcePath]
    set companion [dict get $::spectral_tk_source_guard::opened companion]
    if {[dict exists $companion bytes] && [string length [dict get $companion bytes]]>$MAX_BYTES} {fail {Retained HLT is too large for candidate session.}}
    if {[string length [dict get $bound bytes]]>1048576 || [binary encode hex [string range [dict get $bound bytes] 0 2]] eq "efbbbf"} {
        fail {Candidate source limit or BOM convention not supported.}
    }
    set source [dict get $bound logical]
    set projection [positions $widget $source $excluded]
    inventory $widget $projection $childInspect
    set cfg [options [$widget configure]]
    set style [tagsAndMarks $widget [dict get $projection coords]]
    set maps [mapState $trustedMapVars $excluded]
    set retained {};set budget $MAX_BYTES
    foreach atom [dict get $projection retained] {
        lassign $atom offset kind name at
        # Only one of the three established media mappings may claim
        # a retained atom. Unknown or ambiguous media are refused.
        set found {}
        foreach var [lrange $trustedMapVars 0 2] {
            upvar #0 $var mapping
            if {[info exists mapping($name)]} {lappend found [list $var $mapping($name)]}
        }
        if {[llength $found]!=1} {fail {Retained rich atom lacks a unique local attachment mapping.}}
        set mapIndex [lsearch -exact $trustedMapVars [lindex $found 0 0]]
        if {($kind eq "image" && $mapIndex!=1) || ($kind eq "window" && $mapIndex==1)} {fail {Retained media mapping type mismatch.}}
        set file [readAttachment [lindex $found 0 1] $sourcePath $budget]
        incr budget -[string length [dict get $file bytes]]
        lassign [{*}$atomInspect $widget $kind $name $at $budget] evidence consumed
        if {![string is integer -strict $consumed] || $consumed<0 || $consumed>$budget} {fail {Invalid retained media evidence size.}}
        incr budget -$consumed
        lappend retained [list $offset $kind $name $file $evidence]
    }
    # Local mutation during an evidence read is refused. No update,
    # event loop or callback execution except fixed trusted inspectors.
    set now [::spectral_tk_source_guard::requireBound $sourcePath]
    if {[::spectral_tk_source_guard::bindingGeneration $sourcePath] ne $localGeneration ||
        ![::spectral_tk_source_guard::same $bound $now] ||
        ![::spectral_tk_source_guard::same $companion [dict get $::spectral_tk_source_guard::opened companion]] ||
        [mapState $trustedMapVars $excluded] ne $maps ||
        [positions $widget $source $excluded] ne $projection ||
        [options [$widget configure]] ne $cfg ||
        [tagsAndMarks $widget [dict get $projection coords]] ne $style} {fail {Binding or mapping changed during evidence read.}}
    inventory $widget $projection $childInspect
    # File evidence uses full raw bytes and inode/parent identity; a
    # timestamp-only change is conservative refusal here.
    list $generation $localGeneration $bound $companion $cfg $style $maps $retained $budget
}

# Candidate preflight must leave capacity for the new note atoms,
# before any sidecar staging. The remaining byte budget is part of
# the exact normalized retained evidence (not a wire field).
proc ::spectral_tk_protected::canFitNotes {evidence count byteCount} {
    variable MAX_ATOMS
    if {[llength $evidence]!=9 || $count<1 || $count>64 || $byteCount<1 || $byteCount>1048576} {return 0}
    set maps [lindex $evidence 6];set retained [lindex $evidence 7]
    set budget [lindex $evidence 8]
    expr {[llength $retained]+$count<=$MAX_ATOMS &&
        [llength [lindex $maps 0 1]]+$count<=8192 && $byteCount<=$budget}
}
# The actual application uses ctext .t Frame and native Text .t.t.
# Legacy window buttons are children of .t (siblings of .t.t), while
# candidate new buttons are direct children of .t.t. Only the exact
# known line-map sibling is exempted as structural; all other
# children must be accounted for as embedded atoms.
proc ::spectral_tk_protected::compositeInventory {widget parent parentClass children parentChildren lineMapClass} {
    if {$widget ne "$parent.t" || $parentClass ni {Frame TFrame Ctext} ||
        [llength [lsort -unique $parentChildren]]!=[llength $parentChildren] ||
        [llength [lsearch -all -exact $parentChildren $widget]]!=1} {
        fail {Unrecognized native ctext container.}
    }
    set foundLineMap [expr {"$parent.l" in $parentChildren}]
    if {$foundLineMap && $lineMapClass ni {Text Canvas}} {fail {Unrecognized ctext structural line-map child.}}
    if {!$foundLineMap && $lineMapClass ne ""} {fail {Inconsistent ctext structural line-map.}}
    set result $children
    foreach child $parentChildren {
        if {$child eq $widget || ($foundLineMap && $child eq "$parent.l")} continue
        lappend result $child
    }
    if {[llength [lsort -unique $result]]!=[llength $result]} {fail {Duplicate native child inventory.}}
    return [lsort $result]
}
proc ::spectral_tk_protected::ctextChildren {widget} {
    if {![winfo exists $widget] || [winfo class $widget] ne "Text"} {fail {Native Text widget required.}}
    set parent [winfo parent $widget]
    if {![winfo exists $parent]} {fail {Native ctext container unavailable.}}
    set lineMapClass ""
    if {[winfo exists "$parent.l"]} {set lineMapClass [winfo class "$parent.l"]}
    compositeInventory $widget $parent [winfo class $parent] [winfo children $widget] [winfo children $parent] $lineMapClass
}
# Construct only by a trusted local opt-in action. It is a lease to a
# particular actual named document generation, not a wire-level ID.
# No listener or application menu is enabled. The optional inspectors
# are fixed dependency injection for independent tests, never messages.
oo::class create ::spectral_tk_protected::Lease {
    variable widget path mapVars pathGetter generation atomInspect children revoked
    constructor {trustedWidget trustedPath trustedMapVars trustedPathGetter {trustedAtomInspect ::spectral_tk_protected::nativeAtom} {trustedChildren ::spectral_tk_protected::ctextChildren}} {
        if {![llength $trustedPathGetter] || ![llength $trustedAtomInspect] || ![llength $trustedChildren]} {
            ::spectral_tk_protected::fail {Trusted local editor binding callbacks required.}
        }
        set widget $trustedWidget;set path [file normalize $trustedPath]
        set mapVars $trustedMapVars;set pathGetter $trustedPathGetter
        set atomInspect $trustedAtomInspect;set children $trustedChildren
        set generation [::spectral_tk_source_guard::bindingGeneration $path]
        set revoked 0
        # A lease cannot be acquired over an unproved actual editor.
        my inspect {}
    }
    method check {} {
        if {$revoked} {::spectral_tk_protected::fail {Local editor lease revoked. Obtain a new local grant.}}
        if {[catch {
            set current [{*}$pathGetter]
            set valid [expr {$current ne "" && [file normalize $current] eq $path &&
                [::spectral_tk_source_guard::bindingGeneration $path] eq $generation}]
        }] || !$valid} {
            set revoked 1
            ::spectral_tk_protected::fail {Current editor document generation changed. Obtain a new local grant.}
        }
    }
    method inspect {excluded} {
        my check
        set result [::spectral_tk_protected::capture $widget $path $generation $mapVars $excluded $atomInspect $children]
        my check
        return $result
    }
}
