#!/usr/bin/env bash
# Installs the TREETOPS package at the commit fixed by
# docs/treetops-trial-protocol.md into a library of its own, and records what
# was installed:
#   bash scripts/install_treetops.sh RLIB=<library> [ARCHIVE=<tar.gz of the commit>]
# The archive of the pinned commit is fetched from GitHub unless ARCHIVE= names
# a local copy. The script refuses to install unless R/TREETOPS.R has the
# protocol's SHA-256 and its first line is the development call
# `usethis::use_pipe()`, which stops an installation without usethis. That one
# line is removed and nothing else is changed. After R CMD INSTALL it writes
# <RLIB>/TREETOPS/treetops_source.dcf: the commit, the SHA-256 of the pinned
# source file, the removed line, the SHA-256 of the file as installed, the
# archive's origin and SHA-256, and the time. treetops_lib.R (tt_require)
# refuses an installation without this record or with other values.
# The archive is unpacked in a temporary directory that is removed on exit.
set -euo pipefail
COMMIT="bb2a18642f512e4b44843307ad4f3fa86e4e659c"
SOURCE_SHA256="1e6c8cc2df2f0da91eaf3955d558bd8d157d0f2f745d256e0c62a8bf40f220ca"
FIRST_LINE='usethis::use_pipe()'
URL="https://codeload.github.com/DijoG/TREETOPS/tar.gz/$COMMIT"
RECORD="treetops_source.dcf"

RLIB=""; ARCHIVE=""
for a in "$@"; do
  case "$a" in
    RLIB=*) RLIB="${a#RLIB=}" ;;
    ARCHIVE=*) ARCHIVE="${a#ARCHIVE=}" ;;
    *) echo "unknown argument: $a" >&2; exit 2 ;;
  esac
done
[ -n "$RLIB" ] || { echo "RLIB=<library> is required" >&2; exit 2; }
for tool in R sha256sum tar; do
  command -v "$tool" > /dev/null || { echo "$tool is required" >&2; exit 2; }
done
mkdir -p "$RLIB"
RLIB="$(cd "$RLIB" && pwd -P)"

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir "$TMP/archive" "$TMP/src"
if [ -n "$ARCHIVE" ]; then
  [ -f "$ARCHIVE" ] || { echo "ARCHIVE is not a file: $ARCHIVE" >&2; exit 2; }
  ORIGIN="$(cd "$(dirname "$ARCHIVE")" && pwd -P)/$(basename "$ARCHIVE")"
  cp -- "$ARCHIVE" "$TMP/archive/treetops.tar.gz"
else
  command -v curl > /dev/null || { echo "curl is required (or give ARCHIVE=)" >&2; exit 2; }
  ORIGIN="$URL"
  curl -fsSL --retry 3 -o "$TMP/archive/treetops.tar.gz" "$URL"
fi
ARCHIVE_SHA256="$(sha256sum "$TMP/archive/treetops.tar.gz" | cut -d' ' -f1)"
tar -xzf "$TMP/archive/treetops.tar.gz" -C "$TMP/src" --no-same-owner
mapfile -t TOP < <(find "$TMP/src" -mindepth 1 -maxdepth 1)
if [ "${#TOP[@]}" -ne 1 ] || [ ! -d "${TOP[0]}" ]; then
  echo "the archive must hold one top-level directory" >&2; exit 1
fi
PKG="${TOP[0]}"
SRC="$PKG/R/TREETOPS.R"
[ -f "$SRC" ] || { echo "the archive holds no R/TREETOPS.R" >&2; exit 1; }
GOT="$(sha256sum "$SRC" | cut -d' ' -f1)"
if [ "$GOT" != "$SOURCE_SHA256" ]; then
  echo "R/TREETOPS.R has SHA-256 $GOT, not the protocol's $SOURCE_SHA256; refusing" >&2; exit 1
fi
LINE1="$(head -n 1 "$SRC" | tr -d '\r')"
if [ "$LINE1" != "$FIRST_LINE" ]; then
  echo "the first line of R/TREETOPS.R is '$LINE1', not '$FIRST_LINE'; refusing" >&2; exit 1
fi
tail -n +2 "$SRC" > "$TMP/TREETOPS.R"
mv -- "$TMP/TREETOPS.R" "$SRC"
INSTALLED_SHA256="$(sha256sum "$SRC" | cut -d' ' -f1)"

R CMD INSTALL --no-multiarch --library="$RLIB" "$PKG"

DEST="$RLIB/TREETOPS"
[ -f "$DEST/DESCRIPTION" ] || { echo "R CMD INSTALL left no package at $DEST" >&2; exit 1; }
{
  echo "Commit: $COMMIT"
  echo "Source: R/TREETOPS.R"
  echo "SourceSHA256: $SOURCE_SHA256"
  echo "RemovedFirstLine: $FIRST_LINE"
  echo "InstalledSourceSHA256: $INSTALLED_SHA256"
  echo "Archive: $ORIGIN"
  echo "ArchiveSHA256: $ARCHIVE_SHA256"
  echo "Installed: $(date -Is)"
} > "$DEST/$RECORD.part"
mv -- "$DEST/$RECORD.part" "$DEST/$RECORD"
echo "installed TREETOPS at $COMMIT into $RLIB; record: $DEST/$RECORD"
cat "$DEST/$RECORD"
