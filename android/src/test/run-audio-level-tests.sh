#!/bin/sh
# Host-side run of the pure AudioLevelMath JUnit tests without Gradle/AGP (needs javac, java and the junit + hamcrest jars).
# Usage: JUNIT=/path/junit-4.13.2.jar HAMCREST=/path/hamcrest-core-1.3.jar android/src/test/run-audio-level-tests.sh
set -e
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
cp_="$JUNIT:$HAMCREST"
javac -d "$out" -cp "$cp_" "$here/../main/java/com/capacitorcommunity/videorecorder/AudioLevelMath.java" "$here/java/com/capacitorcommunity/videorecorder/AudioLevelMathTest.java"
java -cp "$out:$cp_" org.junit.runner.JUnitCore com.capacitorcommunity.videorecorder.AudioLevelMathTest
