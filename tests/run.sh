#!/usr/bin/env bash
#
# Runs the test suite.
#
#   tests/run.sh            run all the tests
#   tests/run.sh --update   regenerate the expected outputs (*.expected)
#
# Three kinds of tests:
#   tests/unit/*.maude        reductions in the Erlang semantics
#   tests/forward/*.cmds      loop commands for the semantics in erlang/
#   tests/reversible/*.cmds   loop commands for the semantics in reversible-erlang/
#   tests/generator/*/        semantics that the generator must reject
# Each test is run with Maude and its output compared with the file of the
# same name with extension .expected.  Moreover the generator is run and
# its output compared with the files committed in reversible-erlang/.
#
# The maude executable can be chosen with the MAUDE environment variable.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAUDE="${MAUDE:-maude}"
UPDATE=0
[ "${1:-}" = "--update" ] && UPDATE=1

pass=0
fail=0

check () {   # name, actual output file, expected output file
  local name="$1" actual="$2" expected="$3"
  if [ $UPDATE -eq 1 ]; then
    cp "$actual" "$expected"
    echo "updated  $name"
  elif diff -u "$expected" "$actual" > "$actual.diff" 2>&1; then
    pass=$((pass + 1))
    echo "ok       $name"
  else
    fail=$((fail + 1))
    echo "FAILED   $name"
    head -40 "$actual.diff" | sed 's/^/    /'
  fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

run_maude () {   # directory, file to load, stdin
  (cd "$1" && "$MAUDE" -no-banner -no-advise -no-ansi-color -no-tecla "$2" < "$3" 2>&1)
}

for t in "$ROOT"/tests/unit/*.maude; do
  name="unit/$(basename "$t" .maude)"
  out="$TMP/$(basename "$t").out"
  run_maude "$ROOT/erlang" framework.maude <(cat "$t"; echo quit) > "$out"
  check "$name" "$out" "${t%.maude}.expected"
done

for kind in forward reversible; do
  dir="$ROOT/erlang"
  [ "$kind" = reversible ] && dir="$ROOT/reversible-erlang"
  for t in "$ROOT"/tests/$kind/*.cmds; do
    name="$kind/$(basename "$t" .cmds)"
    out="$TMP/$kind-$(basename "$t").out"
    run_maude "$dir" framework.maude <(cat "$t"; echo quit) > "$out"
    check "$name" "$out" "${t%.cmds}.expected"
  done
done

# The committed reversible semantics must be the one produced by the generator.
if [ $UPDATE -eq 0 ]; then
  if MAUDE="$MAUDE" "$ROOT/generator/generate.sh" "$ROOT/erlang" "$TMP/gen" > "$TMP/gen.log" 2>&1 \
     && diff -u "$ROOT/reversible-erlang/generated-system.maude" "$TMP/gen/generated-system.maude" > "$TMP/gen.diff" \
     && diff -u "$ROOT/reversible-erlang/generated-rules.maude" "$TMP/gen/generated-rules.maude" >> "$TMP/gen.diff"; then
    pass=$((pass + 1))
    echo "ok       generator (reversible-erlang/ is up to date)"
  else
    fail=$((fail + 1))
    echo "FAILED   generator: run generator/generate.sh and commit the result"
    cat "$TMP/gen.log" "$TMP/gen.diff" | head -40 | sed 's/^/    /'
  fi
fi

# The generator must reject input that violates docs/input-format.md.
for t in "$ROOT"/tests/generator/*/; do
  name="generator/$(basename "$t")"
  out="$TMP/$(basename "$t").out"
  if MAUDE="$MAUDE" "$ROOT/generator/generate.sh" "$t" "$TMP/gen-$(basename "$t")" > /dev/null 2> "$out"; then
    echo "generate.sh accepted the input" >> "$out"
  fi
  check "$name" "$out" "${t%/}.expected"
done

if [ $UPDATE -eq 0 ]; then
  echo
  echo "$pass passed, $fail failed"
  [ $fail -eq 0 ]
fi
