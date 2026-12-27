# The smallest 64-bit integer divided by -1 does not fit in 64 bits, and the
# x86-64 division instruction raises an error that kills the process.
plan(18);

my int $smallest  := nqp::bitshiftl_i(1, 63);
my int $minus_one := -1;
my int $zero      := 0;
my int $seven     := 7;

is(nqp::div_i($smallest, $minus_one), $smallest, 'div_i wraps for the smallest integer and -1');
is(nqp::div_i($seven, $minus_one), -7, 'div_i negates a positive integer for -1');
is(nqp::div_i($minus_one, $minus_one), 1, 'div_i of -1 and -1 is 1');
is(nqp::mod_i($smallest, $minus_one), 0, 'mod_i is 0 for the smallest integer and -1');
is(nqp::mod_i($seven, $minus_one), 0, 'mod_i is 0 for a positive integer and -1');

# In a sub of its own, since the JIT does not compile lcm_i. In the mainline it
# would keep the calls below out of the JIT.
sub test-lcm() {
    is(nqp::lcm_i($smallest, $minus_one), $smallest, 'lcm_i wraps for the smallest integer and -1');
    is(nqp::lcm_i($minus_one, $smallest), $smallest, 'lcm_i wraps for -1 and the smallest integer');
    is(nqp::lcm_i($zero, $zero), 0, 'lcm_i of 0 and 0 is 0');
    is(nqp::lcm_i($zero, $seven), 0, 'lcm_i of 0 and a positive integer is 0');
    is(nqp::lcm_i($seven, $zero), 0, 'lcm_i of a positive integer and 0 is 0');
}
test-lcm();

sub divide(int $numerator, int $denominator) { nqp::div_i($numerator, $denominator) }
sub modulo(int $numerator, int $denominator) { nqp::mod_i($numerator, $denominator) }

# The calls below pass variables, as these do. MoarVM compiles separately for
# literal arguments.
my int $minus_seven := -7;
my int $two         := 2;
my int $calls       := 0;
while $calls < 10000 {
    divide($seven, $two);
    modulo($seven, $two);
    $calls := $calls + 1;
}

is(divide($smallest, $minus_one), $smallest, 'JIT-compiled div_i wraps for the smallest integer and -1');
is(divide($seven, $minus_one), -7, 'JIT-compiled div_i negates a positive integer for -1');
is(divide($minus_seven, $two), -4, 'JIT-compiled div_i rounds down');
is(modulo($smallest, $minus_one), 0, 'JIT-compiled mod_i is 0 for the smallest integer and -1');
is(modulo($seven, $minus_one), 0, 'JIT-compiled mod_i is 0 for a positive integer and -1');
is(modulo($minus_seven, $two), -1, 'JIT-compiled mod_i keeps the sign of the numerator');
dies-ok({ divide($seven, $zero) }, 'JIT-compiled div_i refuses a zero denominator');
dies-ok({ modulo($seven, $zero) }, 'JIT-compiled mod_i refuses a zero denominator');
