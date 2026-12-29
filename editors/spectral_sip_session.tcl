# SIP/1 authenticated note-only session core. Source defines local
# procedures/classes, no sockets, editor actions or remote evaluation.
source [file join [file dirname [file normalize [info script]]] spectral_sip_protocol.tcl]
namespace eval ::spectral_sip_session {
    variable entropyPath [file join [file dirname [file normalize [info script]]] sip_local_entropy.cjs]
}
proc ::spectral_sip_session::entropy {} {
    variable entropyPath
    # Trusted installed Node and fixed adjacent helper only. No received
    # bytes participate in executable, path, argument or environment.
    set node [auto_execok node]
    if {![llength $node]} {error {Local cryptographic entropy helper unavailable.}}
    if {[catch {set result [exec -- {*}$node $entropyPath]}]} {error {Local cryptographic entropy helper failed.}}
    if {![regexp {\A([A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]) ([0-9a-f]{32})\Z} $result -> token doc]} {
        error {Invalid local entropy result.}
    }
    return [list $token $doc]
}
proc ::spectral_sip_session::opaque {s} {
    regexp {\A[A-Za-z0-9_-]{1,128}\Z} $s
}
proc ::spectral_sip_session::equalToken {expected given} {
    # Shape parser has already restricted input to 43 ASCII characters.
    # No prefix/first-difference exit; Tcl is not a formally constant-
    # time runtime, but this does a fixed 43-byte XOR comparison.
    if {[string length $expected] != 43 || [string length $given] != 43} {return 0}
    binary scan $expected cu* a
    binary scan $given cu* b
    set diff 0
    for {set i 0} {$i < 43} {incr i} {
        set diff [expr {$diff | ([lindex $a $i] ^ [lindex $b $i])}]
    }
    return [expr {$diff == 0}]
}
proc ::spectral_sip_session::s {x} {list string $x}
proc ::spectral_sip_session::i {x} {list integer $x}
proc ::spectral_sip_session::b {x} {list boolean $x}
proc ::spectral_sip_session::n {} {list null {}}
proc ::spectral_sip_session::o {args} {list object $args}
proc ::spectral_sip_session::a {items} {
    set out {}
    foreach it $items {lappend out [s $it]}
    list array $out
}
proc ::spectral_sip_session::val {tree key} {
    ::spectral_sip::data [::spectral_sip::field $tree $key]
}
proc ::spectral_sip_session::has {tree key} {
    dict exists [::spectral_sip::data $tree] $key
}
proc ::spectral_sip_session::errorTree {id op code message {retry 0} {current {}}} {
    set e [o code [s $code] message [s $message] retryable [b $retry]]
    if {$current ne ""} {set d [::spectral_sip::data $e]; dict set d currentRevision [s $current]; set e [list object $d]}
    return [o v [i 1] id $id op $op ok [b 0] error $e]
}
proc ::spectral_sip_session::success {request result} {
    o v [i 1] id [::spectral_sip::field $request id] op [::spectral_sip::field $request op] ok [b 1] result $result
}
proc ::spectral_sip_session::wire {tree} {
    if {![::spectral_sip::isResponse $tree]} {error {Invalid local response schema.}}
    return [encoding convertto utf-8 [::spectral_sip::canonical $tree]]
}
proc ::spectral_sip_session::now {} {clock clicks -milliseconds}

