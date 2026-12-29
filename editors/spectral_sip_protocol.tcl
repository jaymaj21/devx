# SIP/1 strict data-only JSON and closed schema validator for Tcl 8.6+.
# Sourcing defines procedures only: no sockets, editor commands, files written,
# package installation, or interpretation of received text as Tcl.
namespace eval ::spectral_sip {
    variable MAX_FRAME_BYTES 1048576
    variable MAX_DEPTH 32
    variable MAX_NODES 50000
    variable schemaPath [file normalize [file join [file dirname [info script]] sip-v1.schema.json]]
    variable definitions {}
    variable schemaLoaded 0
    # Tcl 8.6 uses UTF-16 surrogate pairs internally for non-BMP scalars;
    # Tcl 9 may use a single code point. Test the actual interpreter.
    variable supplementaryUnits [string length [encoding convertfrom utf-8 [binary decode hex f09fa689]]]
}
proc ::spectral_sip::fail {code message} {
    return -code error -errorcode [list SIP $code] $message
}
proc ::spectral_sip::bad {} {
    fail BAD_JSON {Invalid or noncanonical JSON.}
}
proc ::spectral_sip::decodeUtf8 {bytes} {
    variable MAX_FRAME_BYTES
    if {[string length $bytes] > $MAX_FRAME_BYTES} {fail LIMIT {Frame exceeds 1 MiB.}}
    # Check the original binary bytes BEFORE Tcl's permissive decoder.
    # Each disjoint branch enforces minimal encoding, no surrogate
    # scalar, no > U+10FFFF, no NUL. Anchors are absolute.
    set utf8 {\A(?:[\x01-\x7f]|[\xc2-\xdf][\x80-\xbf]|\xe0[\xa0-\xbf][\x80-\xbf]|[\xe1-\xec\xee-\xef][\x80-\xbf][\x80-\xbf]|\xed[\x80-\x9f][\x80-\xbf]|\xf0[\x90-\xbf][\x80-\xbf][\x80-\xbf]|[\xf1-\xf3][\x80-\xbf][\x80-\xbf][\x80-\xbf]|\xf4[\x80-\x8f][\x80-\xbf][\x80-\xbf])*\Z}
    if {![regexp -- $utf8 $bytes]} {fail BAD_JSON {Invalid UTF-8 or NUL.}}
    set s [encoding convertfrom utf-8 $bytes]
    if {[string index $s 0] eq "\ufeff"} {fail BAD_JSON {JSON BOM is not supported.}}
    return $s
}
proc ::spectral_sip::skipWs {sVar iVar} {
    upvar 1 $sVar s $iVar i
    set n [string length $s]
    while {$i < $n && [string first [string index $s $i] " \t\r\n"] >= 0} {incr i}
}
proc ::spectral_sip::takeHex4 {sVar iVar} {
    upvar 1 $sVar s $iVar i
    set h [string range $s $i [expr {$i + 3}]]
    if {![regexp {\A[0-9a-fA-F]{4}\Z} $h]} {bad}
    incr i 4
    scan $h %x cp
    return $cp
}
proc ::spectral_sip::readString {sVar iVar} {
    upvar 1 $sVar s $iVar i
    variable supplementaryUnits
    if {[string index $s $i] ne "\""} {bad}
    incr i
    set out ""
    set escapes [dict create \" \" \\ \\ / / b \b f \f n \n r \r t \t]
    while {[regexp -indices -start $i {["\\\x00-\x1f]} $s loc]} {
        set at [lindex $loc 0]
        append out [string range $s $i [expr {$at - 1}]]
        set c [string index $s $at]
        set i [expr {$at + 1}]
        if {$c eq "\""} {return $out}
        if {$c ne "\\"} {bad}
        set e [string index $s $i]; incr i
        if {$e eq "u"} {
            set cp [takeHex4 s i]
            if {$cp == 0 || ($cp >= 0xdc00 && $cp <= 0xdfff)} {bad}
            if {$cp >= 0xd800 && $cp <= 0xdbff} {
                if {[string range $s $i [expr {$i + 1}]] ne "\\u"} {bad}
                incr i 2
                set lo [takeHex4 s i]
                if {$lo < 0xdc00 || $lo > 0xdfff} {bad}
                if {$supplementaryUnits == 2} {
                    append out [format %c%c $cp $lo]
                } else {
                    append out [format %c [expr {0x10000 + (($cp-0xd800)<<10) + $lo-0xdc00}]]
                }
            } else {append out [format %c $cp]}
        } else {
            if {![dict exists $escapes $e]} {bad}
            append out [dict get $escapes $e]
        }
    }
    bad
}
# Tree nodes are explicitly tagged pairs: object/dict, array/list,
# string/Tcl string, integer/canonical integer, boolean/0|1, null/empty.
# No Tcl type inference, string-to-list or string-to-number coercion at
# the schema boundary. JSON strings containing Tcl syntax remain data.
proc ::spectral_sip::readValue {sVar iVar countVar depth} {
    upvar 1 $sVar s $iVar i $countVar count
    variable MAX_DEPTH; variable MAX_NODES
    incr count
    if {$depth > $MAX_DEPTH || $count > $MAX_NODES} {fail LIMIT {JSON complexity limit exceeded.}}
    skipWs s i
    set c [string index $s $i]
    if {$c eq "\""} {return [list string [readString s i]]}
    if {$c eq "\{"} {
        incr i; skipWs s i
        set d {}
        if {[string index $s $i] eq "\}"} {incr i; return [list object $d]}
        while {1} {
            skipWs s i
            set k [readString s i]
            if {[dict exists $d $k]} {fail BAD_JSON {Duplicate object key.}}
            skipWs s i
            if {[string index $s $i] ne ":"} {bad}
            incr i
            dict set d $k [readValue s i count [expr {$depth+1}]]
            skipWs s i
            set end [string index $s $i]; incr i
            if {$end eq "\}"} {return [list object $d]}
            if {$end ne ","} {bad}
        }
    }
    if {$c eq "\["} {
        incr i; skipWs s i
        set items {}
        if {[string index $s $i] eq "\]"} {incr i; return [list array $items]}
        while {1} {
            lappend items [readValue s i count [expr {$depth+1}]]
            skipWs s i
            set end [string index $s $i]; incr i
            if {$end eq "\]"} {return [list array $items]}
            if {$end ne ","} {bad}
        }
    }
    foreach {keyword type val} {true boolean 1 false boolean 0 null null {}} {
        if {[string range $s $i [expr {$i+[string length $keyword]-1}]] eq $keyword} {
            incr i [string length $keyword]
            return [list $type $val]
        }
    }
    # Match the same bounded integer lexing as the Node implementation.
    # A decimal/exponent, leading zero or trailing junk fails the parent
    # delimiter check; no integer rounding or negative zero.
    if {![regexp {\A-?(?:0|[1-9][0-9]*)} [string range $s $i [expr {$i+31}]] token] || $token eq "-0"} {bad}
    if {$token < -9007199254740991 || $token > 9007199254740991} {bad}
    incr i [string length $token]
    return [list integer $token]
}
proc ::spectral_sip::readJson {bytes} {
    set s [decodeUtf8 $bytes]
    set i 0; set count 0
    set tree [readValue s i count 0]
    skipWs s i
    if {$i != [string length $s]} {bad}
    return $tree
}
proc ::spectral_sip::scalarLength {s} {
    variable supplementaryUnits
    set n [string length $s]
    if {$supplementaryUnits == 2} {incr n -[regexp -all {[\ud800-\udbff]} $s]}
    return $n
}
proc ::spectral_sip::kind {tree} {lindex $tree 0}
proc ::spectral_sip::data {tree} {lindex $tree 1}
proc ::spectral_sip::field {tree key} {
    if {[kind $tree] ne "object" || ![dict exists [data $tree] $key]} {
        error {Missing required typed field.}
    }
    return [dict get [data $tree] $key]
}
proc ::spectral_sip::schemaError {} {
    error {Unsupported SIP schema vocabulary or invalid local schema.}
}
proc ::spectral_sip::loadSchema {} {
    variable schemaLoaded; variable schemaPath; variable definitions
    if {$schemaLoaded} {return}
    set fp [open $schemaPath rb]
    try {set bytes [read $fp 1048577]} finally {close $fp}
    set schema [readJson $bytes]
    set defs [field $schema {$defs}]
    if {[kind $defs] ne "object"} {schemaError}
    set definitions [data $defs]
    foreach key {request response} {
        if {![dict exists $definitions $key]} {schemaError}
    }
    set schemaLoaded 1
}
proc ::spectral_sip::matches {tree schema} {
    variable definitions
    if {[kind $schema] ne "object"} {schemaError}
    set rule [data $schema]
    foreach k [dict keys $rule] {
        if {$k ni {\$ref oneOf type const enum additionalProperties properties required minItems maxItems items minLength maxLength pattern minimum maximum}} {schemaError}
    }
    if {[dict exists $rule {$ref}]} {
        if {[dict size $rule] != 1} {schemaError}
        set ref [data [dict get $rule {$ref}]]
        if {![regexp {\A#/\$defs/([A-Za-z0-9]+)\Z} $ref -> key] || ![dict exists $definitions $key]} {schemaError}
        return [matches $tree [dict get $definitions $key]]
    }
    if {[dict exists $rule oneOf]} {
        if {[dict size $rule] != 1} {schemaError}
        set count 0
        foreach alt [data [dict get $rule oneOf]] {if {[matches $tree $alt]} {incr count}}
        return [expr {$count == 1}]
    }
    if {[dict exists $rule const] && $tree ne [dict get $rule const]} {return 0}
    if {[dict exists $rule enum] && $tree ni [data [dict get $rule enum]]} {return 0}
    if {![dict exists $rule type]} {return 1}
    set type [data [dict get $rule type]]
    if {[kind $tree] ne $type} {return 0}
    set val [data $tree]
    switch -- $type {
        object {
            if {![dict exists $rule additionalProperties] || [dict get $rule additionalProperties] ne [list boolean 0]} {schemaError}
            set props [data [dict get $rule properties]]
            foreach req [data [dict get $rule required]] {
                if {![dict exists $val [data $req]]} {return 0}
            }
            dict for {k item} $val {
                if {![dict exists $props $k] || ![matches $item [dict get $props $k]]} {return 0}
            }
            return 1
        }
        array {
            set n [llength $val]
            if {$n < [data [dict get $rule minItems]] || $n > [data [dict get $rule maxItems]]} {return 0}
            foreach item $val {
                if {![matches $item [dict get $rule items]]} {return 0}
            }
            return 1
        }
        string {
            set n [scalarLength $val]
            if {$n < [data [dict get $rule minLength]] || $n > [data [dict get $rule maxLength]]} {return 0}
            if {[dict exists $rule pattern]} {
                set p [data [dict get $rule pattern]]
                # Published patterns use a small common JS/Tcl subset;
                # force absolute end for patterns ending in dollar.
                if {[string index $p end] eq "$"} {set p "[string range $p 0 end-1]\\Z"}
                if {![regexp -- $p $val]} {return 0}
            }
            return 1
        }
        integer {return [expr {$val >= [data [dict get $rule minimum]] && $val <= [data [dict get $rule maximum]]}]}
        boolean - null {return 1}
        default {schemaError}
    }
}
proc ::spectral_sip::parseRequest {bytes} {
    variable definitions
    set tree [readJson $bytes]
    if {[kind $tree] ne "object"} {fail BAD_REQUEST {Expected request object.}}
    set root [data $tree]
    if {[dict exists $root v] && [dict get $root v] ne [list integer 1]} {fail BAD_VERSION {Unsupported protocol version.}}
    loadSchema
    if {![matches $tree [dict get $definitions request]]} {fail BAD_REQUEST {Request does not match SIP/1 schema.}}
    return $tree
}
proc ::spectral_sip::isResponse {tree} {
    variable definitions
    loadSchema
    return [matches $tree [dict get $definitions response]]
}
proc ::spectral_sip::quoteJson {s} {
    set mapping [list \\ {\\} \" {\"} \b {\b} \t {\t} \n {\n} \f {\f} \r {\r}]
    for {set i 0} {$i < 32} {incr i} {
        if {$i ni {8 9 10 12 13}} {lappend mapping [format %c $i] [format {\u%04x} $i]}
    }
    return "\"[string map $mapping $s]\""
}
proc ::spectral_sip::canonical {tree} {
    # Input is a trusted typed parser result, not a raw Tcl list from a
    # socket. For valid SIP frames all object keys are schema ASCII keys.
    set val [data $tree]
    switch -- [kind $tree] {
        string {return [quoteJson $val]}
        integer {return $val}
        boolean {return [expr {$val ? "true" : "false"}]}
        null {return null}
        array {
            set parts {}
            foreach item $val {lappend parts [canonical $item]}
            return "\[[join $parts ,]\]"
        }
        object {
            set parts {}
            foreach k [lsort -ascii [dict keys $val]] {
                lappend parts "[quoteJson $k]:[canonical [dict get $val $k]]"
            }
            return "\{[join $parts ,]\}"
        }
        default {error {Unknown typed JSON node.}}
    }
}
