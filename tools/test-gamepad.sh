#!/bin/sh
# ゲームパッドの割り当ての試験．追加のライブラリは使わない．
# 使い方：sh tools/test-gamepad.sh
# Swiftの試験（Macの補助プログラムの割り当て）は，Swiftがある環境でだけ走らせる．
# Javaの試験（Gamepad.java と LinuxJoystick.java）は，どちらの環境でも走らせる．
set -e
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

if command -v xcrun >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1; then
  echo "Swiftの試験"
  xcrun swiftc gamepad-mapping.swift gamepad-mapping-tests.swift -o "$out/gamepad-mapping-tests"
  "$out/gamepad-mapping-tests"
else
  echo "Swiftがないので，Swiftの試験は飛ばす"
fi

# Javaを探す．PATH，JAVA_HOME，Processingに入っているJDKの順
javabin=none
for dir in "" "${JAVA_HOME:+$JAVA_HOME/bin/}" \
    "/Applications/Processing.app/Contents/app/resources/jdk/bin/"; do
  if "${dir}javac" -version >/dev/null 2>&1; then
    javabin=$dir
    break
  fi
done
if [ "$javabin" = none ]; then
  echo "javac が見つからない．Processingに入っているJDKの bin を PATH に足すか，JAVA_HOME で教える" >&2
  exit 1
fi

echo "Javaの試験"
"${javabin}javac" -encoding UTF-8 -d "$out/java" \
  ../EdatosNova/Gamepad.java ../EdatosNova/LinuxJoystick.java GamepadTests.java
"${javabin}java" -cp "$out/java" GamepadTests
