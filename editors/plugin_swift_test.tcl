# Spectral's plugin discovery also matches this standalone test runner.
if {![info exists ::argv0] || [file normalize [info script]] ne [file normalize $::argv0]} {
    return
}

source ./plugin_swift.tcl

proc assertTrue {condition message} {
    if {![uplevel 1 [list expr $condition]]} {
        error $message
    }
}

proc readFile {path} {
    set fh [open $path r]
    set data [read $fh]
    close $fh
    return $data
}

proc parseSample {path} {
    set blocks [parseTopLevelBlocks [readFile $path]]
    assertTrue {[llength $blocks] > 0} "No blocks parsed for $path"
    return $blocks
}

proc block4Fields {blocks} {
    foreach block $blocks {
        if {[dict get $block type] eq "4"} {
            return [parseTextBlockFields [dict get $block text] [getMessageType $blocks]]
        }
    }
    return {}
}

proc findFieldByTagAndQualifier {fields tag qualifier} {
    foreach field $fields {
        if {[dict get $field tag] eq $tag && [dict exists $field qualifier] && [dict get $field qualifier] eq $qualifier} {
            return $field
        }
    }
    return ""
}

proc structureHasSequence {node qualifier} {
    if {[dict exists $node kind] && [dict get $node kind] eq "sequence" && [dict get $node qualifier] eq $qualifier} {
        return 1
    }

    if {[dict exists $node items]} {
        foreach item [dict get $node items] {
            if {[structureHasSequence $item $qualifier]} {
                return 1
            }
        }
    }

    return 0
}

proc runTests {} {
    set mt940 [parseSample ./swift_sample/MT940_customer_statement.txt]
    assertTrue {[getMessageType $mt940] eq "MT940"} "MT940 type detection failed"
    set mt940json [emitJson $mt940]
    assertTrue {[string first "\"messageType\": \"MT940\"" $mt940json] >= 0} "MT940 JSON messageType missing"

    set mt540 [parseSample ./swift_sample/MT540_receive_free.txt]
    set mt540fields [block4Fields $mt540]
    assertTrue {[llength $mt540fields] >= 8} "MT540 field parsing too small"
    set seme [findFieldByTagAndQualifier $mt540fields 20C SEME]
    assertTrue {$seme ne ""} "MT540 SEME reference not parsed"
    assertTrue {[dict get $seme content] eq "SETT540REF001"} "MT540 SEME content wrong"
    set qty [findFieldByTagAndQualifier $mt540fields 36B SETT]
    assertTrue {$qty ne ""} "MT540 settlement quantity not parsed"

    set mt540struct [parseSecuritiesStructure $mt540fields]
    assertTrue {[structureHasSequence $mt540struct GENL]} "MT540 GENL sequence missing"
    assertTrue {[structureHasSequence $mt540struct TRADDET]} "MT540 TRADDET sequence missing"
    assertTrue {[structureHasSequence $mt540struct FIAC]} "MT540 FIAC sequence missing"
    assertTrue {[structureHasSequence $mt540struct SETPRTY]} "MT540 SETPRTY sequence missing"

    set mt548 [parseSample ./swift_sample/MT548_status_pending_001.fin]
    assertTrue {[getMessageType $mt548] eq "MT548"} "MT548 type detection failed"
    set mt548fields [block4Fields $mt548]
    set statusField [findFieldByTagAndQualifier $mt548fields 25D SETT]
    assertTrue {$statusField ne ""} "MT548 status field missing"
    assertTrue {[dict get $statusField content] eq "PEND"} "MT548 status content wrong"
    set reasonField [findFieldByTagAndQualifier $mt548fields 24B PEND]
    assertTrue {$reasonField ne ""} "MT548 pending reason field missing"
    set narrativeField [findFieldByTagAndQualifier $mt548fields 70D REAS]
    assertTrue {$narrativeField ne ""} "MT548 reason narrative missing"

    set mt54x [parseSample ./swift_sample/MT54X_generic_parser_case_001.fin]
    assertTrue {[getMessageType $mt54x] eq "MT54X"} "MT54X type detection failed"
    set mt54xjson [emitJson $mt54x]
    assertTrue {[string first "\"structure\"" $mt54xjson] >= 0} "MT54X structured JSON missing"
    assertTrue {[string first "\"qualifier\": \"SETDET\"" $mt54xjson] >= 0} "MT54X SETDET sequence missing in JSON"

    set mt54y [parseSample ./swift_sample/MT54Y_generic_parser_case_001.fin]
    assertTrue {[getMessageType $mt54y] eq "MT54Y"} "MT54Y type detection failed"
    set mt54yxml [emitXml $mt54y]
    assertTrue {[string first "<structure>" $mt54yxml] >= 0} "MT54Y XML structure missing"
    assertTrue {[string first "qualifier=\"SETDET\"" $mt54yxml] >= 0} "MT54Y XML SETDET sequence missing"
}

runTests
puts "plugin_swift tests passed"
