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
mkdir -p "$out/real/locked" "$out/tmp/t" && echo old >"$out/real/a.txt" && echo k >"$out/real/locked/k.txt"
chmod 555 "$out/real/locked" && ln -s "$out/real" "$out/link"
expect linked-folder 0 'Survived 5 kills' --in "$out/link" --kills 5 -- 'sleep 0.02; echo new > t; mv t a.txt' &
expect home 2 'your home folder' --in "$HOME/." -- true &
expect above-home 2 'your home folder' --in / -- true &
TMPDIR="$out/tmp/t" expect temp-inside 2 'contains the temporary folder' --in "$out/tmp" -- true &
expect failing 2 'fails even when nobody kills it' --in half -- 'exit 3' &
expect no-change 2 'changes nothing' --in half -- true &
wait
# Kill rasputin itself. The next run must clean up what it left.
mkdir "$out/own"
TMPDIR="$out/own" "$bin" --in half -- 'sleep 5; mv a.txt d.txt' >/dev/null 2>&1 &
victim=$!
sleep 0.7
left=$(ls "$out/own" | wc -l)
kill -9 $victim; wait $victim 2>/dev/null
TMPDIR="$out/own" "$bin" --in half --kills 1 -- 'mv a.txt d.txt' >/dev/null 2>&1
if [ "$left" -eq 1 ] && [ -z "$(ls "$out/own")" ]; then echo "ok    cleans up after a killed run"; else echo "FAIL  left $(ls "$out/own")"; fi
if [ "$(cat "$out/real/a.txt")" = old ]; then echo "ok    a linked folder is copied, not used"; else echo "FAIL  the real folder behind a link was changed"; fi
lines=$(wc -l <"$out/escaped" 2>/dev/null || echo 0)
# The clean runs do not kill it, so exactly two lines are allowed.
if [ "$lines" -eq 2 ]; then echo "ok    background children are killed"; else echo "FAIL  background children wrote $lines lines, wanted 2"; fi
if [ "$before" = "$(find . -type f -exec cksum {} + | sort)" ]; then echo "ok    originals untouched"; else echo "FAIL  originals changed"; fi
