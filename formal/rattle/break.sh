#!/bin/bash
# Can the proof fail? Plants one mistake at a time and expects Rattle to refuse each one.
# Usage, in Linux or WSL:  RATTLE=/path/to/repository/rattle bash break.sh
cd "$(dirname "$0")"
rattle=${RATTLE:?set RATTLE to the rattle folder inside the Rattle repository}
keep=$(mktemp -d)
cp src/main.rt specs/Lib.antt "$keep/"
restore() { cp "$keep/main.rt" src/main.rt; cp "$keep/Lib.antt" specs/Lib.antt; }
trap 'restore; rm -rf "$keep"' EXIT
bad=0

check() { # name, change to the code, change to the maths (may be empty)
  restore
  sed -i "$2" src/main.rt; sed -i "$3" specs/Lib.antt
  if cmp -s "$keep/main.rt" src/main.rt || { [ -n "$3" ] && cmp -s "$keep/Lib.antt" specs/Lib.antt; }; then
    echo "NOT PLANTED: $1"; bad=1; return
  fi
  log=$(bazel run --override_module=rattle="$rattle" //:rm13.dev 2>&1); code=$?
  log=$(echo "$log" | sed -E 's/\x1b\[[0-9;]*[A-Za-z]//g')
  why=$(echo "$log" | grep -E '^error' | head -1
        echo "$log" | grep -oE '^ +--> [a-zA-Z/.]+:[0-9]+' | head -1
        echo "$log" | grep -oE '^ +goal [a-z0-9-]+, line [0-9]+' | tr -s ' ' | paste -sd ';')
  if [ $code -ne 0 ] && [ -n "$why" ]; then echo "refused: $1"; echo "$why" | sed '/^$/d; s/^ */    /'
  else echo "ACCEPTED, this is a problem: $1"; bad=1; fi
}

check "encoder forgets m3 in bit 5"             's/let b5 = (m0 + m1 + m3) % 2;/let b5 = (m0 + m1) % 2;/' ''
check "butterfly adds where it should subtract" 's/(a1 + a3, a1 - a3)/(a1 + a3, a1 + a3)/' ''
check "sign of the peak is read backwards"      's/if v7 < 0 { 8 + p7 } else { p7 }/if v7 < 0 { p7 } else { 8 + p7 }/' ''
check "last entry is never looked at"           's/further(p6, v6, 7, c7)/further(p6, v6, 6, c6)/' ''
check "same butterfly mistake in the code and in the maths" \
      's/(a1 + a3, a1 - a3)/(a1 + a3, a1 + a3)/' 's/let b3 : ℤ = a1 -ℤ a3 in/let b3 : ℤ = a1 +ℤ a3 in/'
check "false claim: two flips are repaired"     's/^    decode(flip(encode(message), position))$/    decode(flip(flip(encode(message), position), 0))/' ''
[ $bad = 0 ] && echo "every mistake was refused"
exit $bad
