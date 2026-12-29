# Extract the actual shipped strict embedded decoder only.
set f [open [file join [file dirname [info script]] spectral_on_barebones.tk] r]
fconfigure $f -encoding utf-8;set code [read $f];close $f
set pat {(?m)^ *proc hlt:decodeEmbedded \{}
if {![regexp -indices -- $pat $code at]} {error {Actual HLT decoder not found}}
set body ""
foreach line [split [string range $code [lindex $at 0] end] "\n"] {
    append body $line "\n"
    if {[info complete $body]} {eval $body;break}
}
while {[gets stdin line]>=0} {
    if {[catch {set value [encoding convertfrom utf-8 [binary decode hex $line]];set data [hlt:decodeEmbedded $value 1]}]} {puts ERR} else {puts "OK:[binary encode hex $data]"}
}
