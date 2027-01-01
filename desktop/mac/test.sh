#!/bin/sh
# Checks the Mac app's logic without opening it. Needs the Command Line Tools.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
swiftc -swift-version 5 -o "$out/tests" Model.swift tests/main.swift
"$out/tests"
