# Transform only the local authorized block-design export, never a tracked source.
# The seven checked pin references reconcile the two recovered RTL interfaces.
proc adapt_integration {input output} {
    set h [open $input r]
    set content [read $h]
    close $h
    set replacements {
        balance_controller_0/balance balance_controller_0/balance_in
        binary_to_decimal_0/binary_num binary_to_decimal_0/binary_in
        binary_to_decimal_1/binary_num binary_to_decimal_1/binary_in
        binary_to_decimal_0/decade_digit binary_to_decimal_0/tens
        binary_to_decimal_1/decade_digit binary_to_decimal_1/tens
        binary_to_decimal_0/unit_digit binary_to_decimal_0/unit
        binary_to_decimal_1/unit_digit binary_to_decimal_1/unit
    }
    foreach {old new} $replacements {
        # Match complete get_bd_pins expressions, not net names or substrings.
        set old_expr "\[get_bd_pins $old\]"
        set new_expr "\[get_bd_pins $new\]"
        set count [expr {([string length $content] - [string length [string map [list $old_expr ""] $content]]) / [string length $old_expr]}]
        if {$count != 1} { error "Unexpected integration export: expected one $old_expr, found $count" }
        set content [string map [list $old_expr $new_expr] $content]
    }
    if {![info complete $content]} { error "Adapted Tcl is incomplete" }
    set h [open $output w]
    puts -nonewline $h $content
    close $h
}
