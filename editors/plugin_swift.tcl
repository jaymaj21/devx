#!/usr/bin/env tclsh
# ----------------------------------------------------------------------
# swift_fin_pretty.tcl
#
# Tcl 8.5-compatible generic SWIFT FIN / MT message parser.
#
# Parses messages of the form:
#
#   {1:F01BANKBEBBAXXX0000000000}
#   {2:I940BANKDEFFXXXXN}
#   {4:
#   :20:REFERENCE
#   :25:ACCOUNT
#   :28C:00001/001
#   :60F:C240101GBP1000,00
#   :61:2401010101C100,00NTRFNONREF//123456
#   :86:Payment narrative
#   :62F:C240101GBP1100,00
#   -}
#
# Emits either JSON or XML.
#
# This is a parser / pretty-printer, not a SWIFT validator.
# ----------------------------------------------------------------------

# ----------------------------------------------------------------------
# Utility: read all stdin or file
# ----------------------------------------------------------------------

proc readAll {filename} {
    if {$filename eq ""} {
        return [read stdin]
    }

    set fh [open $filename r]
    fconfigure $fh -translation binary
    set data [read $fh]
    close $fh
    return $data
}

# ----------------------------------------------------------------------
# JSON escaping without external packages
# ----------------------------------------------------------------------

proc jsonEscape {s} {
    set out ""
    set len [string length $s]

    for {set i 0} {$i < $len} {incr i} {
        set c [string index $s $i]
        scan $c %c code

        switch -- $c {
            "\"" { append out "\\\"" }
            "\\" { append out "\\\\" }
            "\b" { append out "\\b" }
            "\f" { append out "\\f" }
            "\n" { append out "\\n" }
            "\r" { append out "\\r" }
            "\t" { append out "\\t" }
            default {
                if {$code < 32} {
                    append out [format "\\u%04x" $code]
                } else {
                    append out $c
                }
            }
        }
    }

    return $out
}

# ----------------------------------------------------------------------
# XML escaping
# ----------------------------------------------------------------------

