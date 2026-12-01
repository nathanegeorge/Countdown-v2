#!/bin/bash
# Releases a new version of Countdown to every GitHub repo in REPOS.
#
#   ./release.sh 0.2.5             bump the version, check, build, push and publish
#   ./release.sh 0.2.5 --dry-run   everything up to the push, then stop and undo the version commit
#
# Before running, write the release notes in docs/releases/<version>.md. Write {{repo}}
# wherever a link needs the repo, for example https://github.com/{{repo}}#installation.
#
# Each repo is pushed to and published with its owner's own GitHub sign-in, taken from
# `gh auth token --user <owner>`, so the active gh account never changes. Sign in to each
# owner once with `gh auth login`.

set -euo pipefail
cd "$(dirname "$0")"

REPOS=(nathanegeorge/Countdown-v2 ngeorgeselah/Countdown-v2)

VERSION="${1:-}"
DRY_RUN=false
[[ "${2:-}" == "--dry-run" ]] && DRY_RUN=true

fail() { echo "release.sh: $*" >&2; exit 1; }

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "give a version such as 0.2.5. Add --dry-run to try it without publishing."
[[ $# -le 2 && ( $# -lt 2 || "$DRY_RUN" == true ) ]] || fail "unknown option: ${2:-}"

GH=$(command -v gh || echo "$HOME/bin/gh")
[[ -x "$GH" ]] || fail "the GitHub CLI (gh) isn't installed."

NOTES="docs/releases/$VERSION.md"
TAG="v$VERSION"
ZIP="build/release/Countdown.saver-$VERSION.zip"
PLIST=Support/Info.plist

[[ -f "$NOTES" ]] || fail "write the release notes in $NOTES first."
[[ "$(git branch --show-current)" == main ]] || fail "switch to main first."
git diff --quiet HEAD -- . ':!'"$NOTES" || fail "commit or stash your changes first. Only $NOTES may be uncommitted."
git tag --list "$TAG" | grep -q . && fail "$TAG already exists."

# Every repo must already have everything on main, so each push is a plain fast-forward.
for repo in "${REPOS[@]}"; do
	remote_main=$(git ls-remote "https://github.com/$repo.git" refs/heads/main | cut -f1)
	[[ -z "$remote_main" ]] || git merge-base --is-ancestor "$remote_main" HEAD 2>/dev/null \
		|| fail "$repo has commits that main doesn't. Fetch and merge them first."
	"$GH" auth token --user "${repo%%/*}" >/dev/null 2>&1 || fail "sign in to ${repo%%/*} with: gh auth login"
done

echo "== Version $VERSION"
build=$(( $(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$PLIST") + 1 ))
plutil -replace CFBundleShortVersionString -string "$VERSION" "$PLIST"
plutil -replace CFBundleVersion -string "$build" "$PLIST"

echo "== Build and checks"
./build.sh check   # builds build/Countdown.saver first

mkdir -p build/release
rm -f "$ZIP"
ditto -c -k --keepParent build/Countdown.saver "$ZIP"
built=$(defaults read "$PWD/build/Countdown.saver/Contents/Info.plist" CFBundleShortVersionString)
[[ "$built" == "$VERSION" ]] || fail "the build says version $built, not $VERSION."

git add "$PLIST" "$NOTES"
git commit -q -m "Version $VERSION"

if $DRY_RUN; then
	git reset -q --soft HEAD~1
	git restore -q --staged "$PLIST" "$NOTES"
	git checkout -q -- "$PLIST"
	echo "== Dry run done. Built $ZIP. Nothing was pushed or published, and the version commit was undone."
	exit 0
fi

sha=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
for repo in "${REPOS[@]}"; do
	owner=${repo%%/*}
	token=$("$GH" auth token --user "$owner")
	echo "== $repo"
	GIT_TOKEN="$token" git -c credential.helper= \
		-c "credential.helper=!f() { echo username=$owner; echo password=\$GIT_TOKEN; }; f" \
		push -q "https://github.com/$repo.git" main
	sed "s#{{repo}}#$repo#g" "$NOTES" > "build/release/notes-$owner.md"
	GH_TOKEN="$token" "$GH" release create "$TAG" "$ZIP" --repo "$repo" --target main \
		--title "Version $VERSION" --notes-file "build/release/notes-$owner.md" --latest

	# Download what people will get and make sure it is this build.
	downloaded=$(curl -sSfL "https://github.com/$repo/releases/download/$TAG/$(basename "$ZIP")" | shasum -a 256 | cut -d' ' -f1)
	[[ "$downloaded" == "$sha" ]] || fail "the zip downloaded from $repo doesn't match the one built here."
	echo "Published https://github.com/$repo/releases/tag/$TAG"
done

git tag "$TAG"   # each release above tagged this same commit on GitHub
echo "== Released $VERSION. Run ./build.sh install to install it on this Mac."
