# UTF-8, NUL-delimited loopback command server for Spectral Tcl/Tk.
# UNSAFE compatibility prototype: accepts arbitrary Tcl scripts.
# Source this module; no listener is started until startCmdServer is called.
# Prefer the typed SIP/1 protocol; modes cannot coexist normally.
if {![llength [info commands ::spectral_command_mode::acquire]]} {
    source [file join [file dirname [file normalize [info script]]] spectral_command_mode.tcl]
}
namespace eval ::spectral_cmd_server {
    variable listeners; array set listeners {}
    variable modeLeases; array set modeLeases {}
    variable clients; array set clients {}
    variable buffers; array set buffers {}
    variable busy; array set busy {}
    variable closing; array set closing {}
    variable timers; array set timers {}
    variable deadlines; array set deadlines {}
    variable maxBytes 1048576
}

# The optional flag is for explicit local headless development only.
# In a Tk interpreter, even that flag cannot bypass the native warning.
proc startCmdServer {port args} {
    if {![string is integer -strict $port] || $port < 1 || $port > 65535} {
        error "Port must be an integer from 1 to 65535."
    }
    if {$args ne {} && $args ne {-unsafe-local-prototype}} {
        error "Usage: startCmdServer port ?-unsafe-local-prototype?"
    }
    set port [expr {int($port)}]
    if {[::spectral_command_mode::current] eq "legacy"} {
        error "Stop the existing unsafe prototype or wait for its pending confirmation/active command."
    }
    # Reserve the mode before the native modal enters a nested event loop.
    set lease [::spectral_command_mode::acquire legacy]
    set opened 0
    try {
        if {[llength [info commands ::tk_messageBox]]} {
            set answer [::tk_messageBox -type yesno -icon warning -default no \
                -title {UNSAFE Spectral prototype} \
                -message "Start arbitrary Tcl evaluator on local port $port?" \
                -detail {Any local process can send unauthenticated arbitrary Tcl scripts. Prefer authenticated SIP/1. This development prototype expires after ten minutes; commands already running cannot be forcibly interrupted.}]
            if {$answer ne "yes"} {error {Unsafe prototype consent declined. Use authenticated SIP/1 instead.}}
            if {[llength [info commands ::winfo]] && ![::winfo exists .]} {
                error {Tk application closed during prototype confirmation.}
            }
        } elseif {$args ne {-unsafe-local-prototype}} {
            error {Unsafe prototype disabled. Explicit local developer opt-in required; prefer authenticated SIP/1.}
        }
        if {[array size ::spectral_cmd_server::listeners] ||
            [::spectral_command_mode::current] ne "legacy"} {
            error {Command mode changed during prototype confirmation.}
        }
        set ::spectral_cmd_server::listeners($port) [socket -server [list ::spectral_cmd_server::accept $port] -myaddr 127.0.0.1 $port]
        set opened 1
        set ::spectral_cmd_server::modeLeases($port) $lease
        set ::spectral_cmd_server::deadlines($port) [expr {[clock milliseconds]+600000}]
        set ::spectral_cmd_server::timers($port) [after 600000 [list ::spectral_cmd_server::expire $port $lease]]
    } on error {message options} {
        if {$opened} {
            catch {close $::spectral_cmd_server::listeners($port)}
            unset -nocomplain ::spectral_cmd_server::listeners($port) ::spectral_cmd_server::modeLeases($port) ::spectral_cmd_server::deadlines($port)
        }
        ::spectral_command_mode::release $lease legacy
        return -options $options $message
    }
    return $port
}

proc ::spectral_cmd_server::expire {port lease} {
    variable modeLeases
    if {[info exists modeLeases($port)] && $modeLeases($port) eq $lease} {
        stopCmdServer $port
    }
}

proc ::spectral_cmd_server::current {port} {
    variable deadlines; variable modeLeases
    if {![info exists deadlines($port)]} {return 0}
    if {[clock milliseconds] >= $deadlines($port)} {
        expire $port $modeLeases($port)
        return 0
    }
    return 1
}

