for f in a b c; do echo new > $f.tmp; sleep 0.02; mv $f.tmp $f.txt; done
