#!/bin/sh
# Full test suite for codexion.  usage: sh tests/test_all.sh [quick]
# Run from the project root.  "quick" skips stress/sanitizer sections.
BIN=./codexion
PASS=0; FAIL=0
QUICK=$1
ok()   { PASS=$((PASS+1)); printf '  [ OK ] %s\n' "$1"; }
ko()   { FAIL=$((FAIL+1)); printf '  [FAIL] %s\n' "$1"; }
sec()  { printf '\n=== %s ===\n' "$1"; }

# expect_invalid <args...>: must exit 1, print nothing on stdout
expect_invalid() {
	out=$(timeout 5 $BIN "$@" 2>/dev/null); rc=$?
	if [ $rc -eq 1 ] && [ -z "$out" ]; then ok "invalid: $*"; else ko "invalid accepted (rc=$rc): $*"; fi
}
# expect_ok <bin> <args...>: no burnout, all compiles reached, log valid
expect_ok() {
	b=$1; shift
	out=$(timeout 60 $b "$@" 2>&1); rc=$?
	res=$(printf '%s\n' "$out" | python3 tests/check_log.py "$@" 2>&1 | tail -1)
	if [ $rc -eq 0 ] && [ "$res" = "OK" ] && ! printf '%s' "$out" | grep -q "burned out"
	then ok "no burnout: $*"; else ko "expected clean run (rc=$rc, $res): $*"; fi
}
# expect_burn <args...>: burnout must happen, be last line, be precise
expect_burn() {
	out=$(timeout 60 $BIN "$@" 2>&1); rc=$?
	res=$(printf '%s\n' "$out" | python3 tests/check_log.py "$@" 2>&1 | tail -1)
	if [ $rc -eq 0 ] && [ "$res" = "OK" ] && printf '%s' "$out" | tail -1 | grep -q "burned out"
	then ok "burnout: $*"; else ko "expected burnout (rc=$rc, $res): $*"; fi
}
# expect_valid <args...>: log must be valid whatever the outcome
expect_valid() {
	b=$1; shift
	out=$(timeout 60 $b "$@" 2>&1)
	res=$(printf '%s\n' "$out" | python3 tests/check_log.py "$@" 2>&1 | tail -1)
	if [ "$res" = "OK" ]; then ok "valid log: $*"; else ko "$res : $*"; fi
}