proc xmlEscape {s} {
    set s [string map {& &amp; < &lt; > &gt; \" &quot; ' &apos;} $s]

    return $s
}

# ----------------------------------------------------------------------
# Basic indentation helpers
# ----------------------------------------------------------------------

proc spaces {n} {
    return [string repeat " " $n]
}

# ----------------------------------------------------------------------
# Parse top-level SWIFT blocks.
#
# Returns a list of dicts:
#
#   type  1
#   text  F01BANKBEBBAXXX0000000000
#
#   type  4
#   text  :20:...
#
# It handles nested braces, which matters for block 5:
#
#   {5:{CHK:...}{TNG:...}}
# ----------------------------------------------------------------------

proc parseTopLevelBlocks {msg} {
    set blocks {}
    set len [string length $msg]
    set depth 0
    set start -1

    for {set i 0} {$i < $len} {incr i} {
        set ch [string index $msg $i]

        if {$ch eq "\{"} {
            if {$depth == 0} {
                set start $i
            }
            incr depth
        } elseif {$ch eq "\}"} {
            if {$depth > 0} {
                incr depth -1

                if {$depth == 0 && $start >= 0} {
                    set raw [string range $msg [expr {$start + 1}] [expr {$i - 1}]]

                    if {[regexp {^([0-9A-Z]+):(.*)$} $raw -> blockType blockText]} {
                        lappend blocks [dict create type $blockType text $blockText raw "{$raw}"]
                    } else {
                        lappend blocks [dict create type "?" text $raw raw "{$raw}"]
                    }

                    set start -1
                }
            }
        }
    }

    return $blocks
}

# ----------------------------------------------------------------------
# Extract message type from block 2 where possible.
#
# Examples:
#   I940BANKDEFFXXXXN     -> 940
#   O9101200010103...     -> 910
# ----------------------------------------------------------------------

proc getMessageType {blocks} {
    foreach block $blocks {
        set type [dict get $block type]
        set text [dict get $block text]

        if {$type eq "2"} {
            if {[regexp {^[IO]([0-9][0-9][0-9A-Z])} $text -> mt]} {
                return "MT$mt"
            }
        }
    }

    return ""
}

# ----------------------------------------------------------------------
# Friendly block names
# ----------------------------------------------------------------------

proc blockName {blockType} {
    switch -- $blockType {
        1 { return "Basic Header Block" }
        2 { return "Application Header Block" }
        3 { return "User Header Block" }
        4 { return "Text Block" }
        5 { return "Trailer Block" }
        S { return "System Block" }
        default { return "Unknown Block" }
    }
}

# ----------------------------------------------------------------------
# Generic friendly field labels.
#
# SWIFT field meanings vary by MT type, but many common tags are broadly
# recognisable. This gives readable labels without claiming validation.
# ----------------------------------------------------------------------

proc fieldLabel {mt tag} {
    set key "$mt:$tag"

    array set specific {
        MT940:20   "Transaction Reference Number"
        MT940:21   "Related Reference"
        MT940:25   "Account Identification"
        MT940:28C  "Statement Number / Sequence Number"
        MT940:60F  "Opening Balance"
        MT940:60M  "Intermediate Opening Balance"
        MT940:61   "Statement Line"
        MT940:86   "Information to Account Owner"
        MT940:62F  "Closing Balance"
        MT940:62M  "Intermediate Closing Balance"
        MT940:64   "Closing Available Balance"
        MT940:65   "Forward Available Balance"

        MT900:20   "Transaction Reference Number"
        MT900:21   "Related Reference"
        MT900:25   "Account Identification"
        MT900:32A  "Value Date / Currency / Amount"
        MT900:52A  "Ordering Institution"
        MT900:72   "Sender to Receiver Information"

        MT910:20   "Transaction Reference Number"
        MT910:21   "Related Reference"
        MT910:25   "Account Identification"
        MT910:32A  "Value Date / Currency / Amount"
        MT910:50   "Ordering Customer"
        MT910:52A  "Ordering Institution"
        MT910:56A  "Intermediary Institution"
        MT910:72   "Sender to Receiver Information"

        MT210:20   "Transaction Reference Number"
        MT210:21   "Related Reference"
        MT210:30   "Value Date"
        MT210:32B  "Currency / Amount"
        MT210:50   "Ordering Customer"
        MT210:52A  "Ordering Institution"
        MT210:56A  "Intermediary Institution"
        MT210:57A  "Account With Institution"

        MT220:20   "Transaction Reference Number"
        MT220:21   "Related Reference"
        MT220:30   "Value Date"
        MT220:32B  "Currency / Amount"
        MT220:53A  "Sender's Correspondent"
        MT220:57A  "Account With Institution"
    }

    array set generic {
        13C  "Time Indication"
        16R  "Sequence Start"
        16S  "Sequence End"
        19A  "Amount"
        20   "Transaction Reference Number"
        20C  "Reference"
        21   "Related Reference"
        22F  "Indicator"
        22H  "Indicator"
        23G  "Function of the Message"
        24B  "Reason Code"
        23B  "Bank Operation Code"
        25   "Account Identification"
        25D  "Status"
        28C  "Statement Number / Sequence Number"
        30   "Date"
        32A  "Value Date / Currency / Amount"
        32B  "Currency / Amount"
        35B  "Financial Instrument"
        36B  "Quantity of Financial Instrument"
        50   "Ordering Customer"
        50A  "Ordering Customer"
        50F  "Ordering Customer"
        50K  "Ordering Customer"
        52A  "Ordering Institution"
        53A  "Sender's Correspondent"
        54A  "Receiver's Correspondent"
        56A  "Intermediary Institution"
        57A  "Account With Institution"
        58A  "Beneficiary Institution"
        59   "Beneficiary Customer"
        59A  "Beneficiary Customer"
        60F  "Opening Balance"
        60M  "Intermediate Opening Balance"
        61   "Statement Line"
        62F  "Closing Balance"
        62M  "Intermediate Closing Balance"
        64   "Closing Available Balance"
        65   "Forward Available Balance"
        70   "Remittance Information"
        70D  "Narrative"
        71A  "Details of Charges"
        72   "Sender to Receiver Information"
        95P  "Party Identifier"
        95Q  "Party"
        97A  "Account"
        98A  "Date"
        98C  "Date/Time"
        86   "Information to Account Owner"
    }

    if {[info exists specific($key)]} {
        return $specific($key)
    }

    if {[info exists generic($tag)]} {
        return $generic($tag)
    }

    return ""
}

proc isSecuritiesMessageType {mt} {
    return [expr {[regexp {^MT54[0-9A-Z]$} $mt] || [regexp {^MT54[XY]$} $mt] || [regexp {^MT548$} $mt]}]
}

proc sequenceLabel {qualifier} {
    array set labels {
        ADDINFO "Additional Information"
        FIAC    "Financial Instrument / Account"
        GENL    "General Information"
        LINK    "Linkages"
        REAS    "Reason"
        SETDET  "Settlement Details"
        SETPRTY "Settlement Parties"
        SETTRAN "Settlement Transaction Details"
        STAT    "Status"
        TRADDET "Trade Details"
    }

    if {[info exists labels($qualifier)]} {
        return $labels($qualifier)
    }

    return ""
}

proc qualifierLabel {tag qualifier} {
    set key "$tag:$qualifier"

    array set labels {
        19A:SETT  "Settlement Amount"
        20C:RELA  "Related Reference"
        20C:SEME  "Sender's Message Reference"
        22F:SETR  "Settlement Transaction Type"
        22H:PAYM  "Payment Indicator"
        22H:REDE  "Receive/Deliver Indicator"
        24B:PEND  "Pending Reason"
        25D:SETT  "Settlement Status"
        36B:SETT  "Settlement Quantity"
        70D:REAS  "Reason Narrative"
        95P:PSET  "Place of Settlement"
        97A:SAFE  "Safekeeping Account"
        98A:PREP  "Preparation Date"
        98A:SETT  "Settlement Date"
        98A:TRAD  "Trade Date"
        98C:PREP  "Preparation Date/Time"
    }

    if {[info exists labels($key)]} {
        return $labels($key)
    }

    return ""
}

proc enrichField {mt tag value} {
    set field [dict create \
        tag $tag \
        label [fieldLabel $mt $tag] \
        value $value]

    if {$tag eq "16R" || $tag eq "16S"} {
        set qualifier [string trim $value]
        dict set field qualifier $qualifier

        set qlabel [sequenceLabel $qualifier]
        if {$qlabel ne ""} {
            dict set field qualifierLabel $qlabel
        }

        return $field
    }

    if {[regexp {^:([A-Z0-9]{4})//(.*)$} $value -> qualifier content]} {
        dict set field qualifier $qualifier
        dict set field content $content

        set qlabel [qualifierLabel $tag $qualifier]
        if {$qlabel ne ""} {
            dict set field qualifierLabel $qlabel
        }
    }

    if {$tag eq "35B"} {
        set firstLine [lindex [split $value "\n"] 0]
        if {[regexp {^(ISIN|CUSIP|SEDOL)\s+(.+)$} $firstLine -> scheme code]} {
            dict set field identifierScheme $scheme
            dict set field identifierCode $code
        }
    }

    return $field
}

# ----------------------------------------------------------------------
# Clean block 4 text.
#
# SWIFT text block often starts with a newline and ends with a line
# containing "-".
# ----------------------------------------------------------------------

proc cleanTextBlock {text} {
    regsub -all "\r\n" $text "\n" text
    regsub -all "\r" $text "\n" text

    set text [string trim $text "\n"]

    # Remove final block terminator "-" if present.
    if {[regexp {(.*)\n-$} $text -> body]} {
        set text $body
    } elseif {$text ne "" && [string index $text end] eq "-"} {
        set text [string range $text 0 end-1]
        set text [string trimright $text "\n"]
    }

    return $text
}

# ----------------------------------------------------------------------
# Parse block 4 fields.
#
# Returns list of dicts:
#
#   tag    20
#   label  Transaction Reference Number
#   value  ABC123
#
# Handles multiline values.
# ----------------------------------------------------------------------

proc parseTextBlockFields {text mt} {
    set text [cleanTextBlock $text]
    set lines [split $text "\n"]

    set fields {}
    set currentTag ""
    set currentValue ""

    foreach line $lines {
        if {[regexp {^:([0-9][0-9][0-9]?[A-Z]?):(.*)$} $line -> tag value]} {
            if {$currentTag ne ""} {
                lappend fields [enrichField $mt $currentTag $currentValue]
            }

            set currentTag $tag
            set currentValue $value
        } else {
            if {$currentTag ne ""} {
                append currentValue "\n" $line
            }
        }
    }

    if {$currentTag ne ""} {
        lappend fields [enrichField $mt $currentTag $currentValue]
    }

    return $fields
}

proc parseSecuritiesStructure {fields} {
    set root [dict create kind root qualifier TEXT label "Text Block" items {}]
    set stack [list $root]

    foreach field $fields {
        set tag [dict get $field tag]

        if {$tag eq "16R"} {
            if {[dict exists $field qualifier]} {
                set qualifier [dict get $field qualifier]
            } else {
                set qualifier [string trim [dict get $field value]]
            }

            set node [dict create \
                kind sequence \
                qualifier $qualifier \
                label [sequenceLabel $qualifier] \
                items {}]

            set parent [lindex $stack end]
            dict lappend parent items $node
            lset stack end $parent
            lappend stack $node
            continue
        }

        if {$tag eq "16S"} {
            if {[llength $stack] > 1} {
                set top [lindex $stack end]
                set expected [dict get $top qualifier]
                set actual [string trim [dict get $field value]]

                if {$expected eq $actual} {
                    set completed [lindex $stack end]
                    set stack [lrange $stack 0 end-1]
                    set parent [lindex $stack end]
                    set parentItems [dict get $parent items]
                    set parentItems [lreplace $parentItems end end $completed]
                    dict set parent items $parentItems
                    lset stack end $parent
                    continue
                }
            }
        }

        set current [lindex $stack end]
        dict lappend current items $field
        lset stack end $current
    }

    while {[llength $stack] > 1} {
        set completed [lindex $stack end]
        set stack [lrange $stack 0 end-1]
        set parent [lindex $stack end]
        set parentItems [dict get $parent items]
        set parentItems [lreplace $parentItems end end $completed]
        dict set parent items $parentItems
        lset stack end $parent
    }

    return [lindex $stack 0]
}

proc jsonAppendFieldProperties {field indentVar outVar} {
    upvar 1 $indentVar indent
    upvar 1 $outVar out

    foreach key {tag label value qualifier qualifierLabel content identifierScheme identifierCode} {
        if {[dict exists $field $key]} {
            append out "${indent}\"[jsonEscape $key]\": \"[jsonEscape [dict get $field $key]]\""
            append out ",\n"
        }
    }
}

proc jsonTrimTrailingComma {text} {
    regsub {,\n$} $text "\n" text
    return $text
}

proc jsonStructureNode {node indent} {
    set pad [spaces $indent]
    set inner [spaces [expr {$indent + 2}]]
    set out $pad
    append out "\{\n"

    if {[dict exists $node kind] && [dict get $node kind] eq "sequence"} {
        append out "${inner}\"kind\": \"sequence\",\n"
        append out "${inner}\"qualifier\": \"[jsonEscape [dict get $node qualifier]]\""

        if {[dict exists $node label] && [dict get $node label] ne ""} {
            append out ",\n"
            append out "${inner}\"label\": \"[jsonEscape [dict get $node label]]\""
        }

        append out ",\n"
        append out "${inner}\"items\": \[\n"

        set items [dict get $node items]
        set count [llength $items]
        set idx 0
        foreach item $items {
            incr idx
            append out [jsonStructureNode $item [expr {$indent + 4}]]
            if {$idx < $count} {
                append out ","
            }
            append out "\n"
        }

        append out "${inner}\]\n"
        append out $pad
        append out "\}"
        return $out
    }

    append out "${inner}\"kind\": \"field\",\n"
    jsonAppendFieldProperties $node inner out
    set out [jsonTrimTrailingComma $out]
    append out $pad
    append out "\}"
    return $out
}

proc jsonStructureItems {items indent} {
    set pad [spaces $indent]
    set out "\[\n"
    set count [llength $items]
    set idx 0

    foreach item $items {
        incr idx
        append out [jsonStructureNode $item [expr {$indent + 2}]]
        if {$idx < $count} {
            append out ","
        }
        append out "\n"
    }

    append out "${pad}\]"
    return $out
}

proc xmlFieldExtraAttributes {field} {
    set out ""
    foreach key {label qualifier qualifierLabel content identifierScheme identifierCode} {
        if {[dict exists $field $key] && [dict get $field $key] ne ""} {
            append out " $key=\"[xmlEscape [dict get $field $key]]\""
        }
    }
    return $out
}

proc xmlStructureNode {node indent} {
    set pad [spaces $indent]

    if {[dict exists $node kind] && [dict get $node kind] eq "sequence"} {
        set out "${pad}<sequence qualifier=\"[xmlEscape [dict get $node qualifier]]\""
        if {[dict exists $node label] && [dict get $node label] ne ""} {
            append out " label=\"[xmlEscape [dict get $node label]]\""
        }
        append out ">\n"

        foreach item [dict get $node items] {
            append out [xmlStructureNode $item [expr {$indent + 2}]]
        }

        append out "${pad}</sequence>\n"
        return $out
    }

    set out "${pad}<field tag=\"[xmlEscape [dict get $node tag]]\""
    append out [xmlFieldExtraAttributes $node]
    append out ">"
    append out [xmlEscape [dict get $node value]]
    append out "</field>\n"
    return $out
}

# ----------------------------------------------------------------------
# Parse nested trailer/user-header subblocks such as:
#
#   {CHK:ABCDEF123456}{TNG:}
#
# Returns list of dicts:
#   key CHK
#   value ABCDEF123456
# ----------------------------------------------------------------------

proc parseNestedKeyBlocks {text} {
    set result {}
    set len [string length $text]
    set depth 0
    set start -1

    for {set i 0} {$i < $len} {incr i} {
        set ch [string index $text $i]

        if {$ch eq "\{"} {
            if {$depth == 0} {
                set start $i
            }
            incr depth
        } elseif {$ch eq "\}"} {
            if {$depth > 0} {
                incr depth -1

                if {$depth == 0 && $start >= 0} {
                    set raw [string range $text [expr {$start + 1}] [expr {$i - 1}]]

                    if {[regexp {^([^:]+):(.*)$} $raw -> key value]} {
                        lappend result [dict create key $key value $value]
                    }

                    set start -1
                }
            }
        }
    }

    return $result
}

# ----------------------------------------------------------------------
# Convert parsed message to JSON
# ----------------------------------------------------------------------

proc emitJson {blocks} {
    set mt [getMessageType $blocks]

    set out "{\n"
    append out "  \"messageType\": \"[jsonEscape $mt]\",\n"
    append out "  \"blocks\": \[\n"

    set blockCount [llength $blocks]
    set bi 0

    foreach block $blocks {
        incr bi

        set type [dict get $block type]
        set text [dict get $block text]
        set name [blockName $type]

        append out "    {\n"
        append out "      \"type\": \"[jsonEscape $type]\",\n"
        append out "      \"name\": \"[jsonEscape $name]\""

        if {$type eq "4"} {
            set fields [parseTextBlockFields $text $mt]

            append out ",\n"
            append out "      \"fields\": \[\n"

            set fc [llength $fields]
            set fi 0

            foreach field $fields {
                incr fi

                set tag [dict get $field tag]
                set label [dict get $field label]
                set value [dict get $field value]

                append out "        {\n"
                append out "          \"tag\": \"[jsonEscape $tag]\",\n"
                append out "          \"label\": \"[jsonEscape $label]\",\n"
                append out "          \"value\": \"[jsonEscape $value]\"\n"
                append out "        }"

                if {$fi < $fc} {
                    append out ","
                }

                append out "\n"
            }

            append out "      ]"

            if {[isSecuritiesMessageType $mt]} {
                set structure [parseSecuritiesStructure $fields]
                append out ",\n"
                append out "      \"structure\": "
                append out [jsonStructureItems [dict get $structure items] 6]
                append out "\n"
            } else {
                append out "\n"
            }
        } elseif {$type eq "3" || $type eq "5"} {
            set subblocks [parseNestedKeyBlocks $text]

            if {[llength $subblocks] > 0} {
                append out ",\n"
                append out "      \"subblocks\": \[\n"

                set sc [llength $subblocks]
                set si 0

                foreach sb $subblocks {
                    incr si

                    append out "        {\n"
                    append out "          \"key\": \"[jsonEscape [dict get $sb key]]\",\n"
                    append out "          \"value\": \"[jsonEscape [dict get $sb value]]\"\n"
                    append out "        }"

                    if {$si < $sc} {
                        append out ","
                    }

                    append out "\n"
                }

                append out "      ]\n"
            } else {
                append out ",\n"
                append out "      \"raw\": \"[jsonEscape $text]\"\n"
            }
        } else {
            append out ",\n"
            append out "      \"raw\": \"[jsonEscape $text]\"\n"
        }

        append out "    }"

        if {$bi < $blockCount} {
            append out ","
        }

        append out "\n"
    }

    append out "  \]\n"
    append out "}\n"

    return $out
}

# ----------------------------------------------------------------------
# Convert parsed message to XML
# ----------------------------------------------------------------------

proc emitXml {blocks} {
    set mt [getMessageType $blocks]

    set out ""
    append out "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    append out "<swiftMessage"

    if {$mt ne ""} {
        append out " type=\"[xmlEscape $mt]\""
    }

    append out ">\n"

    foreach block $blocks {
        set type [dict get $block type]
        set text [dict get $block text]
        set name [blockName $type]

        append out "  <block type=\"[xmlEscape $type]\" name=\"[xmlEscape $name]\">\n"

        if {$type eq "4"} {
            set fields [parseTextBlockFields $text $mt]

            foreach field $fields {
                set tag [dict get $field tag]
                set label [dict get $field label]
                set value [dict get $field value]

                append out "    <field tag=\"[xmlEscape $tag]\""

                if {$label ne ""} {
                    append out " label=\"[xmlEscape $label]\""
                }

                append out ">"
                append out [xmlEscape $value]
                append out "</field>\n"
            }

            if {[isSecuritiesMessageType $mt]} {
                set structure [parseSecuritiesStructure $fields]
                append out "    <structure>\n"
                foreach item [dict get $structure items] {
                    append out [xmlStructureNode $item 6]
                }
                append out "    </structure>\n"
            }
        } elseif {$type eq "3" || $type eq "5"} {
            set subblocks [parseNestedKeyBlocks $text]

            if {[llength $subblocks] > 0} {
                foreach sb $subblocks {
                    append out "    <subblock key=\"[xmlEscape [dict get $sb key]]\">"
                    append out [xmlEscape [dict get $sb value]]
                    append out "</subblock>\n"
                }
            } else {
                append out "    <raw>[xmlEscape $text]</raw>\n"
            }
        } else {
            append out "    <raw>[xmlEscape $text]</raw>\n"
        }

        append out "  </block>\n"
    }

    append out "</swiftMessage>\n"

    return $out
}

# ----------------------------------------------------------------------
# CLI argument parsing
# ----------------------------------------------------------------------

proc usage {} {
    puts stderr "Usage:"
    puts stderr "  tclsh plugin_swift.tcl ?-format json|xml? ?message-file?"
    puts stderr ""
    puts stderr "Examples:"
    puts stderr "  tclsh plugin_swift.tcl -format json mt940.txt"
    puts stderr "  tclsh plugin_swift.tcl -format xml mt910.txt"
    puts stderr "  cat mt940.txt | tclsh plugin_swift.tcl -format json"
    exit 1
}

proc main {argv} {
    set format "json"
    set filename ""

    set i 0
    set argc [llength $argv]

    while {$i < $argc} {
        set arg [lindex $argv $i]

        switch -- $arg {
            -format {
                incr i

                if {$i >= $argc} {
                    usage
                }

                set format [string tolower [lindex $argv $i]]

                if {$format ne "json" && $format ne "xml"} {
                    usage
                }
            }

            -h -
            --help {
                usage
            }

            default {
                if {$filename eq ""} {
                    set filename $arg
                } else {
                    usage
                }
            }
        }

        incr i
    }

    set msg [readAll $filename]
    set blocks [parseTopLevelBlocks $msg]

    if {[llength $blocks] == 0} {
        puts stderr "No SWIFT blocks found."
        exit 2
    }

    if {$format eq "json"} {
        puts -nonewline [emitJson $blocks]
    } else {
        puts -nonewline [emitXml $blocks]
    }
}

#main $argv

proc swift_to_json {} {
   set msg [clipboard get];
   set blocks [parseTopLevelBlocks $msg]

    if {[llength $blocks] == 0} {
        tk_messageBox -message "No SWIFT blocks found."
        return
    }
	[editor] insert end "\n";
	[editor] insert end [emitJson $blocks];
}
	
proc swift_to_xml {} {
   set msg [clipboard get];
   set blocks [parseTopLevelBlocks $msg]

    if {[llength $blocks] == 0} {
        tk_messageBox -message "No SWIFT blocks found."
        return
    }
	[editor] insert end "\n";
	[editor] insert end [emitXml $blocks];
}
