# Independent one-request-per-connection SIP/1 transport.
# Source defines class only; explicit trusted local startup is required.
if {![llength [info commands ::spectral_sip_session::Session]]} {
    source [file join [file dirname [file normalize [info script]]] spectral_sip_session.tcl]
}
if {![llength [info commands ::spectral_command_mode::acquire]]} {
    source [file join [file dirname [file normalize [info script]]] spectral_command_mode.tcl]
}
oo::class create ::spectral_sip_session::Loopback {
    variable session listener clients serial buffered active closed watcher timeout maxClients port modeLease
    constructor {localSession {options {}}} {
        set opts [dict create port 0 maxClients 8 timeoutMs 15000]
        dict for {k v} $options {
            if {![dict exists $opts $k]} {error {Unknown local listener option.}}
            dict set opts $k $v
        }
        foreach {var key min max} {port port 0 65535 maxClients maxClients 1 8 timeout timeoutMs 100 60000} {
            set v [dict get $opts $key]
            if {![string is integer -strict $v] || $v < $min || $v > $max} {error {Invalid local listener limit.}}
            set $var $v
        }
        set session $localSession
        if {[$session isRevoked]} {error {Local session revoked.}}
        set clients {}; set serial 0; set buffered 0; set active 0; set closed 0; set watcher {}
        set listener {};set modeLease {}
        if {[catch {set modeLease [::spectral_command_mode::acquire sip]} message options]} {
            set closed 1
            return -options $options $message
        }
        try {
            set listener [socket -server [list [self] accept] -myaddr 127.0.0.1 $port]
            set port [lindex [fconfigure $listener -sockname] end]
            set watcher [after 1000 [list [self] monitor]]
        } on error {message options} {
            # A bind rejection must not revoke the caller's session or
            # leak a mode reservation. If socket cleanup is uncertain,
            # retain exclusion conservatively.
            if {$listener ne {}} {catch {close $listener}}
            if {$listener eq {} || $listener ni [chan names]} {
                ::spectral_command_mode::release $modeLease sip
                set modeLease {}
            }
            set closed 1
            return -options $options $message
        }
    }
    method port {} {return $port}
    method monitor {} {
        set watcher {}
        if {$closed} return
        if {[catch {$session isRevoked} revoked] || $revoked} {my stop;return}
        set watcher [after 1000 [list [self] monitor]]
    }
    method accept {channel address remotePort} {
        if {$closed || $address ne "127.0.0.1" || [dict size $clients] >= $maxClients ||
            [catch {$session isRevoked} revoked] || $revoked} {catch {close $channel};return}
        if {[catch {fconfigure $channel -blocking 0 -translation binary -encoding binary -buffering none}]} {catch {close $channel};return}
        set lease [incr serial]
        set start [clock clicks -milliseconds]
        set timer [after $timeout [list [self] timeout $channel $lease]]
        dict set clients $channel [dict create lease $lease start $start timer $timer bytes {} charge 0]
        fileevent $channel readable [list [self] readable $channel $lease]
    }
    method present {channel lease} {
        expr {[dict exists $clients $channel] && [dict get $clients $channel lease] == $lease}
    }
    method alive {channel lease} {
        if {![my present $channel $lease]} {return 0}
        set age [expr {[clock clicks -milliseconds]-[dict get $clients $channel start]}]
        if {$age < 0 || $age >= $timeout} {my closeClient $channel $lease; return 0}
        return 1
    }
    method closeClient {channel lease} {
        if {![my present $channel $lease]} return
        set c [dict get $clients $channel]
        incr buffered -[dict get $c charge]
        dict unset clients $channel
        after cancel [dict get $c timer]
        catch {fileevent $channel readable {}}
        catch {fileevent $channel writable {}}
        catch {close $channel}
    }
    method timeout {channel lease} {my closeClient $channel $lease}
    method readable {channel lease} {
        if {![my alive $channel $lease]} return
        if {[catch {set chunk [read $channel 65536]}]} {my closeClient $channel $lease;return}
        set end [string first \x00 $chunk]
        set n [expr {$end < 0 ? [string length $chunk] : $end}]
        set c [dict get $clients $channel]
        # No pipelining: extra bytes in same read reject before dispatch.
        # One request per connection; subsequent arrivals cannot dispatch.
        if {$n+[dict get $c charge] > 1048576 || $buffered+$active+$n > 2097152 ||
            ($end >= 0 && $end != [string length $chunk]-1)} {
            my closeClient $channel $lease;return
        }
        dict append c bytes [string range $chunk 0 [expr {$n-1}]]
        dict incr c charge $n; incr buffered $n
        dict set clients $channel $c
        if {$end < 0} {
            if {[eof $channel]} {my closeClient $channel $lease}
            return
        }
        # Stop reads before dispatch; transfer reservation to active
        # so reentrant adapter event loops cannot exceed aggregate bound.
        fileevent $channel readable {}
        set frame [dict get $c bytes];set charge [dict get $c charge]
        incr buffered -$charge;incr active $charge
        dict set clients $channel bytes {};dict set clients $channel charge 0
        unset c chunk
        # A callback may stop the listener or enter a nested event
        # loop. Keep the SIP reservation throughout this dispatch.
        set dispatchLease [::spectral_command_mode::acquire sip]
        try {
            if {![my alive $channel $lease]} return
            set out [$session handle $frame]
            if {![my alive $channel $lease]} return
            if {[string length $out] > 65536 || [string first \x00 $out] >= 0} {my closeClient $channel $lease;return}
            puts -nonewline $channel "$out\x00"
            flush $channel
            if {[chan pending output $channel] == 0} {
                my closeClient $channel $lease
            } else {fileevent $channel writable [list [self] writable $channel $lease]}
        } on error {} {
            my closeClient $channel $lease
        } finally {
            ::spectral_command_mode::release $dispatchLease sip
            incr active -$charge
        }
    }
    method writable {channel lease} {
        if {![my alive $channel $lease]} return
        if {[catch {flush $channel; set pending [chan pending output $channel]}] || $pending == 0} {my closeClient $channel $lease}
    }
    method stop {} {
        if {![info exists closed] || $closed} return
        set closed 1
        if {$watcher ne ""} {after cancel $watcher;set watcher {}}
        catch {close $listener}
        catch {$session revoke}
        foreach channel [dict keys $clients] {
            my closeClient $channel [dict get $clients $channel lease]
        }
        if {$modeLease ne {} && $listener ni [chan names]} {
            ::spectral_command_mode::release $modeLease sip
            set modeLease {}
        }
    }
    destructor {my stop}
    unexport present alive closeClient
}
