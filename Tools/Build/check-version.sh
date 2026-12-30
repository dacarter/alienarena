#!/bin/bash
#
# Authored by Cheney - December 2026
#
# Checks that every file with a version number has the same one, and that the
# release notes are written. Prints the version.
#
#   Tools/Build/check-version.sh [--skip-notes]

set -e
cd "$(dirname "$0")/../.."

# Prints the first match of a sed expression in a file.
find_version() {
	sed -n -E "s/$2/\1/p" "$1" | head -n 1 | tr -d '\r'
}

version=$(find_version configure.ac '^AC_INIT\(\[alienarena\], *\[([^]]*)\].*')

# The game only understands x.y and x.y.z when it looks for updates.
if ! [[ $version =~ ^[0-9]{1,2}\.[0-9]{1,2}(\.[0-9]{1,2})?$ ]]; then
	echo "configure.ac: \"$version\" isn't a version like 7.73.0" >&2
	exit 1
fi

wrong=0
check() {
	local found
	found=$(find_version "$1" "$2")
	if [ "$found" != "$version" ]; then
		echo "$1 has version \"$found\", but configure.ac has \"$version\"" >&2
		wrong=1
	fi
}
check data1/configure.ac '^AC_INIT\(\[alienarena\], *\[([^]]*)\].*'
check configure "^PACKAGE_VERSION='(.*)'.*"
check data1/configure "^PACKAGE_VERSION='(.*)'.*"
check vs2010/include/config.h '^#define VERSION "(.*)".*'
check unix_dist/INSTALL '^ *Version ([0-9][0-9.]*).*'
check unix_dist/NEWS '^[0-9-]+ Alien Arena Warriors of Mars ([0-9.]*).*'
check flatpak/org.alienarena.alienarena.metainfo.xml '.*<release version="([^"]*)".*'
[ "$wrong" = 0 ] || exit 1

if [ "$1" != --skip-notes ] &&
	grep -q 'Write the release notes here' flatpak/org.alienarena.alienarena.metainfo.xml; then
	echo "The release notes for $version haven't been written yet" >&2
	exit 1
fi

echo "$version"
