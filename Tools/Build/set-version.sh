#!/bin/bash
#
# Authored by Cheney - December 2026
#
# Changes the version number in every file that has one, and adds an entry for
# the release notes. Run it when preparing a release. On Windows, use Git Bash.
#
#   Tools/Build/set-version.sh 7.72.5
#
# It only edits files. Autoconf isn't needed, and nothing is committed.

set -e
cd "$(dirname "$0")/../.."

flatpak=flatpak/org.alienarena.alienarena.metainfo.xml
files=(
	configure.ac
	configure
	data1/configure.ac
	data1/configure
	unix_dist/INSTALL
	unix_dist/NEWS
	vs2010/include/config.h
)

fail() {
	echo "$1" >&2
	exit 1
}

old=$(Tools/Build/check-version.sh --skip-notes) ||
	fail "The files need to have the same version before it can be changed."
new=$1

if [ $# != 1 ]; then
	fail "The version is $old now. To change it: Tools/Build/set-version.sh <new version>"
fi

# The game only understands x.y and x.y.z, with up to two digits in each part.
part='(0|[1-9][0-9]?)'
if ! [[ $new =~ ^$part\.$part(\.$part)?$ ]]; then
	fail "\"$new\" isn't a version like 7.72.5 or 7.73"
fi

# Turns a version into a number that can be compared, as the game does.
as_number() {
	local major minor point
	IFS=. read -r major minor point <<< "$1"
	echo $((10#$major * 10000 + 10#$minor * 100 + 10#${point:-0}))
}
if [ "$(as_number "$new")" -le "$(as_number "$old")" ]; then
	fail "$new isn't higher than $old, so the game wouldn't see it as an update."
fi

# Mixing this with other edits would make it hard to check or undo.
changed=$(git status --porcelain --untracked-files=no -- "${files[@]}" "$flatpak")
if [ -n "$changed" ]; then
	echo "$changed" >&2
	fail "Commit or undo the changes to these files first."
fi

trap 'echo "Stopped part way. To undo the changes: git checkout -- ${files[*]} $flatpak" >&2' ERR

# Only change lines about the game's version, and never part of a longer number.
# -b keeps Windows line endings.
today=$(date +%F)
lines='/alienarena|alien arena|version/I'
before="(^|[^0-9.])${old//./\\.}"
for file in "${files[@]}"; do
	sed -i -b -E "$lines s/$before(\.?([^0-9.]|$))/\1$new\2/g" "$file"
done
# These two were missed in the past, so they may not have the old version.
sed -i -b -E "s/^(This file was extended by alienarena .as_me |alienarena config\.status )[0-9.]*[0-9]/\1$new/" \
	configure data1/configure
sed -i -b -E "1 s/^[0-9]{4}-[0-9]{2}-[0-9]{2}/$today/" unix_dist/NEWS

# The release notes for GitHub and Flathub both come from this file.
if ! grep -qF "<release version=\"$new\"" "$flatpak"; then
	cr=
	if [ "$(tr -cd '\r' < "$flatpak" | wc -c)" -gt 0 ]; then cr='\r'; fi
	sed -i -b -E "/<releases>/a\\
    <release version=\"$new\" date=\"$today\">$cr\\
      <description>$cr\\
        <p>Write the release notes here</p>$cr\\
      </description>$cr\\
    </release>$cr" "$flatpak"
fi

Tools/Build/check-version.sh --skip-notes > /dev/null
trap - ERR

echo "Changed the version from $old to $new."
echo "Next, write the release notes in $flatpak, then commit the changes."
