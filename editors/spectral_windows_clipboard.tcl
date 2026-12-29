# Keep Tk's rich clipboard handling only while Windows confirms this process
# owns the clipboard. External text reads bypass Tk's cached selection entirely.
namespace eval ::spectral_windows_clipboard {
    variable sourceFile [file join [file dirname [file normalize [info script]]] spectral_windows_clipboard.cs]
    variable readerPath ""
}

proc ::spectral_windows_clipboard::reader {} {
    variable sourceFile
    variable readerPath
    if {$readerPath ne "" && [file exists $readerPath]} { return $readerPath }
    set compiler ""
    foreach framework {Framework64 Framework} {
        set candidate [file join $::env(SystemRoot) Microsoft.NET $framework v4.0.30319 csc.exe]
        if {[file exists $candidate]} {set compiler $candidate; break}
    }
    if {$compiler eq ""} {error "Windows .NET Framework clipboard compiler is unavailable"}
    set fp [file tempfile temporary]
    close $fp
    file delete $temporary
    set executable "${temporary}.exe"
    if {[catch {
        exec [file nativename $compiler] /nologo /target:exe /optimize+ /warnaserror+ /out:[file nativename $executable] [file nativename $sourceFile] 2>@1
    } message]} {
        catch {file delete $executable}
        error "Cannot build Windows clipboard reader: $message"
    }
    set readerPath $executable
    return $readerPath
}

proc ::spectral_windows_clipboard::snapshot {} {
    # Protocol is ASCII; text is UTF-8/base64 so trailing newlines and Unicode
    # survive Tcl exec's output encoding and newline trimming unchanged.
    return [exec [reader] [pid]]
}

proc ::spectral_windows_clipboard::clipboard {subcommand args} {
    if {$subcommand ne "get"} {
        return [uplevel 1 [list ::spectral_tk_clipboard $subcommand {*}$args]]
    }
    set type STRING
    # Leave invalid/unsupported options to Tk's normal validation.
    if {[llength $args] % 2} {
        return [uplevel 1 [list ::spectral_tk_clipboard get {*}$args]]
    }
    foreach {option value} $args {
        if {$option eq "-type"} {
            set type $value
        } elseif {$option ne "-displayof"} {
            return [uplevel 1 [list ::spectral_tk_clipboard get {*}$args]]
        }
    }
    if {$type ni {STRING HLT SPECTRAL_LINEWISE}} {
        return [uplevel 1 [list ::spectral_tk_clipboard get {*}$args]]
    }
    # An error must remain an error: falling back to Tk here could silently
    # paste stale content from an earlier clipboard owner.
    set result [snapshot]
    if {$result eq "OWN"} {
        return [uplevel 1 [list ::spectral_tk_clipboard get {*}$args]]
    }
    if {$result ne "NONE" && ![string match {TEXT *} $result]} {
        error "Invalid response from Windows clipboard reader"
    }
    if {$type in {HLT SPECTRAL_LINEWISE} || $result eq "NONE"} {
        return -code error -errorcode {TK SELECTION EXISTS} \
            "Current Windows clipboard does not contain $type data"
    }
    set text [encoding convertfrom utf-8 [binary decode base64 [string range $result 5 end]]]
    return [string map [list "\r\n" "\n"] $text]
}

proc ::spectral_windows_clipboard::cleanup {} {
    variable readerPath
    if {$readerPath ne ""} {catch {file delete $readerPath}; set readerPath ""}
}

if {$::tcl_platform(platform) eq "windows" && [info commands ::spectral_tk_clipboard] eq ""} {
    rename ::clipboard ::spectral_tk_clipboard
    interp alias {} ::clipboard {} ::spectral_windows_clipboard::clipboard
    bind . <Destroy> {+if {%W eq "."} {::spectral_windows_clipboard::cleanup}}
}
