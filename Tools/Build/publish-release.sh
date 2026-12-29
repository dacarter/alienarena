#!/bin/bash
#
# Authored by Cheney - December 2026
#
# Publishes packages as a GitHub release. The release workflow runs this after
# someone approves the stage. It isn't meant to be run by hand.
#
#   Tools/Build/publish-release.sh testing|release <version> <packages folder>
#
#   testing   a pre-release for testers, with a tag such as 7.73.0-test1
#   release   the full release, with a tag such as 7.73.0
#
# Needs GH_TOKEN, GH_REPO and GITHUB_SHA.

set -e -o pipefail

stage=$1
version=$2
top=$(cd "$(dirname "$0")/../.." && pwd)
cd "$3"

sha256sum -c SHA256SUMS

tags=$(gh api --paginate "repos/$GH_REPO/git/matching-refs/tags/$version" --jq '.[].ref')
has_tag() {
	grep -q -x -F "refs/tags/$1" <<< "$tags"
}

if has_tag "$version"; then
	echo "$version is already released" >&2
	exit 1
fi

# The release notes come from the Flatpak file, which lists every version.
notes=$(python3 - "$top/flatpak/org.alienarena.alienarena.metainfo.xml" "$version" <<'PYTHON'
import sys
import xml.etree.ElementTree as ET

for release in ET.parse(sys.argv[1]).iter("release"):
    if release.get("version") != sys.argv[2]:
        continue
    description = release.find("description")
    for block in description if description is not None else []:
        if block.tag == "p":
            print("\n### " + " ".join("".join(block.itertext()).split()) + "\n")
        else:
            for item in block:
                print("- " + " ".join("".join(item.itertext()).split()))
PYTHON
)

case "$stage" in
	testing)
		number=1
		while has_tag "$version-test$number"; do
			number=$((number + 1))
		done
		gh release create "$version-test$number" alienarena-* SHA256SUMS \
			--target "$GITHUB_SHA" --prerelease --latest=false \
			--title "TRIAL, not a real release: Alien Arena $version, test $number" \
			--notes "This is a test version. It hasn't been released yet.
$notes"
		;;
	release)
		gh release create "$version" alienarena-* SHA256SUMS \
			--target "$GITHUB_SHA" --title "TRIAL, not a real release: Alien Arena $version" --notes "$notes"
		;;
	*)
		echo "Unknown stage: $stage" >&2
		exit 2
		;;
esac
