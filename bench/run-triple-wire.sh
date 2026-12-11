#!/bin/sh
set -eu
mkdir -p build
cmake -S . -B build/host >/dev/null
cmake --build build/host >/dev/null
build/host/command_wire data/triple-cmds.trace build/triple-cmds.mem 8
iverilog -g2005 -s triple_wire_tb -o build/triple bench/bridge_probe.v bench/triple_wire_tb.v
vvp build/triple +triple="${1:-1}"
