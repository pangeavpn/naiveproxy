#!/bin/bash
# Makes the Android archive one object with every part the four functions need, and nothing else.
# Upstream only links executables, from loose objects. In an archive two things break:
# - parts for newer Android versions are referenced weakly, and a linker never fetches those,
#   so the engine would call address 0;
# - code nobody calls names functions that upstream never compiles, which stops a -shared link.
# Usage, in src/: pangea/capi/pack-android.sh <libpangea_naive.a>
set -eo pipefail
bin=third_party/llvm-build/Release+Asserts/bin
one=$(mktemp --suffix=.o)
trap 'rm -f "$one"' EXIT
"$bin/ld.lld" -m aarch64linux -r --gc-sections --strip-debug \
  -u PangeaNaiveStart -u PangeaNaiveStop -u PangeaNaiveStatus -u PangeaNaiveSetSocketProtector \
  -o "$one" --whole-archive "$1"
# Layout hints and names that only the removed code used.
"$bin/llvm-objcopy" --remove-section .llvm.call-graph-profile --remove-section .rela.llvm.call-graph-profile \
  --remove-section .llvm_addrsig --strip-unneeded "$one"
rm "$1"
"$bin/llvm-ar" rcs "$1" "$one"
