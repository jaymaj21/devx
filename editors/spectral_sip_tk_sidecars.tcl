# Staged local note sidecar creation for a future native Tk adapter.
# No Tk widget actions, no source writes, no remote paths or eval.
if {![llength [info commands ::spectral_tk_anchor::capture]]} {
    source [file join [file dirname [file normalize [info script]]] spectral_sip_tk_anchors.tcl]
}
namespace eval ::spectral_tk_sidecar {}
proc ::spectral_tk_sidecar::fail {message} {
    return -code error -errorcode {SIPTK SIDECAR_REFUSED} $message
}
proc ::spectral_tk_sidecar::dirIdentity {path} {
    file lstat $path st
    if {$st(type) ne "directory"} {fail {Note folder is not a regular local directory.}}
    return [list $st(dev) $st(ino)]
}
proc ::spectral_tk_sidecar::fileIdentity {path} {
    file lstat $path st
    if {$st(type) ne "file"} {fail {Note sidecar is not a regular file.}}
    return [list $st(dev) $st(ino)]
}
proc ::spectral_tk_sidecar::validateSubfolder {name} {
    # One trusted local portable directory component, not a path.
    # Also reject DOS device names even on Unix (release is portable).
    if {![regexp {\A[A-Za-z0-9_.-]{1,64}\Z} $name] ||
        $name in {. ..} || [string index $name end] eq "." ||
        [regexp -nocase {\A(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|\Z)} $name]} {
        fail {Unsafe local sidecar folder name.}
    }
    return $name
}
oo::class create ::spectral_tk_sidecar::Stage {
    variable snapshot parent parentIdentity folder folderIdentity nonce records status rollbackResult
    constructor {trustedSnapshot trustedNonce {subfolder .spectral}} {
        set records {};set status new;set rollbackResult {}
        # The nonce is local, independent from the wire token/request ID.
        if {![regexp {\A[0-9a-f]{32}\Z} $trustedNonce]} {::spectral_tk_sidecar::fail {Invalid local note staging identity.}}
        set subfolder [::spectral_tk_sidecar::validateSubfolder $subfolder]
        set nonce $trustedNonce;set snapshot $trustedSnapshot
        my verifySource
        set parent [file dirname [dict get $snapshot path]]
        set parentIdentity [::spectral_tk_sidecar::dirIdentity $parent]
        set folder [file join $parent $subfolder]
        # No side effect until every typed note in the batch is preflighted.
        set folderIdentity {}
    }
    method verifySource {} {
        set now [::spectral_tk_anchor::readBoundSource [dict get $snapshot path]]
        if {[dict get $now identity] ne [dict get $snapshot identity] ||
            [dict get $now bytes] ne [dict get $snapshot bytes]} {::spectral_tk_sidecar::fail {Bound source changed; sidecar staging refused.}}
    }
    method ensureFolder {} {
        if {[::spectral_tk_sidecar::dirIdentity $parent] ne $parentIdentity} {::spectral_tk_sidecar::fail {Bound parent directory changed.}}
        if {[catch {file lstat $folder st} msg opts]} {
            if {[lindex [dict get $opts -errorcode] 1] ne "ENOENT"} {::spectral_tk_sidecar::fail {Cannot verify local note folder.}}
            file mkdir $folder
        }
        # lstat checks even dangling links rather than following them.
        set folderIdentity [::spectral_tk_sidecar::dirIdentity $folder]
        if {[file normalize $folder] ne $folder} {::spectral_tk_sidecar::fail {Local note folder is not canonical.}}
        my verifyFolder
    }
    method verifyFolder {} {
        if {[::spectral_tk_sidecar::dirIdentity $parent] ne $parentIdentity ||
            [::spectral_tk_sidecar::dirIdentity $folder] ne $folderIdentity} {
            ::spectral_tk_sidecar::fail {Local note directory changed.}
        }
    }
    method stage {items {existingIds {}}} {
        if {$status ne "new"} {::spectral_tk_sidecar::fail {Stage already used.}}
        if {![llength $items] || [llength $items] > 128} {::spectral_tk_sidecar::fail {Invalid note batch.}}
        set planned {};set used $existingIds;set ordinal 0;set total 0
        # All remote fields are typed literal payload data. Preflight
        # identity/content/size across whole batch BEFORE mkdir/write.
        foreach item $items {
            incr ordinal
            set p [::spectral_sip::field $item payload]
            if {[::spectral_sip::kind [::spectral_sip::field $p kind]] ne "string" || [::spectral_sip::data [::spectral_sip::field $p kind]] ne "note"} {::spectral_tk_sidecar::fail {Only native note sidecars are supported.}}
            set d [::spectral_sip::data $p]
            if {[dict exists $d label] && ([::spectral_sip::kind [dict get $d label]] ne "string" || [::spectral_sip::data [dict get $d label]] ne "N")} {::spectral_tk_sidecar::fail {Native note label must be N.}}
            if {[::spectral_sip::kind [::spectral_sip::field $p text]] ne "string"} {::spectral_tk_sidecar::fail {Note text must be literal string.}}
            set literal [::spectral_sip::data [::spectral_sip::field $p text]]
            if {[::spectral_sip::scalarLength $literal] < 1 || [::spectral_sip::scalarLength $literal] > 65536} {::spectral_tk_sidecar::fail {Note literal length limit.}}
            # Ensure even a local caller cannot supply an invalid scalar
            # or NUL; strict JSON-string roundtrip performs that check.
            set check [::spectral_sip::readJson [encoding convertto utf-8 [::spectral_sip::quoteJson $literal]]]
            if {[::spectral_sip::data $check] ne $literal} {::spectral_tk_sidecar::fail {Invalid literal note.}}
            set bytes [encoding convertto utf-8 $literal]
            incr total [string length $bytes]
            if {$total > 1048576} {::spectral_tk_sidecar::fail {Note batch byte limit.}}
            if {[dict exists $d id]} {
                if {[::spectral_sip::kind [dict get $d id]] ne "string"} {::spectral_tk_sidecar::fail {Invalid note identity type.}}
                set id [::spectral_sip::data [dict get $d id]]
            } else {set id "spectral-note-$nonce-$ordinal"}
            if {![regexp {\A[A-Za-z][A-Za-z0-9_.:-]*\Z} $id] || [string length $id] > 128 || $id in $used} {
                ::spectral_tk_sidecar::fail {Duplicate or invalid note identity.}
            }
            lappend used $id
            set path [file join $folder [format "sip-%s-%04d.txt" $nonce $ordinal]]
            lappend planned [dict create id $id path $path bytes $bytes]
        }
        set status staging
        try {
            my verifySource
            my ensureFolder
            foreach record $planned {
                my verifyFolder
                set path [dict get $record path]
                # EXCL guarantees a preexisting local path is never
                # overwritten. Permissions 0600 on Unix (Windows
                # permissions depend on parent access controls).
                set ch [open $path {WRONLY CREAT EXCL} 0600]
                dict set record complete 0
                dict set record identity {}
                lappend records $record
                try {
                    set identity [::spectral_tk_sidecar::fileIdentity $path]
                    dict set record identity $identity
                    lset records end $record
                    fconfigure $ch -encoding binary -translation binary
                    puts -nonewline $ch [dict get $record bytes]
                    flush $ch
                    close $ch;set ch {}
                    my verifyFolder
                    set readback [::spectral_tk_anchor::readBoundSource $path]
                    if {[::spectral_tk_sidecar::fileIdentity $path] ne $identity ||
                        [dict get $readback bytes] ne [dict get $record bytes]} {::spectral_tk_sidecar::fail {Note sidecar proof failed.}}
                    dict set record stat [dict get $readback identity]
                    dict set record complete 1
                    lset records end $record
                } finally {if {$ch ne ""} {catch {close $ch}}}
            }
            my verifySource
            set status staged
            return [my paths]
        } on error {msg opts} {
            set outcome [my rollback]
            if {[llength [dict get $outcome preserved]]} {
                return -code error -errorcode {SIPTK SIDECAR_UNCERTAIN} {Staging failed; uncertain sidecar(s) preserved for local recovery.}
            }
            ::spectral_tk_sidecar::fail {Staging refused; own verified sidecars rolled back.}
        }
    }
    method paths {} {
        # Local caller only. No raw note bytes or filesystem paths go
        # into SIP receipts; the actual adapter returns logical IDs.
        set out {}
        foreach r $records {lappend out [dict create id [dict get $r id] path [dict get $r path]]}
        return $out
    }
    method verifiedRecord {r} {
        if {![dict get $r complete]} {return 0}
        my verifyFolder
        set path [dict get $r path]
        set n [::spectral_tk_anchor::readBoundSource $path]
        expr {[::spectral_tk_sidecar::fileIdentity $path] eq [dict get $r identity] &&
            [dict get $n identity] eq [dict get $r stat] && [dict get $n bytes] eq [dict get $r bytes]}
    }
    method commit {} {
        # Call only after actual widget/HLT mapping verified. This
        # transfers local sidecar ownership to the editor, not Save.
        if {$status ne "staged"} {::spectral_tk_sidecar::fail {Stage not ready for commit.}}
        my verifySource
        foreach r $records {
            if {![my verifiedRecord $r]} {::spectral_tk_sidecar::fail {Note sidecar changed before commit.}}
        }
        set status committed
        return [my paths]
    }
    method preserve {} {
        # Transaction cannot prove that all widget references disappeared.
        # Transfer the files to local recovery without deleting anything.
        # Even verified files may be referenced by a partially applied edit.
        if {$status ni {staging staged}} {::spectral_tk_sidecar::fail {Stage cannot be preserved.}}
        set status preserved
        return [my paths]
    }
    method rollback {} {
        if {$status in {committed preserved}} {::spectral_tk_sidecar::fail {Retained sidecars belong to editor/recovery; no staging rollback.}}
        if {$status eq "rolledback"} {return $rollbackResult}
        set removed {};set preserved {}
        foreach r [lreverse $records] {
            set path [dict get $r path]
            # Unknown/incomplete/replaced/modified files stay recoverable.
            # Even if an optical filename matches, verify owned identity,
            # exact bytes and directory before deleting only this file.
            if {[catch {my verifiedRecord $r} ok] || !$ok} {
                lappend preserved $path;continue
            }
            if {[catch {file delete $path}]} {lappend preserved $path} else {lappend removed $path}
        }
        set status rolledback
        # Keep records for local recovery report, but never attempt a
        # second automatic delete after a rollback decision.
        set rollbackResult [dict create removed $removed preserved $preserved]
        return $rollbackResult
    }
    destructor {
        if {[info exists status] && $status in {staging staged}} {catch {my rollback}}
    }
    unexport verifySource ensureFolder verifyFolder verifiedRecord
}
