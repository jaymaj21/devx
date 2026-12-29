# Candidate trusted local editor adapter for authenticated SIP/1
# Session callbacks. No listener, UI grant, remote Save or eval.
# A native opt-in caller must bind fixed real hooks to one widget.
if {![llength [info commands ::spectral_sip_session::Session]]} {
    source [file join [file dirname [info script]] spectral_sip_session.tcl]
}
if {![llength [info commands ::spectral_tk_transaction::execute]]} {
    source [file join [file dirname [info script]] spectral_sip_tk_transaction.tcl]
}
if {![llength [info commands ::spectral_tk_protected::Lease]]} {
    source [file join [file dirname [info script]] spectral_sip_tk_protected_state.tcl]
}
namespace eval ::spectral_tk_adapter {}
proc ::spectral_tk_adapter::fail {message} {
    return -code error -errorcode {SIPTK ADAPTER_UNCERTAIN} $message
}
oo::class create ::spectral_tk_adapter::Adapter {
    variable widget path lease place owns remove dirty subfolder
    variable identity name serial revision evidence snapshot ids busy revoked undoCandidate
    constructor {trustedWidget trustedPath trustedMapVars trustedPathGetter trustedPlace trustedOwns trustedRemove trustedDirty {trustedSubfolder .spectral} {trustedAtomInspect ::spectral_tk_protected::nativeAtom} {trustedChildren ::spectral_tk_protected::ctextChildren}} {
        set lease {};set busy 0;set revoked 0;set ids {};set serial 0;set undoCandidate {}
        foreach prefix [list $trustedPathGetter $trustedPlace $trustedOwns $trustedRemove $trustedDirty] {
            if {![llength $prefix]} {::spectral_tk_adapter::fail {Trusted local editor callbacks required.}}
        }
        set widget $trustedWidget;set path [file normalize $trustedPath]
        set place $trustedPlace;set owns $trustedOwns;set remove $trustedRemove;set dirty $trustedDirty
        set subfolder [::spectral_tk_sidecar::validateSubfolder $trustedSubfolder]
        set name [file tail $path]
        # Local opaque identity only; never disclose absolute path,
        # source content, rich evidence or raw filesystem identifiers.
        lassign [::spectral_sip_session::entropy] unused opaque
        set identity "tk-$opaque"
        set evidence {};set snapshot {};set revision {}
        set lease [::spectral_tk_protected::Lease new $widget $path $trustedMapVars $trustedPathGetter $trustedAtomInspect $trustedChildren]
        my refresh
    }
    destructor {if {[info exists lease] && $lease ne {}} {catch {$lease destroy}}}
    method revoke {} {set revoked 1;set undoCandidate {}}
    method isRevoked {} {return $revoked}
    method refresh {} {
        if {$revoked} {::spectral_tk_adapter::fail {Local note adapter revoked.}}
        # Full evidence sandwiches the independent exact anchor
        # snapshot. No event processing is permitted in trusted hooks.
        set before [$lease inspect {}]
        set candidate [::spectral_tk_anchor::capture $widget $path]
        set source [lindex $before 2]
        if {[dict get $source path] ne [dict get $candidate path] ||
            [dict get $source bytes] ne [dict get $candidate bytes] ||
            [dict get $source logical] ne [dict get $candidate text] ||
            [dict get $source identity] ne [dict get $candidate identity] ||
            [$lease inspect {}] ne $before} {::spectral_tk_adapter::fail {Exact editor binding changed during read.}}
        ::spectral_tk_anchor::verifyCurrent $widget $candidate
        # Monotone revision changes only on an observed actual change
        # in complete evidence (including tag/mark/media/attachment
        # state). A later return to old bytes gets a new revision.
        if {$revision eq {} || $before ne $evidence || $candidate ne $snapshot} {
            set revision "r-[incr serial]"
            set evidence $before;set snapshot $candidate
        }
        return [dict create documentIdentity $identity name $name revision $revision sourceHash [dict get $snapshot hash]]
    }
    method getState {} {
        if {$busy} {::spectral_tk_adapter::fail {Local note transaction in progress.}}
        if {[catch {my refresh} result opts]} {my revoke;return -options $opts $result}
        return $result
    }
    method verifyReceipt {nonce items receipt} {
        # Independent post-commit verification against complete
        # native evidence, not merely trusting the transaction's
        # returned IDs or successful prior stage read. A local file
        # edit between stage commit and the final read must be noticed.
        set records [dict get $receipt localRecords]
        set inserted [dict get $receipt insertedIds]
        if {[llength $records]!=[llength $items] || [lmap r $records {dict get $r id}] ne $inserted} {
            ::spectral_tk_adapter::fail {Local note records do not match inserted identities.}
        }
        set retained {}
        foreach atom [lindex $evidence 7] {
            lassign $atom at kind atomName attachment rendered
            if {[dict exists $retained $atomName]} {::spectral_tk_adapter::fail {Duplicate retained native element.}}
            dict set retained $atomName [list $kind $attachment]
        }
        set ordinal 0
        foreach item $items record $records {
            incr ordinal
            set expectedName "${widget}.sip_${nonce}_$ordinal"
            set expectedPath [file join [file dirname $path] $subfolder [format "sip-%s-%04d.txt" $nonce $ordinal]]
            set literal [encoding convertto utf-8 [::spectral_sip_session::val [::spectral_sip::field $item payload] text]]
            if {![dict exists $retained $expectedName] || [dict get $record path] ne $expectedPath} {
                ::spectral_tk_adapter::fail {Inserted native note or its local path was not proven.}
            }
            lassign [dict get $retained $expectedName] kind attachment
            if {$kind ne "window" || [dict get $attachment path] ne $expectedPath ||
                [dict get $attachment bytes] ne $literal} {
                ::spectral_tk_adapter::fail {Inserted note payload changed before the final receipt.}
            }
        }
    }
    method insert {expectedRevision items} {
        if {$busy || $revoked} {::spectral_tk_adapter::fail {Local note adapter unavailable.}}
        set busy 1
        try {
            my refresh
            if {$revision ne $expectedRevision} {::spectral_tk_adapter::fail {Local revision changed before staging.}}
            set priorEvidence $evidence;set priorSnapshot $snapshot
            # Session already validated the typed payload/target; this
            # duplicate guard also protects against reuse within this
            # local session across distinct requests, including after
            # local deletion. IDs do not persist across editor opens.
            set requested $ids;set byteCount 0
            # The wire schema also serves larger web batches. The
            # native protected proof has an intentionally narrower
            # capacity; reject before files/widgets can be created.
            if {[llength $items]<1 || [llength $items]>64} {return [dict create rejected LIMIT]}
            foreach item $items {
                set payload [::spectral_sip::field $item payload]
                incr byteCount [string length [encoding convertto utf-8 [::spectral_sip_session::val $payload text]]]
                if {[::spectral_sip_session::has $payload id]} {
                    set id [::spectral_sip_session::val $payload id]
                    if {$id in $requested} {return [dict create rejected UNSAFE_CONTENT]}
                    lappend requested $id
                }
            }
            if {![::spectral_tk_protected::canFitNotes $priorEvidence [llength $items] $byteCount]} {
                return [dict create rejected LIMIT]
            }
            # Reserve conservative metadata headroom; every insertion
            # can split a text run and split tag transitions. Don't
            # start a batch at the edge of the native dump limits.
            set count [llength $items]
            set tagCount [llength [$widget tag names]]
            set fullDump [$widget dump -all 1.0 [$widget index end]]
            if {[llength $fullDump]+$count*(9+6*$tagCount)>150000 ||
                [string length [lindex $priorEvidence 5]]+$count*$tagCount*64>4194304 ||
                [string length [lindex $priorEvidence 6]]+$count*(4*[string length $path]+4*[string length $widget]+512)>4194304} {
                return [dict create rejected LIMIT]
            }
            # A nonce is generated entirely locally, independently
            # of document ID, request ID, credential and payload.
            lassign [::spectral_sip_session::entropy] unused nonce
            if {[catch {
                ::spectral_tk_transaction::execute $widget $priorSnapshot $items $nonce $ids $priorEvidence [list $lease inspect] $place $owns $remove $subfolder
            } receipt opts]} {
                set ec [dict get $opts -errorcode]
                # A known clean refusal is not enough alone: verify
                # exact old protected evidence AND anchor snapshot
                # after all rollback. Uncertain recovery is never
                # converted to a successful or unchanged reply.
                if {$ec in {{SIPTK UNMAPPABLE_TARGET} {SIPTK SIDECAR_REFUSED} {SIPTK TRANSACTION_REFUSED}}} {
                    my refresh
                    if {$revision eq $expectedRevision && $priorEvidence eq $evidence && $priorSnapshot eq $snapshot} {
                        set reason [expr {$ec eq {SIPTK UNMAPPABLE_TARGET} ? "UNMAPPABLE_TARGET" : "UNSAFE_CONTENT"}]
                        return [dict create rejected $reason]
                    }
                }
                ::spectral_tk_adapter::fail {Local insertion or rollback could not be verified.}
            }
            set inserted [dict get $receipt insertedIds]
            if {[llength $inserted]!=[llength $items] || [llength [lsort -unique $inserted]]!=[llength $items]} {
                ::spectral_tk_adapter::fail {Local note receipt was incomplete.}
            }
            foreach id $inserted {
                if {$id in $ids} {::spectral_tk_adapter::fail {Local note receipt reused an identity.}}
            }
            # Full post-transaction proof includes every newly
            # committed atom as an ordinary retained atom. The
            # independent snapshot must retain exact compiler source.
            my refresh
            if {$revision eq $expectedRevision ||
                [dict get $snapshot bytes] ne [dict get $priorSnapshot bytes] ||
                [dict get $snapshot text] ne [dict get $priorSnapshot text]} {
                ::spectral_tk_adapter::fail {Inserted note state or source was not verified.}
            }
            my verifyReceipt $nonce $items $receipt
            set newEvidence $evidence;set newSnapshot $snapshot;set newRevision $revision
            # Only a fixed trusted local hook may mark dirty; it must
            # confirm the flag. A failure after insertion is uncertain,
            # not a rollback of committed sidecars or a success reply.
            if {[{*}$dirty] ne "1"} {::spectral_tk_adapter::fail {Local dirty-state marking not verified.}}
            my refresh
            if {$revision ne $newRevision || $evidence ne $newEvidence || $snapshot ne $newSnapshot} {
                ::spectral_tk_adapter::fail {Local editor changed while marking the rich draft dirty.}
            }
            lappend ids {*}$inserted
            # One latest committed batch only. These are bounded trusted
            # local values, never returned from the wire-facing callback.
            set undoCandidate [dict merge [dict get $receipt localUndo] [dict create priorEvidence $priorEvidence priorSnapshot $priorSnapshot \
                committedEvidence $newEvidence committedSnapshot $newSnapshot committedRevision $newRevision]]
            return [dict create revision $revision insertedIds $inserted]
        } on error {msg opts} {
            my revoke
            return -options $opts $msg
        } finally {set busy 0}
    }
    method undoLastNotes {} {
        # Trusted local editor action only: Session has no undo op and
        # exposes only the two explicitly bound callbacks. No native
        # text-widget undo or other editor command is invoked here.
        if {$busy || $revoked} {return [dict create status unavailable]}
        if {$undoCandidate eq {}} {return [dict create status none]}
        set busy 1
        try {
            my refresh
            set u $undoCandidate
            # A changed or even observed-then-restored revision, local
            # Save, source or rich mutation is not approval to remove
            # widgets. This is not a history search.
            if {$revision ne [dict get $u committedRevision] || $evidence ne [dict get $u committedEvidence] ||
                $snapshot ne [dict get $u committedSnapshot]} {
                set undoCandidate {}
                return [dict create status stale]
            }
            set priorEvidence [dict get $u priorEvidence]
            set priorSnapshot [dict get $u priorSnapshot]
            set plan [dict get $u plan];set applied [dict get $u applied]
            set count [llength $applied]
            if {$count<1 || $count>64} {::spectral_tk_adapter::fail {Local undo receipt unavailable.}}
            # Preflight exact prior protected state while excluding just
            # this batch, current placement and all owned windows before
            # any removal. No path or range from a remote caller.
            ::spectral_tk_transaction::prove $widget $priorSnapshot [list $lease inspect] $priorEvidence $owns $plan $applied
            set undoCandidate {}
            foreach rec [lreverse $applied] {
                if {![{*}$owns $rec]} {::spectral_tk_adapter::fail {Local undo ownership no longer proven.}}
                # The committed sidecar may have been referenced or
                # copied elsewhere. Never unlink it even on full undo.
                {*}$remove $rec
                set applied [lrange $applied 0 end-1]
                ::spectral_tk_transaction::prove $widget $priorSnapshot [list $lease inspect] $priorEvidence $owns $plan $applied
            }
            my refresh
            if {$revision eq [dict get $u committedRevision] || $evidence ne $priorEvidence || $snapshot ne $priorSnapshot} {
                ::spectral_tk_adapter::fail {Local note undo could not prove exact prior rich state.}
            }
            set undoneRevision $revision
            if {[{*}$dirty] ne "1"} {::spectral_tk_adapter::fail {Local undo dirty-state marking not verified.}}
            my refresh
            if {$revision ne $undoneRevision || $evidence ne $priorEvidence || $snapshot ne $priorSnapshot} {
                ::spectral_tk_adapter::fail {Local editor changed while marking the undone draft dirty.}
            }
            # The logical note IDs stay consumed, and exact historical
            # request replay is still a historical receipt, not reinsertion.
            return [dict create status undone revision $undoneRevision undone $count retainedSidecars $count]
        } on error {} {
            # Do not speculate about partial removal, recreate widgets,
            # or delete any sidecars. A fresh locally verified binding
            # is required before issuing any more operations.
            my revoke
            ::spectral_tk_adapter::fail {Local note undo not proven; inspect the local draft and retained sidecars.}
        } finally {set busy 0}
    }
    unexport refresh verifyReceipt
}