proc stopCmdServer {port} {
    if {![string is integer -strict $port] || $port < 1 || $port > 65535} {
        error "Port must be an integer from 1 to 65535."
    }
    set port [expr {int($port)}]
    if {![info exists ::spectral_cmd_server::listeners($port)]} {
        error "No command server is listening on port $port."
    }
    after cancel $::spectral_cmd_server::timers($port)
    unset ::spectral_cmd_server::timers($port) ::spectral_cmd_server::deadlines($port)
    close $::spectral_cmd_server::listeners($port)
    unset ::spectral_cmd_server::listeners($port)
    foreach channel [array names ::spectral_cmd_server::clients] {
        if {$::spectral_cmd_server::clients($channel) == $port} {
            ::spectral_cmd_server::closeClient $channel
        }
    }
    ::spectral_command_mode::release $::spectral_cmd_server::modeLeases($port) legacy
    unset ::spectral_cmd_server::modeLeases($port)
    return $port
}

proc ::spectral_cmd_server::closeClient {channel} {
    variable clients; variable buffers; variable busy; variable closing
    catch {fileevent $channel readable {}}
    catch {fileevent $channel writable {}}
    catch {close $channel}
    unset -nocomplain clients($channel) buffers($channel) busy($channel) closing($channel)
}

proc ::spectral_cmd_server::accept {port channel address remotePort} {
    variable clients; variable buffers; variable busy
    if {![current $port]} {catch {close $channel}; return}
    fconfigure $channel -blocking 0 -translation binary -encoding binary -buffering none
    set clients($channel) $port
    set buffers($channel) ""
    set busy($channel) 0
    fileevent $channel readable [list ::spectral_cmd_server::readable $channel]
}

proc ::spectral_cmd_server::reply {channel prefix value} {
    # Reserve literal NUL exclusively for framing, including in evaluation results.
    set value [string map [list \x00 {\0}] $value]
    if {[catch {
        puts -nonewline $channel "[encoding convertto utf-8 "$prefix$value"]\x00"
        flush $channel
    }]} {
        closeClient $channel
        return
    }
    fileevent $channel writable [list ::spectral_cmd_server::writable $channel]
}

proc ::spectral_cmd_server::writable {channel} {
    if {[catch {flush $channel; set pending [chan pending output $channel]}]} {
        closeClient $channel
    } elseif {$pending == 0} {
        if {[info exists ::spectral_cmd_server::closing($channel)]} {
            closeClient $channel
        } else {fileevent $channel writable {}}
    }
}

proc ::spectral_cmd_server::readable {channel} {
    variable buffers; variable busy; variable maxBytes
    if {![info exists buffers($channel)] || $busy($channel)} return
    if {![current $::spectral_cmd_server::clients($channel)]} return
    if {[catch {set bytes [read $channel 65536]}]} {
        closeClient $channel
        return
    }
    append buffers($channel) $bytes
    set busy($channel) 1
    # Disable reentrant evaluation if a script calls update or vwait.
    fileevent $channel readable {}
    while {[info exists buffers($channel)]} {
        if {![current $::spectral_cmd_server::clients($channel)]} return
        set delimiter [string first \x00 $buffers($channel)]
        if {$delimiter < 0} {
            if {[string length $buffers($channel)] > $maxBytes} {
                reply $channel {Error: } {command exceeds 1 MiB}
                if {[info exists buffers($channel)]} {set ::spectral_cmd_server::closing($channel) 1}
            }
            break
        }
        set payload [string range $buffers($channel) 0 [expr {$delimiter - 1}]]
        set buffers($channel) [string range $buffers($channel) [expr {$delimiter + 1}] end]
        if {[string length $payload] > $maxBytes} {
            reply $channel {Error: } {command exceeds 1 MiB}
            if {[info exists buffers($channel)]} {set ::spectral_cmd_server::closing($channel) 1}
            break
        }
        if {[catch {set script [encoding convertfrom utf-8 $payload]} result]} {
            reply $channel {Error: } $result
        } elseif {[string trim $script] eq ""} {
            reply $channel {Error: } {empty command}
        } else {
            # Keep exclusion through execution even if this legacy
            # script stops its listener or enters a nested event loop.
            set evaluationLease [::spectral_command_mode::acquire legacy]
            try {
                set code [catch {uplevel #0 $script} result options]
            } finally {
                ::spectral_command_mode::release $evaluationLease legacy
            }
            if {$code == 2 && [dict get $options -code] == 0} {set code 0}
            if {[info exists buffers($channel)]} {
                reply $channel [expr {$code == 0 ? "Result: " : "Error: "}] $result
            }
        }
    }
    if {[info exists buffers($channel)]} {
        set busy($channel) 0
        if {[info exists ::spectral_cmd_server::closing($channel)]} return
        if {[eof $channel]} {closeClient $channel} else {
            fileevent $channel readable [list ::spectral_cmd_server::readable $channel]
        }
    }
}
