#!/usr/bin/env bash
set -euo pipefail

commit=$1
base=$(git show "$commit:VERSION")
[[ "$base" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
anchor=$(git log --first-parent -1 --format=%H "$commit" -- VERSION)
distance=$(git rev-list --first-parent --count "$anchor..$commit")
version="${base%.*}.$(( ${base##*.} + distance ))"
tag="v$version"

if tagged=$(git rev-parse --verify --quiet "refs/tags/$tag^{commit}") && [[ "$tagged" != "$commit" ]]; then
  echo "Release tag $tag already belongs to $tagged" >&2
  exit 1
fi

dir=$(mktemp -d)
archive="ssh-tunnel-manager-$version.tar.gz"
if ! draft=$(gh release view "$tag" --json isDraft --jq .isDraft); then
  gh release create "$tag" --target "$commit" --draft --title "$tag" --notes "$(git show -s --format=%s "$commit")"
  draft=true
fi
if [[ "$draft" == true ]]; then
  git archive --format=tar --prefix="ssh-tunnel-manager-$version/" "$commit" | gzip -n > "$dir/$archive"
  gh release upload "$tag" "$dir/$archive" --clobber
  # A delayed build or a retry must not replace a newer release as Latest.
  newest=$({ git tag --list; echo "$tag"; } | grep -Ex 'v[0-9]+\.[0-9]+\.[0-9]+' | sort -V | tail -1)
  latest=false
  if [[ "$tag" == "$newest" ]]; then latest=true; fi
  gh release edit "$tag" --draft=false --latest="$latest"
else
  gh release download "$tag" --pattern "$archive" --dir "$dir"
fi

cask=Casks/ssh-tunnel-manager.rb
if [[ -f "tap/$cask" ]]; then
  current=$(sed -nE 's/^  version "([0-9.]+)"$/\1/p' "tap/$cask")
  test -n "$current"
  if dpkg --compare-versions "$current" gt "$version"; then
    echo "The tap already contains a newer version ($current)."
    exit 0
  fi
fi
checksum=$(sha256sum "$dir/$archive" | cut -d' ' -f1)
mkdir -p tap/Casks
git show "$commit:packaging/homebrew/ssh-tunnel-manager.cask.rb.in" |
  sed -e "s/@VERSION@/$version/g" -e "s/@SHA256@/$checksum/g" > "tap/$cask"

cd tap
git add -- "$cask"
if [[ -f Formula/ssh-tunnel-manager.rb ]]; then
  # Homebrew reads this mapping when an installed formula moves to a cask.
  if [[ ! -f tap_migrations.json ]]; then echo '{}' > tap_migrations.json; fi
  jq '.["ssh-tunnel-manager"] = "nik-makarov/tap/ssh-tunnel-manager"' tap_migrations.json > "$dir/migrations.json"
  cp "$dir/migrations.json" tap_migrations.json
  git add -- tap_migrations.json
  git rm -- Formula/ssh-tunnel-manager.rb
fi
if git diff --cached --quiet; then exit 0; fi
git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
  commit -m "Update ssh-tunnel-manager to $tag"
for attempt in 1 2 3; do
  git pull --rebase origin main
  if git push origin HEAD:main; then exit 0; fi
done
exit 1
