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

# Runs a Full Maude script that prints one module, and writes the module
# (without Maude's banner and goodbye) to the file given as second argument.
run_step () {
  local script="$1" output="$2"
  "$MAUDE" -no-banner -no-advise -no-ansi-color -no-tecla -no-wrap "$script" \
    < /dev/null > "$TMP/raw" 2> "$TMP/err"
  if [ -s "$TMP/err" ] || grep -q -e '^Warning' -e '^Error' "$TMP/raw"; then
    echo "error while running $script:" >&2
    cat "$TMP/err" "$TMP/raw" >&2
    exit 1
  fi
  sed -e '/^Bye\.$/d' -e '/^[[:space:]]*$/d' "$TMP/raw" > "$output"
  if ! grep -q '^endm' "$output"; then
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

# Loads the input semantics with the given SYSTEM module.  Modules are
# never redefined (Full Maude does not cope with that).
semantics_loads () {
  cat <<LOADS
load $IN/base.maude
load $GEN/runtime/keys.maude
load $1
load $IN/rew-rules.maude
LOADS
}

full_maude_loads () {
  cat <<LOADS
load $GEN/framework.maude
load $GEN/full-maude31.maude
load $GEN/code-manipulation-mod-expr.maude
set show advisories off .
set print attribute off .
LOADS
}

echo "1/3 reversible syntax (module SYSTEM)"
{ semantics_loads "$IN/system.maude"; full_maude_loads
  echo "(show module CODE-MANIPULATION[SYSTEM, '] .)"
  echo "quit"; } > "$TMP/system.maude"
run_step "$TMP/system.maude" "$TMP/system.out"
{ header "The system level of the syntax, extended with keys and memories."
  cat "$TMP/system.out"; } > "$OUT/generated-system.maude"

echo "2/3 forward rules (module FWDTRANSITIONS)"
{ semantics_loads "$OUT/generated-system.maude"
  full_maude_loads
  echo "(show module CODE-MANIPULATION[TRANSITIONS, 'FWD] .)"
  echo "quit"; } > "$TMP/fwd.maude"
run_step "$TMP/fwd.maude" "$TMP/fwd.out"

echo "3/3 backward rules (module BWDTRANSITIONS)"
cp "$TMP/fwd.out" "$TMP/fwd-module.maude"
{ semantics_loads "$OUT/generated-system.maude"
  echo "load $TMP/fwd-module.maude"
  full_maude_loads
  echo "(show module CODE-MANIPULATION[FWDTRANSITIONS, 'BWD] .)"
  echo "quit"; } > "$TMP/bwd.maude"
run_step "$TMP/bwd.maude" "$TMP/bwd.out"

{ header "Forward (label fwd) and backward (label bwd) rules of the reversible semantics."
  cat "$TMP/fwd.out"
  echo
  cat "$TMP/bwd.out"; } > "$OUT/generated-rules.maude"

echo "done: $OUT/generated-system.maude $OUT/generated-rules.maude"
