#!/bin/bash
#
# Authored by Cheney - December 2026
#
# Makes the release packages from programs that are already built.
#
#   Tools/Build/make-packages.sh <version> <programs folder> <output folder>
#
# The programs folder holds the results of the automatic builds:
#   alienarena-windows, alienarena-linux, alienarena-steam-windows,
#   alienarena-steam-linux-scout and alienarena-steam-linux-sniper
#
# The output folder must be empty or new. Everything in arena and data1 is
# packed, so run this from a fresh clone. It needs about 6 GB of free space.

set -e -o pipefail

if [ $# != 3 ]; then
	echo "Usage: $0 <version> <programs folder> <output folder>" >&2
	exit 2
fi

version=$1
programs=$(cd "$2" && pwd)
mkdir -p "$3"
out=$(cd "$3" && pwd)
top=$(cd "$(dirname "$0")/../.." && pwd)
name=alienarena-$version

if [ -n "$(ls -A "$out")" ]; then
	echo "The output folder isn't empty: $out" >&2
	exit 2
fi

# The game is put together here, outside the output folder.
stage=$(mktemp -d "${RUNNER_TEMP:-/tmp}/aa-packages.XXXXXX")
trap 'rm -rf "${stage:?}"' EXIT
mkdir -p "$stage/linux/$name" "$stage/windows" "$stage/steam/$name-steam"

# --- The game data -----------------------------------------------------------

# Map sources and Autotools files aren't needed to play.
tar -C "$top" -cf - \
	--exclude=data1/maps/mapsrc --exclude=data1/build-aux \
	--exclude='Makefile.*' --exclude='data1/configure*' --exclude=data1/aclocal.m4 \
	arena data1 | tar -C "$stage/linux/$name" -xf -

mkdir "$stage/linux/$name/docs"
cp "$top/CMD.html" "$top/CVAR.html" "$top/docs/license.txt" \
	"$top/docs/sha2_license.txt" "$top/unix_dist/GPLv2" "$stage/linux/$name/docs"
cp "$top/unix_dist/README" "$stage/linux/$name/README.txt"
find "$stage/linux" -type d -exec chmod 755 {} +
find "$stage/linux" -type f -exec chmod 644 {} +

# The Windows package has the same data, so link it instead of copying it.
cp -al "$stage/linux/$name" "$stage/windows/$name"

# --- The programs ------------------------------------------------------------

install -m 755 "$programs/alienarena-linux/alienarena" \
	"$programs/alienarena-linux/alienarena-ded" "$stage/linux/$name"

install -m 755 "$programs/alienarena-windows/alienarena.exe" \
	"$programs/alienarena-windows/libcurl.dll" \
	"$top/vcruntime140.dll" "$top/oalinst.exe" "$stage/windows/$name"

for runtime in scout sniper; do
	mkdir "$stage/steam/$name-steam/linux-$runtime"
	install -m 755 "$programs/alienarena-steam-linux-$runtime/alienarena" \
		"$programs/alienarena-steam-linux-$runtime/alienarena-ded" \
		"$stage/steam/$name-steam/linux-$runtime"
done
mkdir "$stage/steam/$name-steam/windows"
install -m 755 "$programs/alienarena-steam-windows/alienarena.exe" \
	"$programs/alienarena-steam-windows/libcurl.dll" "$stage/steam/$name-steam/windows"

# --- The packages ------------------------------------------------------------

echo "Packing the Windows and Linux versions"
tar -C "$stage/linux" --sort=name --owner=0 --group=0 --numeric-owner -cf - "$name" |
	gzip > "$out/$name-linux.tar.gz" &
linux=$!
(cd "$stage/windows" && zip -q -r -X "$out/$name-windows.zip" "$name") &
windows=$!
(cd "$stage/steam" && zip -q -r -X "$out/$name-steam.zip" "$name-steam")
wait "$linux"
wait "$windows"

cd "$out"
sha256sum "$name-linux.tar.gz" "$name-steam.zip" "$name-windows.zip" > SHA256SUMS

# GitHub refuses release files of 2 GiB or more.
for file in "$name-linux.tar.gz" "$name-steam.zip" "$name-windows.zip"; do
	size=$(stat -c %s "$file")
	echo "$file: $((size / 1000000)) MB"
	if [ "$size" -ge 2147483648 ]; then
		echo "$file is too big for a GitHub release" >&2
		exit 1
	fi
done
