# Same-interpreter transport exclusion. Local lifecycle only; never
# expose these commands through SIP. Sourcing does not start a server.
namespace eval ::spectral_command_mode {
    variable leases;variable serial
    if {![info exists leases]} {set leases {}}
    if {![info exists serial]} {set serial 0}
}
proc ::spectral_command_mode::current {} {
    variable leases
    if {![dict size $leases]} {return none}
    return [lindex [dict values $leases] 0]
}
proc ::spectral_command_mode::acquire {mode} {
    variable leases;variable serial
    if {$mode ni {legacy sip}} {error {Unknown local command transport mode.}}
    set active [current]
    if {$active ne "none" && $active ne $mode} {
        return -code error -errorcode {SPECTRAL COMMAND_MODE_CONFLICT} {Stop the other command protocol and wait for its active commands to complete before starting this one.}
    }
    set lease [incr serial]
    dict set leases $lease $mode
    return $lease
}
proc ::spectral_command_mode::release {lease mode} {
    variable leases
    if {![dict exists $leases $lease] || [dict get $leases $lease] ne $mode} {error {Invalid local command transport lease.}}
    dict unset leases $lease
}
