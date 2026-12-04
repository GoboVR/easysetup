#!/bin/bash
# Usage: build-answer-iso.sh <outdir> [profile.json]   (default profiles/acer.json). See make-media.py.
HERE="$(cd "$(dirname "$0")" && pwd)"; exec python3 "$HERE/make-media.py" "${2:-$HERE/../profiles/acer.json}" "$1"
