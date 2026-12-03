#!/bin/sh
# A stand-in for the user's 'shell' whose screen a case knows row by row,
# run as `sh tests/helpers/printing_shell.sh`: it turns its terminal's echo
# off, so that nothing typed shows, prints `alpha`, `beta` and `gamma`, one
# per row, then answers each line typed into it with `said <line>`, until its
# input ends. It runs nothing it is given.

stty -echo 2>/dev/null
printf 'alpha\nbeta\ngamma\n'
while IFS= read -r line; do
  printf 'said %s\n' "$line"
done
