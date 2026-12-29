#!/usr/bin/env tclsh
# Dedicated SIP/1 client. Never falls back to the legacy Tcl evaluator.
source [file join [file dirname [file normalize [info script]]] spectral_sip_protocol.tcl]
namespace eval ::spectral_sip_client {
    variable state {}
}
proc ::spectral_sip_client::fail {code message} {
    return -code error -errorcode [list SIPCLIENT $code] $message
}
proc ::spectral_sip_client::local {message} {fail 3 $message}
proc ::spectral_sip_client::uncertain {message} {fail 4 "$message; outcome unconfirmed."}
proc ::spectral_sip_client::val {tree key} {
    return [::spectral_sip::data [::spectral_sip::field $tree $key]]
}
proc ::spectral_sip_client::has {tree key} {
    return [dict exists [::spectral_sip::data $tree] $key]
}
proc ::spectral_sip_client::values {tree key} {
    set out {}
    foreach node [val $tree $key] {lappend out [::spectral_sip::data $node]}
    return $out
}
proc ::spectral_sip_client::unique {items} {
    return [expr {[llength $items] == [llength [lsort -unique -ascii $items]]}]
}
proc ::spectral_sip_client::validToken {token} {
    # 32 bytes in unpadded base64url: final sextet's low two bits zero.
    if {![regexp {\A[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]\Z} $token]} {return 0}
    if {[catch {set b [binary decode base64 -strict "[string map {- + _ /} $token]="]}]} {return 0}
    return [expr {[string length $b] == 32 &&
        [string trimright [string map {+ - / _} [binary encode base64 -maxlen 0 $b]] =] eq $token}]
}
proc ::spectral_sip_client::parseArgs {args} {
    # Called with one argv list via {*}; no arbitrary options or host.
    if {[llength $args] ni {3 5} || [lindex $args 1] ne "--json" || [lindex $args 2] eq "" ||
        ([llength $args] == 5 && [lindex $args 3] ne "--timeout-ms")} {
        local {Expected port --json <file|-> ?--timeout-ms N?.}
    }
    set port [lindex $args 0]
    if {![regexp {\A[1-9][0-9]{0,4}\Z} $port] || $port > 65535} {local {Invalid local port.}}
    set timeout 30000
    if {[llength $args] == 5} {
        set timeout [lindex $args 4]
        if {![regexp {\A[1-9][0-9]{0,4}\Z} $timeout] || $timeout < 100 || $timeout > 60000} {local {Invalid timeout: use 100 to 60000 ms.}}
    }
    return [list $port [lindex $args 2] $timeout]
}
proc ::spectral_sip_client::readTemplate {input} {
    set chan stdin
    set opened 0
    try {
        if {$input ne "-"} {
            # Tcl open interprets a leading | as a subprocess pipeline.
            # Normalize to an absolute local path first; never open raw argv.
            set absolute [file normalize $input]
            if {[file pathtype $absolute] ne "absolute" || ![file isfile $absolute] ||
                [file size $absolute] > 1048576} {local {Request must be a bounded regular local file.}}
            if {$::tcl_platform(platform) eq "unix"} {
                # A path replaced with a FIFO after the stat must not
                # block indefinitely in open/read. Local filesystem
                # replacement races are otherwise outside wire authority.
                set chan [open $absolute {RDONLY NONBLOCK}]
            } else {set chan [open $absolute rb]}
            set opened 1
        }
        fconfigure $chan -translation binary -encoding binary
        set bytes [read $chan 1048577]
        if {[string length $bytes] > 1048576 || ($opened && ![eof $chan])} {local {Incomplete or oversized request file.}}
        return $bytes
    } on error {msg opts} {
        # Never print OS paths or payload fragments in errors.
        local {Unable to read bounded request input.}
    } finally {
        if {$opened} {catch {close $chan}}
    }
}
proc ::spectral_sip_client::prepare {bytes token} {
    if {![validToken $token]} {local {A valid local SPECTRAL_SESSION_TOKEN is required.}}
    if {[catch {set template [::spectral_sip::readJson $bytes]}] ||
        [::spectral_sip::kind $template] ne "object" || [has $template token]} {
        local {Expected strict bounded JSON object without token field.}
    }
    if {[string first $token [::spectral_sip::canonical $template]] >= 0} {local {Do not include the session credential in request content.}}
    set root [::spectral_sip::data $template]
    dict set root token [list string $token]
    set wire [encoding convertto utf-8 [::spectral_sip::canonical [list object $root]]]
    if {[catch {set request [::spectral_sip::parseRequest $wire]}]} {local {Request does not match SIP/1 schema or wire limit.}}
    set op [val $request op]
    # The Tcl CLI intentionally exposes only the verified live subset.
    if {$op ni {hello insert save asset.begin asset.chunk asset.seal}} {local {Operation not supported by this Tcl SIP client.}}
    if {$op eq "insert"} {
        foreach item [val $request items] {
            set payload [::spectral_sip::field $item payload]
            set target [::spectral_sip::field $item target]
            set position [val $target kind]
            set kind [val $payload kind]
            if {$kind eq "media"} {
                set asset [::spectral_sip::field $payload asset]
                set mode [val $asset kind]
                set presentation [val $payload presentation]
                if {[has $payload filename] ||
                    !(($mode eq "inline" && (($presentation eq "image" && [val $asset mime] eq "image/png") ||
                                             ($presentation eq "audio" && [val $asset mime] eq "audio/wav"))) ||
                      ($mode eq "staged" && $presentation in {image audio}))} {
                    local {Only inline or staged PNG images or PCM WAV audio (no filename) are supported by this Tcl SIP client.}
                }
            }
            if {$kind ni {note svg styled-text media} ||
                $position ni {editor-edge source index} ||
                ($position eq "index" && [val $target space] ne "source")} {
                local {This Tcl SIP client supports native notes/static SVG/styled explanations/inline/staged PNG images/PCM WAV audio at source positions or editor edges only.}
            }
        }
    }
    return [list $request $wire]
}
proc ::spectral_sip_client::validateReply {bytes request} {
    if {[catch {set reply [::spectral_sip::readJson $bytes]; set valid [::spectral_sip::isResponse $reply]}] || !$valid} {
        uncertain {Invalid SIP/1 response}
    }
    if {[string first [val $request token] [::spectral_sip::canonical $reply]] >= 0} {
        uncertain {Response contained session credential}
    }
    foreach key {id op} {
        if {[::spectral_sip::field $reply $key] ne [::spectral_sip::field $request $key]} {
            uncertain {Uncorrelated SIP/1 response}
        }
    }
    if {![val $reply ok]} {return $reply}
    set result [::spectral_sip::field $reply result]
    set op [val $request op]
    if {[has $result doc] && $op ne "hello" && [val $result doc] ne [val $request doc]} {uncertain {Inconsistent document receipt}}
    switch -- $op {
        hello {
            foreach key {grants payloadKinds positionKinds indexSpaces} {
                if {![unique [values $result $key]]} {uncertain {Inconsistent capability receipt}}
            }
        }
        insert {
            set n [llength [val $request items]]
            set ids [values $result insertedIds]
            if {[val $result revision] eq [val $request baseRevision] ||
                [val $result applied] != $n || [val $result richItemsAdded] != $n ||
                [llength $ids] != $n || ![unique $ids] ||
                [val $result sourceChanged] || [val $result sourceBytesAdded] != 0} {
                uncertain {Inconsistent source-neutral insertion receipt}
            }
            foreach item [val $request items] {
                set payload [::spectral_sip::field $item payload]
                if {[has $payload id] && [val $payload id] ni $ids} {uncertain {Missing requested rich identity}}
            }
        }
        save {
            set source [val $result source]; set rich [val $result rich]
            if {[val $result revision] ne [val $request baseRevision] ||
                [val $result savedRevision] ne [val $result revision] ||
                $source ni {saved already-current} || $rich ni {saved already-current} ||
                [val $result status] ne [expr {$source eq "saved" || $rich eq "saved" ? "saved" : "already-saved"}]} {
                uncertain {Inconsistent current-name Save receipt}
            }
        }
        asset.begin {
            # Shape validator has already checked the opaque handle,
            # initial offset and expiry range.
            if {[val $result nextOffset] != 0} {uncertain {Inconsistent asset reservation}}
        }
        asset.chunk {
            set encoded [val $request base64]
            if {[catch {set decoded [binary decode base64 -strict $encoded]}] ||
                [binary encode base64 $decoded] ne $encoded ||
                [val $result handle] ne [val $request handle] ||
                [val $result nextOffset] != [val $request offset]+[string length $decoded]} {
                uncertain {Inconsistent asset chunk receipt}
            }
        }
        asset.seal {
            if {[val $result handle] ne [val $request handle]} {uncertain {Inconsistent asset seal receipt}}
        }
        default {uncertain {Unsupported response operation}}
    }
    return $reply
}
proc ::spectral_sip_client::finish {code message {reply {}}} {
    variable state
    if {[dict get $state done]} return
    dict set state code $code
    dict set state message $message
    dict set state reply $reply
    dict set state done 1
}
proc ::spectral_sip_client::transportFailure {message} {
    variable state
    if {[dict get $state sent]} {finish 4 "$message; outcome unconfirmed."} else {finish 3 "$message before sending."}
}
proc ::spectral_sip_client::writable {} {
    variable state
    if {[dict get $state done]} return
    set channel [dict get $state channel]
    if {[catch {
        set err [fconfigure $channel -error]
        if {$err ne ""} {error {connect failed}}
        if {![dict get $state sent]} {
            dict set state sent 1
            puts -nonewline $channel "[dict get $state wire]\x00"
        }
        flush $channel
        if {[chan pending output $channel] == 0} {fileevent $channel writable {}}
    }]} {transportFailure {Local SIP connection/write failed}}
}
proc ::spectral_sip_client::readable {} {
    variable state
    if {[dict get $state done]} return
    set channel [dict get $state channel]
    if {[catch {set chunk [read $channel 65536]}]} {transportFailure {Local SIP read failed}; return}
    set end [string first \x00 $chunk]
    set n [expr {$end < 0 ? [string length $chunk] : $end}]
    if {![dict get $state sent] && $n > 0} {finish 4 {Unexpected response before write; outcome unconfirmed.}; return}
    if {$n > 1048576-[string length [dict get $state buffer]] ||
        ($end >= 0 && $end != [string length $chunk]-1)} {
        finish 4 {Unexpected, oversized or multiple SIP/1 response frames; outcome unconfirmed.}; return
    }
    dict append state buffer [string range $chunk 0 [expr {$n-1}]]
    if {$end >= 0} {
        if {[catch {set reply [validateReply [dict get $state buffer] [dict get $state request]]} msg opts]} {
            if {[dict get $opts -errorcode] eq {SIPCLIENT 4}} {finish 4 $msg} else {finish 4 {Invalid SIP/1 response; outcome unconfirmed.}}
        } else {finish [expr {[val $reply ok] ? 0 : 2}] {} $reply}
    } elseif {[eof $channel]} {transportFailure {Listener closed without complete reply}}
}
proc ::spectral_sip_client::send {port request wire timeout} {
    variable state
    # One synchronous client transaction per process, no retries.
    set state [dict create done 0 sent 0 request $request wire $wire buffer {}]
    if {[catch {set channel [socket -async 127.0.0.1 $port]}]} {local {Cannot open local SIP connection.}}
    set timer {}
    try {
        dict set state channel $channel
        fconfigure $channel -blocking 0 -translation binary -encoding binary -buffering none
        set timer [after $timeout [list ::spectral_sip_client::transportFailure {SIP/1 transport deadline exceeded}]]
        fileevent $channel writable [list ::spectral_sip_client::writable]
        fileevent $channel readable [list ::spectral_sip_client::readable]
        while {![dict get $state done]} {vwait ::spectral_sip_client::state}
        set code [dict get $state code]
        if {$code ni {0 2}} {fail $code [dict get $state message]}
        return [list $code [dict get $state reply]]
    } on error {msg opts} {
        if {[lindex [dict get $opts -errorcode] 0] eq "SIPCLIENT"} {return -options $opts $msg}
        if {[dict get $state sent]} {uncertain {Local transport failure}}
        local {Local transport failure before sending.}
    } finally {
        if {$timer ne ""} {after cancel $timer}
        catch {fileevent $channel readable {}}
        catch {fileevent $channel writable {}}
        catch {close $channel}
        set state {}
    }
}
proc ::spectral_sip_client::main {argv} {
    if {[llength $argv] == 1 && [lindex $argv 0] in {--help -h}} {
        puts {Usage: tclsh sip_client.tcl <port> --json <file|-> ?--timeout-ms N?
Set SPECTRAL_SESSION_TOKEN in protected local environment.
Supports hello, native notes/static SVG insertion, current-name Save.
Exit 0 success, 2 correlated protocol error, 3 before send, 4 uncertain.}
        return 0
    }
    set received 0
    try {
        lassign [parseArgs {*}$argv] port input timeout
        if {![info exists ::env(SPECTRAL_SESSION_TOKEN)] || ![validToken $::env(SPECTRAL_SESSION_TOKEN)]} {
            local {A valid local SPECTRAL_SESSION_TOKEN is required.}
        }
        lassign [prepare [readTemplate $input] $::env(SPECTRAL_SESSION_TOKEN)] request wire
        lassign [send $port $request $wire $timeout] code reply
        set received 1
        fconfigure stdout -encoding binary -translation binary
        puts -nonewline stdout "[encoding convertto utf-8 [::spectral_sip::canonical $reply]]\n"
        flush stdout
        return $code
    } on error {msg opts} {
        if {[dict get $opts -errorcode] in {{SIPCLIENT 3} {SIPCLIENT 4}}} {
            set code [lindex [dict get $opts -errorcode] 1]
        } elseif {$received} {
            set code 4; set msg {Could not deliver SIP/1 receipt locally; outcome unconfirmed.}
        } else {set code 3; set msg {Local SIP client failed.}}
        catch {puts stderr $msg; flush stderr}
        return $code
    }
}
if {[file normalize [info script]] eq [file normalize $::argv0]} {
    exit [::spectral_sip_client::main $::argv]
}
