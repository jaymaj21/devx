set fname [tk_getOpenFile];
console show;
set fp [open $fname r];
foreach {key value} [read $fp] {
    if {$key == "T"} {puts -nonewline $value;}
}
close $fp;

