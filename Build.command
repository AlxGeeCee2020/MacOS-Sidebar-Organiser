#!/bin/zsh
set -eu
cd "${0:A:h}"
if ! xcode-select -p >/dev/null 2>&1; then
  print 'Install the Apple Command Line Tools first: xcode-select --install'
  exit 1
fi
zsh ./build.sh
print '\nDevelopment build ready. Your original app has not been replaced.'
open ../output
