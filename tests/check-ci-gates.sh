#!/bin/sh
# Copyright 2026 Ronny Trommer <ronny@no42.org>
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Fails when a make target that `verify` runs has no `make <target>` step in
# the quality-gates workflow.
#
# Why this exists: CI runs each check as its own step rather than `make
# verify`, so a check added to verify alone never runs in CI. Three checks
# went unrun that way, and nothing compared the two lists.
#
# A step counts only as an uncommented `run: make <target>` line. The check
# also fails on any `if:` or `continue-on-error:` in the workflow: a step CI
# may skip, or whose failure it ignores, does not gate anything.
#
#   sh tests/check-ci-gates.sh <target>...
#
# WORKFLOW names another workflow file; the Makefile uses it for fixtures.
workflow="${WORKFLOW:-$(dirname "$0")/../.github/workflows/quality-gates.yml}"
if grep -Eq '^[[:space:]]*(-[[:space:]]+)?(if|continue-on-error):' "$workflow"; then
  echo "CI may skip a step or let it fail: $workflow has if: or continue-on-error:"
  exit 1
fi
missing=""
for target in "$@"; do
  grep -Eq "^[[:space:]]*(-[[:space:]]+)?run: make ${target}\$" "$workflow" || missing="$missing $target"
done
if [ -n "$missing" ]; then
  echo "verify runs these, CI does not:$missing"
  exit 1
fi
