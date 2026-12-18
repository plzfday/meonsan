#!/bin/bash
# Usage: bench/run.sh [runs]. Interleaves every binary per round; prints median and range.
# Each meonsan run pops a real 20 s dialog (1 per round), so keep runs small.
set -euo pipefail
cd "$(dirname "$0")/.."
N=${1:-5}
B=build/bench; mkdir -p $B
clang -O2 bench/empty.c -o $B/empty-libsystem
clang -O2 bench/empty.c -framework IOKit -o $B/empty-iokit
clang -O2 bench/empty.c -framework CoreFoundation -framework IOKit -o $B/empty-cf-iokit
BINS=(build/meonsan $B/empty-cf-iokit $B/empty-iokit $B/empty-libsystem)
OUT=$B/raw.tsv; : > $OUT
for ((r = 0; r < N; r++)); do
  for b in "${BINS[@]}"; do
    log=$(/usr/bin/time -l "$b" 2>&1)
    rss=$(awk '/maximum resident/ {print $1}' <<<"$log")
    foot=$(awk '/peak memory footprint/ {print $1}' <<<"$log")
    ins=$(awk '/instructions retired/ {print $1}' <<<"$log")
    real=$(awk '/ real / {print $1}' <<<"$log")
    printf '%s\t%s\t%s\t%s\t%s\n' "$(basename $b)" "$rss" "$foot" "$ins" "$real" >> $OUT
  done
done
printf '%-16s %22s %22s %26s %16s\n' binary "max RSS KB med[min-max]" "footprint KB med[min-max]" "instr M med[min-max]" "real s med"
for b in "${BINS[@]}"; do
  n=$(basename $b)
  stat() { awk -F'\t' -v n="$n" -v c="$1" -v d="$2" '$1==n {print $c/d}' $OUT | sort -g | awk '{a[NR]=$1} END {printf "%.1f[%.1f-%.1f]", a[int((NR+1)/2)], a[1], a[NR]}'; }
  printf '%-16s %22s %22s %26s %16s\n' "$n" "$(stat 2 1024)" "$(stat 3 1024)" "$(stat 4 1000000)" "$(stat 5 1)"
done