sec "1. Build / Makefile"
make fclean >/dev/null 2>&1
make >/dev/null 2>&1 && ok "make builds (-Wall -Wextra -Werror)" || ko "make failed"
[ -x $BIN ] && ok "binary named codexion" || ko "no binary"
[ "$(make 2>&1 | grep -c 'Nothing to be done')" = 1 ] && ok "no relink" || ko "relinks"
make clean >/dev/null; [ ! -d obj ] && [ -x $BIN ] && ok "make clean" || ko "make clean"
make fclean >/dev/null; [ ! -e $BIN ] && ok "make fclean" || ko "make fclean"
make re >/dev/null 2>&1 && [ -x $BIN ] && ok "make re" || ko "make re"
grep -q -- '-Wall -Wextra -Werror' Makefile && grep -q -- '-pthread' Makefile && ok "flags present" || ko "flags"
grep -nE '^\s*(int|long|char|t_\w+)\s+g_' src/*.c include/*.h >/dev/null && ko "global variable found" || ok "no global variables"
for f in $(grep -hoE '\b(printf|fprintf|usleep|write|malloc|free|strcmp|strlen|atoi|memset|pthread_\w+|gettimeofday|clock_gettime)\b' src/*.c | sort -u); do :; done
syms=$(nm -u $BIN 2>/dev/null | grep -E 'fwrite|printf|puts|putchar|fflush|exit|calloc|realloc|memcpy|strdup| sleep@|nanosleep')
[ -z "$syms" ] && ok "binary imports no unlisted libc function (nm -u)" || ko "nm -u: $syms"
if [ -f tests/heap_test.c ]; then
cc -Wall -Wextra -Werror -Iinclude tests/heap_test.c src/heap.c src/heap_utils.c -o /tmp/heap_test 2>/dev/null
[ "$(/tmp/heap_test | sed -n 1p | grep -c 'id=9 id=1 id=2 id=3 id=4 id=5')" = 1 ] && ok "EDF tie-break: lower coder_id first" || ko "EDF tie-break"
fi
bad=$(grep -hoE '\b(fflush|exit|calloc|sleep|snprintf|sprintf|memcpy|strdup|puts|putchar|calloc|realloc|nanosleep|atoll|strtol|usleep_r)\(' src/*.c | sort -u)
[ -z "$bad" ] && ok "only allowed external functions" || ko "forbidden functions: $bad"

sec "2. Invalid arguments (must reject, rc=1, nothing on stdout)"
expect_invalid
expect_invalid 5 800 200 200 200 3 0
expect_invalid 5 800 200 200 200 3 0 fifo extra
expect_invalid 5 800 200 200 200 3 0 abc
expect_invalid 5 800 200 200 200 3 0 FIFO
expect_invalid 5 800 200 200 200 3 0 ""
expect_invalid -5 800 200 200 200 3 0 fifo
expect_invalid 5 -800 200 200 200 3 0 fifo
expect_invalid 5 800 -1 200 200 3 0 fifo
expect_invalid 5 800 200 -1 200 3 0 fifo
expect_invalid 5 800 200 200 -1 3 0 fifo
expect_invalid 5 800 200 200 200 -3 0 fifo
expect_invalid 5 800 200 200 200 3 -1 fifo
expect_invalid 5.5 800 200 200 200 3 0 fifo
expect_invalid 5 8.5 200 200 200 3 0 fifo
expect_invalid 5 800 2e2 200 200 3 0 fifo
expect_invalid abc 800 200 200 200 3 0 fifo
expect_invalid 5 800 200 200 200 3 0x1 fifo
expect_invalid "" 800 200 200 200 3 0 fifo
expect_invalid +5 800 200 200 200 3 0 fifo
expect_invalid " 5" 800 200 200 200 3 0 fifo
expect_invalid 0 800 200 200 200 3 0 fifo
expect_invalid 5 0 200 200 200 3 0 fifo
expect_invalid 5 800 200 200 200 0 0 fifo
expect_invalid 99999999999 800 200 200 200 3 0 fifo
expect_invalid 5 2147483648 200 200 200 3 0 fifo
expect_invalid 2001 800 200 200 200 3 0 fifo

sec "3. Valid edge arguments"
expect_valid $BIN 1 200 100 100 100 1 0 fifo
expect_valid $BIN 2 400 50 0 0 3 0 edf
expect_valid $BIN 3 600 50 0 0 3 0 fifo
expect_valid $BIN 4 800 20 0 0 5 0 edf
expect_valid $BIN 5 2147483647 10 10 10 2 0 edf
expect_valid $BIN 5 800 10 10 10 2 2147483647 fifo

sec "4. Single coder"
expect_burn 1 800 200 200 200 3 0 fifo
expect_burn 1 800 200 200 200 3 0 edf
expect_burn 1 100 10 10 10 1 0 fifo
expect_burn 1 1 10 10 10 1 0 edf

sec "5. Must NOT burn out (feasible parameters)"
for p in fifo edf; do
	expect_ok $BIN 2 500 100 50 50 5 0 $p
	expect_ok $BIN 3 700 100 50 50 5 0 $p
	expect_ok $BIN 4 800 150 100 100 6 0 $p
	expect_ok $BIN 5 800 200 200 200 7 0 $p
	expect_ok $BIN 5 900 100 100 100 8 20 $p
	expect_ok $BIN 6 900 100 100 100 6 0 $p
	expect_ok $BIN 7 1000 100 100 100 5 0 $p
	expect_ok $BIN 8 1000 100 100 100 6 10 $p
	expect_ok $BIN 10 1200 100 100 100 5 0 $p
	expect_ok $BIN 31 2000 50 50 50 4 0 $p
	expect_ok $BIN 50 1500 50 50 50 5 5 $p
	expect_ok $BIN 100 3000 50 50 50 3 0 $p
	expect_ok $BIN 200 4000 50 50 50 3 0 $p
done

sec "6. MUST burn out (infeasible parameters)"
for p in fifo edf; do
	expect_burn 2 100 100 100 100 5 0 $p
	expect_burn 4 310 200 100 100 5 0 $p
	expect_burn 5 300 200 200 200 5 0 $p
	expect_burn 3 250 200 100 100 5 0 $p
	expect_burn 10 200 150 100 100 5 0 $p
	expect_burn 2 300 100 100 100 5 500 $p
done

sec "7. Borderline parameters (outcome free, log must stay valid)"
for p in fifo edf; do
	expect_valid $BIN 4 410 200 200 200 10 0 $p
	expect_valid $BIN 2 150 100 100 100 5 0 $p
	expect_valid $BIN 5 610 200 100 100 6 0 $p
	expect_valid $BIN 3 400 100 100 100 6 50 $p
done

sec "8. Cooldown"
expect_ok $BIN 2 1000 100 50 50 4 100 edf
expect_ok $BIN 4 1500 100 100 100 5 50 fifo
expect_burn 2 250 100 100 100 5 400 edf

sec "9. Burnout precision under CPU load (log within 10 ms)"
pids=""; for i in 1 2 3 4; do yes >/dev/null & pids="$pids $!"; done
expect_burn 1 500 100 100 100 3 0 fifo
expect_burn 4 310 200 100 100 5 0 edf
expect_burn 10 200 150 100 100 5 0 fifo
kill $pids 2>/dev/null; wait $pids 2>/dev/null

if [ "$QUICK" != "quick" ]; then
sec "10. Stress: 10 repeated runs of fragile configs"
bad=0
for i in $(seq 10); do
	for p in fifo edf; do
		out=$(timeout 30 $BIN 5 800 200 200 200 4 0 $p 2>&1)
		r=$(printf '%s\n' "$out" | python3 tests/check_log.py 5 800 200 200 200 4 0 2>&1 | tail -1)
		[ "$r" = "OK" ] || { bad=$((bad+1)); echo "    run $i $p: $r"; }
		out=$(timeout 30 $BIN 4 410 200 200 200 8 0 $p 2>&1)
		r=$(printf '%s\n' "$out" | python3 tests/check_log.py 4 410 200 200 200 8 0 2>&1 | tail -1)
		[ "$r" = "OK" ] || { bad=$((bad+1)); echo "    run $i $p(410): $r"; }
	done
done
[ $bad -eq 0 ] && ok "40 repeated runs, all logs valid" || ko "$bad invalid logs in stress"

sec "11. ThreadSanitizer (data races / lock-order)"
if gcc -g -fsanitize=thread -pthread -Iinclude src/*.c -o /tmp/cx_tsan 2>/dev/null; then
	for a in "5 800 200 200 200 4 0 edf" "5 800 200 200 200 4 0 fifo" "1 300 100 100 100 3 0 fifo" \
		"2 150 100 100 100 5 10 edf" "12 900 80 60 60 5 10 fifo" "4 310 200 100 100 5 0 edf"; do
		e=$(timeout 60 /tmp/cx_tsan $a 2>&1 >/dev/null)
		[ -z "$e" ] && ok "tsan clean: $a" || { ko "tsan: $a"; echo "$e" | head -8; }
	done
else echo "  (tsan not available, skipped)"; fi

sec "12. AddressSanitizer + UBSan + LeakSanitizer"
if gcc -g -fsanitize=address,undefined -pthread -Iinclude src/*.c -o /tmp/cx_asan 2>/dev/null; then
	for a in "5 800 200 200 200 4 0 edf" "1 300 100 100 100 3 0 fifo" "200 4000 50 50 50 2 0 fifo" \
		"3 250 200 100 100 5 0 edf"; do
		e=$(timeout 60 /tmp/cx_asan $a 2>&1 >/dev/null)
		[ -z "$e" ] && ok "asan clean: $a" || { ko "asan: $a"; echo "$e" | head -8; }
	done
	e=$(/tmp/cx_asan 5 -1 200 200 200 3 0 fifo 2>&1 >/dev/null | grep -c Sanitizer)
	[ "$e" = 0 ] && ok "asan clean on invalid args" || ko "asan on invalid args"
else echo "  (asan not available, skipped)"; fi

sec "13. Valgrind (if installed)"
if command -v valgrind >/dev/null; then
	for a in "5 2000 200 200 200 2 0 edf" "1 300 100 100 100 3 0 fifo" "3 1500 100 100 100 2 0 fifo"; do
		valgrind -q --leak-check=full --show-leak-kinds=all --error-exitcode=42 $BIN $a >/dev/null 2>/tmp/vg.txt
		[ $? -ne 42 ] && ok "valgrind memcheck: $a" || { ko "valgrind: $a"; head -8 /tmp/vg.txt; }
		for t in helgrind drd; do
			valgrind -q --tool=$t --error-exitcode=42 $BIN $a >/dev/null 2>/tmp/vg.txt
			[ $? -ne 42 ] && ok "valgrind $t: $a" || { ko "valgrind $t: $a"; head -8 /tmp/vg.txt; }
		done
	done
else echo "  (valgrind not installed, skipped)"; fi

sec "14. Norminette (if installed)"
if command -v norminette >/dev/null; then
	norminette src include >/tmp/norm.txt 2>&1 && ok "norminette" || { ko "norminette"; grep -v ': OK' /tmp/norm.txt | head -20; }
else echo "  (norminette not installed, skipped)"; fi
fi

printf '\n========== PASSED: %d   FAILED: %d ==========\n' $PASS $FAIL
[ $FAIL -eq 0 ]
