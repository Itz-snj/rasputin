#!/bin/sh
# End-to-end check: runs rasputin on programs whose right answer is known.
# Usage: ./check.sh [path to rasputin]
bin=${1:-./rasputin}
case $bin in /*) ;; *) bin=$PWD/$bin ;; esac
cd "$(dirname "$0")/examples" || exit 2
out=$(mktemp -d)
before=$(find . -type f -exec cksum {} + | sort)

expect() { # name, exit code, text that must appear, arguments...
    name=$1 code=$2 text=$3; shift 3
    "$bin" "$@" >"$out/$name" 2>&1
    got=$?
    if [ $got -eq "$code" ] && grep -q -- "$text" "$out/$name"; then echo "ok    $name"
    else echo "FAIL  $name (exit $got, wanted $code and '$text')"; cat "$out/$name"; fi
}

expect unsafe 1 'BROKEN  settings.json' --in unsafe -- python3 save.py &
expect safe 0 'Survived 40 kills' --in safe -- python3 save.py &
expect half 0 'Running it again finishes the job' --in half -- sh go.sh &
expect append 1 'does not repair it' --in append -- sh go.sh &
wait
expect recover 0 'RECOVERED  log.txt' --in append --recover 'printf "start\n" > log.txt' -- sh go.sh &
expect in-place 0 'AT RISK  a.txt' --in half --kills 1 -- 'sleep 0.1; echo new > a.txt' &
# A background child must die with the command. It would write outside the copy 0.6 s later.
expect children 0 'Survived 3 kills' --in half --kills 3 -- "(sleep 0.6; date >> $out/escaped) & sleep 0.3; mv a.txt d.txt" &
expect failing 2 'fails even when nobody kills it' --in half -- 'exit 3' &
expect no-change 2 'changes nothing' --in half -- true &
wait
sleep 0.7
lines=$(wc -l <"$out/escaped" 2>/dev/null || echo 0)
# The clean runs do not kill it, so exactly two lines are allowed.
if [ "$lines" -eq 2 ]; then echo "ok    background children are killed"; else echo "FAIL  background children wrote $lines lines, wanted 2"; fi
if [ "$before" = "$(find . -type f -exec cksum {} + | sort)" ]; then echo "ok    originals untouched"; else echo "FAIL  originals changed"; fi
