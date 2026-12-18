#!/usr/bin/env bash
#
# Generates the reversible semantics of a non-reversible one.
#
#   usage: generator/generate.sh [SEMANTICS_DIR] [OUTPUT_DIR]
#
# SEMANTICS_DIR (default: erlang/) must contain a semantics respecting the
# format of docs/input-format.md:
#   base.maude       loads everything but the system level, in particular
#                    module SEM_ENTITY
#   system.maude     module SYSTEM
#   rew-rules.maude  module TRANSITIONS  Two files are (re)generated in
# OUTPUT_DIR (default: reversible-erlang/):
#
#   generated-system.maude  module SYSTEM extended with keys and memories
#   generated-rules.maude   modules FWDTRANSITIONS and BWDTRANSITIONS
#
# The other files of OUTPUT_DIR (the framework that loads everything and
# the user interface) are written by hand and are not touched.
#
# The maude executable can be chosen with the MAUDE environment variable.

set -euo pipefail

GEN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IN="$(cd "${1:-$GEN/../erlang}" && pwd)"
mkdir -p "${2:-$GEN/../reversible-erlang}"
OUT="$(cd "${2:-$GEN/../reversible-erlang}" && pwd)"
MAUDE="${MAUDE:-maude}"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Runs a Maude script whose last command emits modules between the markers
# written by #emit (generator/code-manipulation.maude) and writes them to
# the file given as second argument.  The output must contain a module,
# unless the third argument is "errors".
run_step () {
  local script="$1" output="$2" kind="${3:-module}"
  "$MAUDE" -no-banner -no-advise -no-ansi-color -no-tecla -no-wrap "$script" \
    < /dev/null > "$TMP/raw" 2> "$TMP/err"
  if [ -s "$TMP/err" ] || grep -q -e '^Warning' -e '^Error' "$TMP/raw"; then
    echo "error while running $script:" >&2
    cat "$TMP/err" "$TMP/raw" >&2
    exit 1
  fi
  sed -n '/^@@@ BEGIN$/,/^@@@ END$/p' "$TMP/raw" | sed -e '1d' -e '$d' > "$output"
  if ! grep -q '^@@@ END$' "$TMP/raw" || { [ "$kind" = module ] && ! grep -q '^endm' "$output"; }; then
    echo "error: no module produced by $script" >&2
    cat "$TMP/raw" >&2
    exit 1
  fi
}

header () {
  cat <<HEADER
*** GENERATED FILE: do not edit.
*** Produced by generator/generate.sh from the semantics in $(basename "$IN")/.
*** $1

HEADER
}

# Loads the input semantics with the given SYSTEM module, then the generator.
loads () {
  cat <<LOADS
load $IN/base.maude
load $GEN/runtime/keys.maude
load $1
load $IN/rew-rules.maude
load $GEN/framework.maude
LOADS
}

echo "0/2 checking the input format"
{ loads "$IN/system.maude"
  echo "erew #emit(#input-errors) ."
  echo "quit"; } > "$TMP/check.maude"
run_step "$TMP/check.maude" "$TMP/check.out" errors
if [ -s "$TMP/check.out" ]; then
  echo "error: the input semantics does not respect docs/input-format.md:" >&2
  cat "$TMP/check.out" >&2
  exit 1
fi

echo "1/2 reversible syntax (module SYSTEM)"
{ loads "$IN/system.maude"
  echo "erew #emit(#print-module(#reversible-system)) ."
  echo "quit"; } > "$TMP/system.maude"
run_step "$TMP/system.maude" "$TMP/system.out"
{ header "The system level of the syntax, extended with keys and memories."
  cat "$TMP/system.out"; } > "$OUT/generated-system.maude"

echo "2/2 forward and backward rules (modules FWDTRANSITIONS, BWDTRANSITIONS)"
{ loads "$OUT/generated-system.maude"
  echo 'erew #emit(#print-module(#fwd-transitions) + "\n" + #print-module(#bwd-transitions)) .'
  echo "quit"; } > "$TMP/rules.maude"
run_step "$TMP/rules.maude" "$TMP/rules.out"
{ header "Forward (label fwd) and backward (label bwd) rules of the reversible semantics."
  cat "$TMP/rules.out"; } > "$OUT/generated-rules.maude"

echo "done: $OUT/generated-system.maude $OUT/generated-rules.maude"
