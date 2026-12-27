#!/bin/sh
# ゲームパッドの割り当ての試験．追加のライブラリは使わない．
# 使い方：sh tools/test-gamepad.sh
set -e
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
xcrun swiftc gamepad-mapping.swift gamepad-mapping-tests.swift -o "$out/gamepad-mapping-tests"
"$out/gamepad-mapping-tests"
