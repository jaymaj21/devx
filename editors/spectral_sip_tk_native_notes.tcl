# Candidate fixed Tk widget hooks. No actual application activation.
# A trusted caller supplies widget, note-display callback and mapping
# variable; the transaction separately requires protected-rich evidence.
if {![llength [info commands ::spectral_tk_transaction::execute]]} {
    source [file join [file dirname [info script]] spectral_sip_tk_transaction.tcl]
}
namespace eval ::spectral_tk_native {}
oo::class create ::spectral_tk_native::Notes {
    variable widget show mapVar owned appUi
    constructor {trustedWidget trustedShowPrefix trustedMapVar {trustedAppUi 0}} {
        if {![winfo exists $trustedWidget] || [winfo class $trustedWidget] ne "Text" ||
            ![llength $trustedShowPrefix] || $trustedAppUi ni {0 1} || ![regexp {\A::[A-Za-z_][A-Za-z0-9_:]*\Z} $trustedMapVar]} {
            error {Trusted native Tk note adapter settings required.}
        }
        set widget $trustedWidget;set show $trustedShowPrefix
        set mapVar $trustedMapVar;set owned {};set appUi $trustedAppUi
    }
    method place {rec} {
        set name [dict get $rec name];set path [dict get $rec path]
        set at [::spectral_tk_anchor::canonicalIndex [dict get $rec at]]
        # Generated local child name, never a request ID or raw target.
        set prefix "$widget.sip_"
        if {![string equal -length [string length $prefix] $name $prefix] ||
            ![regexp {\A[0-9a-f]{32}_[1-9][0-9]*\Z} [string range $name [string length $prefix] end]]} {
            error {Invalid generated native widget name.}
        }
        upvar #0 $mapVar files
        if {[winfo exists $name] || [info exists files($name)] || [dict exists $owned $name] ||
            [file pathtype $path] ne "absolute"} {error {Local note placement collision.}}
        # No -create script or received eval. Fixed button callback with
        # the locally staged path as a *single literal list argument*.
        if {$appUi} {
            button $name -text N -command [list {*}$show $path] -relief flat -background #ccd3f7 -activebackground #a78737 -padx 0 -pady 0 -font {Consolas 10}
        } else {
            button $name -text N -command [list {*}$show $path]
        }
        dict set owned $name $rec
        $widget window create $at -window $name
        set files($name) $path
        if {$appUi} {
            # Fixed actual application dispatch via widget identity.
            # No path interpolation, tooltip callback or event pumping.
            bind $name <ButtonPress-3> {spectral_note_menu_for_widget %W}
            bind $name <ButtonPress-2> {spectral_note_menu_for_widget %W}
        }
        # Use source neutrality and full actual placement proof at the
        # orchestration boundary, not optimistic return from Tk.
        if {![my owns $rec]} {error {Native note window not verified.}}
    }
    method owns {rec} {
        set name [dict get $rec name];set path [dict get $rec path]
        upvar #0 $mapVar files
        if {![dict exists $owned $name] || [dict get $owned $name] ne $rec ||
            ![winfo exists $name] || [winfo class $name] ne "Button" ||
            ![info exists files($name)] || $files($name) ne $path ||
            [$name cget -text] ne "N" || [$name cget -command] ne [list {*}$show $path] ||
            $name ni [$widget window names]} {return 0}
        if {$appUi && ([bind $name <ButtonPress-3>] ne {spectral_note_menu_for_widget %W} ||
            [bind $name <ButtonPress-2>] ne {spectral_note_menu_for_widget %W})} {return 0}
        set at [::spectral_tk_anchor::canonicalIndex [$widget index $name]]
        set stop [::spectral_tk_anchor::canonicalIndex [$widget index "$at + 1 indices"]]
        expr {[$widget compare $at < $stop] && [$widget get $at $stop] eq "" &&
            [$widget dump -window $at $stop] eq [list window $name $at]}
    }
    method remove {rec} {
        if {![my owns $rec]} {error {Cannot prove exact owned embedded window.}}
        set name [dict get $rec name]
        set at [$widget index $name];set stop [$widget index "$at + 1 indices"]
        # Exactly the owned zero-source embedded window. Never source
        # text, other annotations, or any remote-controlled range.
        $widget delete $at $stop
        if {$name in [$widget window names]} {error {Native note still embedded.}}
        if {[winfo exists $name]} {destroy $name}
        upvar #0 $mapVar files
        unset files($name)
        dict unset owned $name
    }
}