oo::class create ::spectral_sip_session::Session {
    variable getPrefix insertPrefix nowPrefix token doc identity name boundHash
    variable positionKinds indexSpaces created last lastClock bucket attempts idle lifetime maxRequests maxBytes
    variable revoked busy ledger ledgerBytes
    constructor {getState insertNotes {options {}}} {
        # Only trusted local startup code supplies these fixed prefixes.
        # Remote fields never select a procedure, path or command prefix.
        if {![llength $getState] || ![llength $insertNotes]} {error {Local transactional adapter required.}}
        set getPrefix $getState; set insertPrefix $insertNotes
        set defaults [dict create positionKinds {editor-edge} nowPrefix ::spectral_sip_session::now idleMs 600000 lifetimeMs 3600000 maxRequests 512 maxLedgerBytes 8388608]
        dict for {key value} $options {
            if {![dict exists $defaults $key]} {error {Unknown local session option.}}
            dict set defaults $key $value
        }
        set positionKinds [dict get $defaults positionKinds]; set indexSpaces {}
        if {![llength $positionKinds] || [llength [lsort -unique $positionKinds]] != [llength $positionKinds]} {error {Invalid local position grant.}}
        foreach it $positionKinds {if {$it ni {editor-edge index source}} {error {Unsupported local position grant.}}}
        if {"index" in $positionKinds} {set indexSpaces {source}}
        set nowPrefix [dict get $defaults nowPrefix]
        if {![llength $nowPrefix]} {error {Invalid local clock.}}
        foreach {var key min max} {idle idleMs 1 600000 lifetime lifetimeMs 1 3600000 maxRequests maxRequests 1 512 maxBytes maxLedgerBytes 65536 8388608} {
            set value [dict get $defaults $key]
            if {![string is integer -strict $value] || $value < $min || $value > $max} {error {Invalid local session limit.}}
            set $var $value
        }
        ::spectral_sip::loadSchema
        lassign [::spectral_sip_session::entropy] token doc
        set created [{*}$nowPrefix]
        if {![string is wideinteger -strict $created]} {error {Invalid local clock reading.}}
        set last $created; set lastClock $created; set bucket $created; set attempts 0
        set revoked 0; set busy 0; set ledger {}; set ledgerBytes 0
        set first [my readState]
        set identity [dict get $first documentIdentity]; set name [dict get $first name]; set boundHash [dict get $first sourceHash]
    }
    method credentials {} {
        # Trusted local caller (future opt-in modal), never a wire op.
        return [dict create token $token doc $doc]
    }
    method revoke {} {
        set revoked 1; set ledger {}; set ledgerBytes 0
    }
    method tick {} {
        set t [{*}$nowPrefix]
        if {![string is wideinteger -strict $t] || $t < $lastClock} {my revoke; return $lastClock}
        set lastClock $t
        if {$t-$created >= $lifetime || $t-$last >= $idle} {my revoke}
        return $t
    }
    method isRevoked {} {
        if {[catch {my tick}]} {my revoke}
        return $revoked
    }
    method readState {} {
        set st [{*}$getPrefix]
        if {[lsort [dict keys $st]] ne {documentIdentity name revision sourceHash} ||
            ![::spectral_sip_session::opaque [dict get $st documentIdentity]] ||
            ![::spectral_sip_session::opaque [dict get $st revision]] ||
            ![regexp {\A[0-9a-f]{64}\Z} [dict get $st sourceHash]]} {error {Invalid local adapter state.}}
        set nm [dict get $st name]
        if {[::spectral_sip::scalarLength $nm] < 1 || [::spectral_sip::scalarLength $nm] > 255 ||
            [regexp {[\\/\x00-\x1f\x7f]} $nm]} {error {Invalid named local document.}}
        # Local data must also survive strict UTF-8 round trip.
        set nmBytes [encoding convertto utf-8 [::spectral_sip::quoteJson $nm]]
        if {[::spectral_sip::data [::spectral_sip::readJson $nmBytes]] ne $nm} {error {Invalid local document scalar.}}
        return $st
    }
    method bound {st} {
        expr {[dict get $st documentIdentity] eq $identity && [dict get $st name] eq $name &&
            [dict get $st sourceHash] eq $boundHash}
    }
    method safeWire {answer} {
        if {[string first $token [::spectral_sip::canonical $answer]] >= 0} {error {Local response contained credential.}}
        set raw [::spectral_sip_session::wire $answer]
        if {[string length $raw] > 65536} {error {Local response exceeds reserved limit.}}
        return $raw
    }
    method err {id op code message {retry 0} {revision {}}} {
        my safeWire [::spectral_sip_session::errorTree $id $op $code $message $retry $revision]
    }
    method errorReply {request code message {retry 0} {current {}}} {
        ::spectral_sip_session::errorTree [::spectral_sip::field $request id] [::spectral_sip::field $request op] $code $message $retry $current
    }
    method handle {bytes} {
        # Returns one strict binary JSON response, without delimiter.
        # All unexpected local errors fail closed; no received error
        # message is echoed and no interpreter fallback.
        set nil [::spectral_sip_session::n]
        if {[catch {set t [my tick]}]} {my revoke; return [my err $nil $nil INTERNAL {Local session clock failed.}]}
        if {$t-$bucket >= 1000} {set bucket $t; set attempts 0}
        incr attempts
        if {$attempts > 64} {return [my err $nil $nil BUSY {Session request rate exceeded.} 1]}
        if {[catch {set request [::spectral_sip::parseRequest $bytes]} msg opts]} {
            set ec [dict get $opts -errorcode]
            set code INTERNAL
            if {[llength $ec] == 2 && [lindex $ec 0] eq "SIP" && [lindex $ec 1] in {BAD_JSON BAD_VERSION BAD_REQUEST LIMIT}} {
                set code [lindex $ec 1]
            }
            return [my err $nil $nil $code {Invalid or unsupported SIP request.}]
        }
        if {![::spectral_sip_session::equalToken $token [::spectral_sip_session::val $request token]]} {
            return [my err $nil $nil UNAUTHORIZED {Invalid session credential.}]
        }
        set root [::spectral_sip::data $request]; dict unset root token
        set keyText [::spectral_sip::canonical [list object $root]]
        if {[string first $token $keyText] >= 0} {return [my err $nil $nil BAD_REQUEST {Credential must appear only in token field.}]}
        set idNode [::spectral_sip::field $request id]; set opNode [::spectral_sip::field $request op]
        set id [::spectral_sip::data $idNode]
        if {$revoked} {return [my err $idNode $opNode SESSION_EXPIRED {Session is no longer active.}]}
        if {$busy} {return [my err $idNode $opNode BUSY {A document operation is in progress.} 1]}
        set last $t; set busy 1
        try {
            # Refresh before any replay: ensure still bound, even cached
            # result cannot be returned for a replaced document/source.
            set before [my readState]
            my tick
            if {$revoked || ![my bound $before]} {my revoke; return [my err $idNode $opNode SESSION_EXPIRED {Bound document changed or session expired.}]}
            if {[dict exists $ledger $id]} {
                lassign [dict get $ledger $id] prior reply
                if {$keyText eq $prior} {return $reply}
                return [my err $idNode $opNode ID_CONFLICT {Request ID already used.}]
            }
            set cost [string length [encoding convertto utf-8 $keyText]]
            # Reserve full maximum response before any adapter mutation.
            if {[dict size $ledger] >= $maxRequests || $cost+65536+$ledgerBytes > $maxBytes} {
                my revoke; return [my err $idNode $opNode SESSION_EXPIRED {Request ledger limit reached; open a fresh local session.}]
            }
            set answer [my dispatch $request $before]
            set reply [my safeWire $answer]
            if {!$revoked} {
                dict set ledger $id [list $keyText $reply]
                incr ledgerBytes [expr {$cost+[string length $reply]}]
            }
            return $reply
        } on error {msg opts} {
            my revoke
            return [my err $idNode $opNode STATE_UNCERTAIN {Operation could not be verified; inspect document before restarting.}]
        } finally {set busy 0}
    }
    method dispatch {request before} {
        set op [::spectral_sip_session::val $request op]
        set rev [dict get $before revision]
        if {$op eq "hello"} {
            return [::spectral_sip_session::success $request [::spectral_sip_session::o \
                doc [::spectral_sip_session::s $doc] revision [::spectral_sip_session::s $rev] name [::spectral_sip_session::s $name] \
                grants [::spectral_sip_session::a {rich.insert}] payloadKinds [::spectral_sip_session::a {note}] \
                positionKinds [::spectral_sip_session::a $positionKinds] indexSpaces [::spectral_sip_session::a $indexSpaces] \
                limits [::spectral_sip_session::o frameBytes [::spectral_sip_session::i 1048576] assetBytes [::spectral_sip_session::i 0] sessionAssetBytes [::spectral_sip_session::i 0]]]]
        }
        if {[::spectral_sip_session::val $request doc] ne $doc} {return [my errorReply $request UNKNOWN_DOC {Session is bound to another document.}]}
        if {$op ne "insert"} {return [my errorReply $request FORBIDDEN {Operation is not implemented or granted.}]}
        if {[::spectral_sip_session::val $request baseRevision] ne $rev} {return [my errorReply $request STALE_REVISION {Document changed; obtain a fresh revision.} 0 $rev]}
        set items [::spectral_sip_session::val $request items]; set requested {}
        foreach item $items {
            set p [::spectral_sip::field $item payload]; set target [::spectral_sip::field $item target]
            if {[::spectral_sip_session::val $p kind] ne "note"} {return [my errorReply $request UNSUPPORTED_CONTENT {Only native notes are enabled.}]}
            if {[::spectral_sip_session::has $p label] && [::spectral_sip_session::val $p label] ne "N"} {return [my errorReply $request UNSUPPORTED_CONTENT {Only the native note label N is enabled.}]}
            set k [::spectral_sip_session::val $target kind]
            if {$k ni $positionKinds || ($k eq "index" && [::spectral_sip_session::val $target space] ni $indexSpaces)} {
                return [my errorReply $request BAD_TARGET {Position kind or index space not supported.}]
            }
            if {[::spectral_sip_session::has $p id]} {
                set rid [::spectral_sip_session::val $p id]
                if {$rid in $requested} {return [my errorReply $request BAD_REQUEST {Duplicate requested note ID.}]}
                lappend requested $rid
            }
        }
        # Local adapter receives verified revision plus typed item list;
        # no token or arbitrary callable name. It must atomically apply
        # or return an explicitly unchanged rejection.
        my tick
        if {$revoked} {return [my errorReply $request SESSION_EXPIRED {Session expired before dispatch.}]}
        set receipt [{*}$insertPrefix $rev $items]
        set after [my readState]
        my tick
        if {$revoked || ![my bound $after]} {error {State changed during transaction.}}
        set next [dict get $after revision]
        if {[dict exists $receipt rejected]} {
            if {[dict size $receipt] != 1 || $next ne $rev || [dict get $receipt rejected] ni {BAD_TARGET UNMAPPABLE_TARGET SOURCE_CONFLICT UNSUPPORTED_CONTENT UNSAFE_CONTENT LIMIT}} {error {Unproven rejection.}}
            return [my errorReply $request [dict get $receipt rejected] {Local adapter refused unchanged insertion.}]
        }
        if {[lsort [dict keys $receipt]] ne {insertedIds revision} || $next eq $rev || [dict get $receipt revision] ne $next} {error {Invalid transaction receipt.}}
        set ids [dict get $receipt insertedIds]
        if {[llength $ids] != [llength $items] || [llength [lsort -unique $ids]] != [llength $items]} {error {Invalid inserted identities.}}
        foreach rid $requested {if {$rid ni $ids} {error {Missing requested identity.}}}
        # Reply schema validates ID grammar and count bounds.
        return [::spectral_sip_session::success $request [::spectral_sip_session::o \
            doc [::spectral_sip_session::s $doc] revision [::spectral_sip_session::s $next] \
            applied [::spectral_sip_session::i [llength $items]] sourceBytesAdded [::spectral_sip_session::i 0] \
            richItemsAdded [::spectral_sip_session::i [llength $items]] insertedIds [::spectral_sip_session::a $ids] \
            saveRequested [::spectral_sip_session::b 0] sourceChanged [::spectral_sip_session::b 0]]]
    }
    # Only handle, credentials, isRevoked, revoke intended as local API.
    unexport tick readState bound safeWire err errorReply dispatch
}
