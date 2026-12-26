#!/bin/zsh
# Draws the README's moving pictures into docs/. Needs Python with Pillow. Give names to draw only those.
set -e
cd "${0:h}/.."
work=$PWD/build/readme; rm -rf $work; mkdir -p $work docs
cp scripts/readme.swift $work/main.swift
cp -R Resources/mascot Resources/robot Resources/planets Resources/cookie $work/
# The same views, but turning by the picture's own time instead of the clock.
sed 's/_clockHandRotationEffect(.custom(seconds), in: .current, anchor: .center)/rotationEffect(turned(seconds))/' Sources/Views.swift > $work/Views.swift
grep -q 'turned(seconds)' $work/Views.swift
files=(Sources/*.swift); files=(${files:#*/(App|Bundle|PhotoEditor|Player|Views).swift})
swiftc -O -target arm64-apple-macos14.0 -F build/private $work/main.swift $work/Views.swift $files -o $work/draw
names=($@); (( $#names )) || names=($($work/draw))
export work
# The cookie's break is a movement macOS plays, so it is filmed and not drawn.
if (( ${names[(Ie)fortune]} )); then
  names=(${names:#fortune}); mkdir -p $work/film $work/b; cp scripts/break.swift $work/b/main.swift
  swiftc -target arm64-apple-macos14.0 -F build/private $work/b/main.swift Sources/Views.swift $files -o $work/film-it
  $work/film-it $work/film && python3 scripts/loop.py $work/film docs/fortune.webp
fi
(( $#names )) || exit 0
print -l $names | xargs -P 6 -n 1 sh -c 'mkdir -p "$work/f/$0" && "$work/draw" "$0" "$work/f/$0" && python3 scripts/loop.py "$work/f/$0" "docs/$0.webp"'
