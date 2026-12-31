#!/bin/sh
set -eu
# Intentionally never delete or replace an existing working directory.

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <new-directory> <repository>" >&2
    exit 1
fi
if [ -e "$1" ] || [ -L "$1" ]; then
    echo "Destination already exists; move or remove it manually if intended." >&2
    exit 1
fi

git clone -- "$2" "$1"
