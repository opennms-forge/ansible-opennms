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
#   sh tests/check-ci-gates.sh <target>...
workflow="$(dirname "$0")/../.github/workflows/quality-gates.yml"
missing=""
for target in "$@"; do
  grep -Eq "^[[:space:]]*run: make ${target}\$" "$workflow" || missing="$missing $target"
done
if [ -n "$missing" ]; then
  echo "verify runs these, CI does not:$missing"
  exit 1
fi
