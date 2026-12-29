# Experimental, local opt-in coordinator for the verified Tk note candidate.
# Sourcing this module starts no listener, reads no document or clipboard.
# Do not expose these procedures as SIP operations or evaluate received code.
set ::spectral_tk_control_dir [file dirname [file normalize [info script]]]
if {![llength [info commands ::spectral_tk_native::Notes]]} {
    source [file join $::spectral_tk_control_dir spectral_sip_tk_native_notes.tcl]
}
if {![llength [info commands ::spectral_tk_adapter::Adapter]]} {
    source [file join $::spectral_tk_control_dir spectral_sip_tk_adapter.tcl]
}
if {![llength [info commands ::spectral_sip_session::Loopback]]} {
    source [file join $::spectral_tk_control_dir spectral_sip_loopback.tcl]
}
unset ::spectral_tk_control_dir
namespace eval ::spectral_tk_control {
    foreach {name initial} {state {} watcher {} watchSerial 0 consentEpoch 0 starting 0} {
        variable $name
        if {![info exists $name]} {set $name $initial}
    }
}
proc ::spectral_tk_control::enabled {} {
    expr {[info exists ::env(SPECTRAL_EXPERIMENTAL_TK_SIP)] && $::env(SPECTRAL_EXPERIMENTAL_TK_SIP) eq "1"}
}
proc ::spectral_tk_control::binding {} {
    if {![enabled]} {error {Experimental Tk SIP is disabled.}}
    set raw [get_current_filename]
    if {$raw eq "" || ![winfo exists .t.t] || [winfo class .t.t] ne "Text"} {error {Open a saved named source in the native text editor.}}
    set path [file normalize $raw]
    set generation [::spectral_tk_source_guard::bindingGeneration $path]
    if {![spectralSipNoteDirtyEligible .t.t $path $generation]} {error {Editor is saving, reopening or not ready for safe insertion.}}
    ::spectral_tk_source_guard::requireBound $path
    return [list $path $generation]
}
proc ::spectral_tk_control::sameGeneration {expected} {
    if {![enabled]} {return 0}
    if {[catch {
        set path [get_current_filename]
        expr {$path ne "" && [winfo exists .t.t] && [winfo class .t.t] eq "Text" &&
            [file normalize $path] eq [lindex $expected 0] &&
            [::spectral_tk_source_guard::bindingGeneration [lindex $expected 0]] eq [lindex $expected 1]}
    } ok]} {return 0}
    return $ok
}
proc ::spectral_tk_control::closeTransport {listener session} {
    # No event pump. Revoke before destroying fixed local objects.
    if {$session ne ""} {catch {$session revoke}}
    if {$listener ne ""} {catch {$listener stop};catch {$listener destroy}}
    if {$session ne ""} {catch {$session destroy}}
}
proc ::spectral_tk_control::arm {} {
    variable watcher;variable watchSerial;variable state
    if {$watcher ne ""} {after cancel $watcher;set watcher {}}
    incr watchSerial
    if {$state ne {}} {set watcher [after 1000 [list ::spectral_tk_control::monitor $watchSerial]]}
}
proc ::spectral_tk_control::stop {} {
    variable state;variable consentEpoch
    incr consentEpoch
    set hadTransport 0
    if {$state ne {}} {
        set hadTransport [expr {[dict get $state listener] ne ""}]
        closeTransport [dict get $state listener] [dict get $state session]
        dict set state listener {};dict set state session {};dict set state port {}
    }
    arm
    # Keep exact local candidate so a stopped transport does not erase
    # its guarded one-batch undo. Never keep a live session credential.
    if {$hadTransport && [::spectral_command_mode::current] eq "sip"} {
        return [dict create status revoked message {SIP credential revoked; complete socket shutdown could not be confirmed. Restart the editor before enabling another listener.}]
    }
    return [dict create status stopped]
}
proc ::spectral_tk_control::discard {} {
    variable state
    stop
    if {$state ne {}} {
        catch {[dict get $state adapter] destroy}
        catch {[dict get $state hooks] destroy}
        set state {}
    }
    arm
}
proc ::spectral_tk_control::monitor {serial} {
    variable watcher;variable watchSerial;variable state
    if {$serial ne $watchSerial} {return}
    set watcher {}
    if {$state eq {}} {return}
    if {![sameGeneration [dict get $state binding]]} {discard;return}
    set adapter [dict get $state adapter];set session [dict get $state session]
    if {[catch {$adapter isRevoked} revoked] || $revoked} {discard;return}
    if {$session ne "" && ([catch {$session isRevoked} revoked] || $revoked)} {stop;return}
    arm
}
proc ::spectral_tk_control::status {} {
    variable state
    if {$state eq {}} {return [dict create status stopped]}
    if {[dict get $state session] eq ""} {return [dict create status stopped localCandidateRetained 1]}
    return [dict create status active port [dict get $state port]]
}
proc ::spectral_tk_control::start {} {
    variable state;variable starting;variable consentEpoch
    if {![enabled]} {return [dict create status disabled message {Experimental native Tk SIP is disabled. Enable only in a disposable test workspace.}]}
    if {$starting} {return [dict create status busy message {A local start is already in progress.}]}
    if {$state ne {} && ![sameGeneration [dict get $state binding]]} {discard}
    if {$state ne {} && [dict get $state session] ne ""} {
        set active [dict get $state session]
        if {![catch {$active isRevoked} revoked] && !$revoked} {return [dict create status already-active port [dict get $state port]]}
        stop
    }
    if {[::spectral_command_mode::current] ne "none"} {return [dict create status refused message {Stop the legacy or other local command listener before starting SIP.}]}
    if {[catch {set before [binding]}]} {return [dict create status refused message {Open a saved, verified named source and resolve any pending editor changes first.}]}
    set starting 1;set epoch $consentEpoch
    set session {};set listener {};set newAdapter {};set newHooks {}
    try {
        set choice [tk_messageBox -title {Experimental Spectral SIP note session} -type yesno -default no -icon warning             -message "Start an EXPERIMENTAL authenticated local note-only session for [file tail [lindex $before 0]]? Use a disposable workspace until native Tk verification is complete. This allows literal notes at verified source indices/edges only, no source edit, remote Save, execution or arbitrary file access. A random session token will replace your clipboard. Stop from the SIP menu when finished."]
        if {$choice ne "yes"} {return [dict create status cancelled]}
        if {$epoch ne $consentEpoch || [catch {set after [binding]}] || $before ne $after ||
            [::spectral_command_mode::current] ne "none"} {return [dict create status refused message {Editor or command mode changed during confirmation. No session started.}]}
        lassign $after path generation
        if {$state ne {} && [dict get $state binding] ne $after} {discard}
        if {$state eq {}} {
            # Only fixed local hooks, actual native widget and trusted
            # application arrays. No wire-controlled callback or path.
            set newHooks [::spectral_tk_native::Notes new .t.t ::showFile ::general_filenames 1]
            set newAdapter [::spectral_tk_adapter::Adapter new .t.t $path {::general_filenames ::image_filenames ::sound_filenames ::comment_checksums}                 get_current_filename [list $newHooks place] [list $newHooks owns] [list $newHooks remove]                 [list spectralMarkSipNoteDirty .t.t $path $generation] $::spectral_subfolder]
            set adapter $newAdapter
        } else {
            set adapter [dict get $state adapter]
            if {[$adapter isRevoked]} {error {Uncertain prior local draft; reopen before granting access.}}
            $adapter getState
        }
        set session [::spectral_sip_session::Session new [list $adapter getState] [list $adapter insert] {positionKinds {editor-edge source index}}]
        set listener [::spectral_sip_session::Loopback new $session]
        if {[binding] ne $after || $epoch ne $consentEpoch || [$session isRevoked]} {error {Local binding changed before clipboard grant.}}
        set token [dict get [$session credentials] token]
        clipboard clear
        clipboard append -type STRING -- $token
        unset token
        if {[binding] ne $after || $epoch ne $consentEpoch || [$session isRevoked]} {error {Local binding changed during clipboard grant.}}
        set port [$listener port]
        if {$state eq {}} {
            set state [dict create adapter $newAdapter hooks $newHooks binding $after listener $listener session $session port $port]
            set newAdapter {};set newHooks {}
        } else {
            dict set state listener $listener;dict set state session $session;dict set state port $port
        }
        set listener {};set session {};arm
        return [dict create status active port $port]
    } on error {} {
        # Never return underlying errors that might reveal local paths/
        # credentials. Any partially created transport is closed.
        closeTransport $listener $session
        if {$newAdapter ne ""} {catch {$newAdapter destroy}}
        if {$newHooks ne ""} {catch {$newHooks destroy}}
        return [dict create status refused message {Safe local SIP startup could not be verified. No new listener retained. Inspect the editor and try again.}]
    } finally {set starting 0}
}
proc ::spectral_tk_control::undo {} {
    variable state
    if {$state eq {}} {return [dict create status none]}
    if {![sameGeneration [dict get $state binding]]} {discard;return [dict create status stale]}
    if {[catch {set now [binding]}] || $now ne [dict get $state binding]} {return [dict create status unavailable]}
    if {[catch {set result [[dict get $state adapter] undoLastNotes]}]} {
        discard
        return [dict create status uncertain message {Local note undo not proven. Inspect the draft and retained sidecars; session stopped.}]
    }
    return $result
}
