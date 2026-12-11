#!/bin/sh
set -eu
mkdir -p build
iverilog -g2005 -s evidence_window_tb -o build/physical-evidence bench/evidence_window_tb.v
vvp build/physical-evidence +evidence="${1:-1}"
