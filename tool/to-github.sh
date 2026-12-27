#!/bin/bash
# Puts this version on GitHub, from your own computer. GitHub then tests it, publishes the
# website and builds the phone app by itself, see .github/workflows/splitlr.yml.
#
#   bash tool/to-github.sh your-name/your-repository
#
# The first time it leads you through two more things to set up. Run it again for every new
# version. The only password is asked for by git itself: an access token for the repository,
# with "Contents" and "Workflows" set to "Read and write". Your Mac remembers it.
#
# Works with the bash 3.2 that Macs come with.
set -euo pipefail
cd "$(dirname "$0")/.."

repo=${1:-}
case $repo in
  */*) ;;
  *) echo "Say which repository, like this:  bash tool/to-github.sh your-name/your-repository"; exit 1 ;;
esac
owner=${repo%%/*}
web=https://github.com/$repo
remote=${GIT_REMOTE:-https://$owner@github.com/$repo.git}
version=$(sed -n 's/^version: \([0-9.]*\).*/\1/p' pubspec.yaml)

say() { printf '\n%s\n' "$1"; }
stop() { printf '\n%s\n' "$1" >&2; exit 1; }
enter() { printf '\n%s ' "$1"; read -r _; }
show() { if command -v open >/dev/null; then open "$1"; else echo "Open $1"; fi; }
copy() { if command -v pbcopy >/dev/null; then pbcopy; else stop "This needs a Mac, for its clipboard."; fi; }

command -v git >/dev/null || stop "Install git first:  xcode-select --install"
[ -f tool/files.txt ] || stop "tool/files.txt is missing. Unpack the newest Splitlr-...-source.zip over this folder."
[ -d .git ] || git init -q
known() { [ "$(git config --local --get "splitlr.$1" || true)" = "$repo" ]; }

# ---- once: is it meant to be public? ---------------------------------------

# GitHub only tells about it without a password if everybody may see it.
if ! known public && curl -fsS -m 15 -o /dev/null "https://api.github.com/repos/$repo" 2>/dev/null; then
  say "$repo is PUBLIC: anyone can read the code in it and download the phone app.
Your keys and your data stay secret either way.
To make it private first, open $web/settings and go to the very end: Change visibility."
  enter "Press Enter to go on as it is now, or Ctrl+C to stop:"
  git config splitlr.public "$repo"
fi

# ---- once: your settings and the signing key -------------------------------

if ! known keys; then
  [ -f splitlr.config.json ] || stop "splitlr.config.json is missing. Unpack Splitlr-website.zip in this folder first."
  if [ ! -f android/splitlr.jks ] || [ ! -f android/key.properties ]; then
    for zip in ../Splitlr-signing-key.zip Splitlr-signing-key.zip "$HOME/Downloads/Splitlr-signing-key.zip"; do
      if [ -f "$zip" ]; then unzip -oq "$zip" splitlr.jks key.properties -d android; break; fi
    done
  fi
  [ -f android/splitlr.jks ] && [ -f android/key.properties ] ||
    stop "The app's signature isn't here. Save Splitlr-signing-key.zip in $(cd .. && pwd) and run this again."

  say "1 of 3: the settings and the signing key, for GitHub to build with"
  COPYFILE_DISABLE=1 tar -czf - splitlr.config.json android/splitlr.jks android/key.properties | base64 | tr -d '\n' | copy
  echo "A page of GitHub opens now. (If it says 404, sign in as $owner there and reload.)"
  echo "  Name:    SPLITLR_KEYS"
  echo "  Secret:  just paste, it's on your clipboard already"
  echo "Then press \"Add secret\"."
  show "$web/settings/secrets/actions/new"
  enter "Added? Press Enter:"
  printf ' ' | copy
  git config splitlr.keys "$repo"
fi

# ---- once: Google lets this repository publish -----------------------------

if ! known google; then
  project=$(sed -n 's/.*"FIREBASE_PROJECT_ID": *"\([^"]*\)".*/\1/p' splitlr.config.json)
  [ -n "$project" ] || stop "splitlr.config.json doesn't say which Firebase project."
  say "2 of 3: Google lets this repository publish to $project"
  sed -e "s#your-project-id#$project#" -e "s#your-name/your-repository#$repo#" tool/let-github-publish.sh | copy
  echo "Google's Cloud Shell opens now, a black window in the browser. Use the Google account"
  echo "that has the Firebase project. Click into the black window, paste, press Enter, and"
  echo "\"Authorize\" if it asks. After about a minute it says DONE."
  show "https://shell.cloud.google.com/?project=$project&show=terminal"
  enter "Does it say DONE? Press Enter:"
  git config splitlr.google "$repo"
fi

# ---- every time: the code --------------------------------------------------

refused() {
  stop "GitHub said no, so nothing was sent. Sign in to github.com as $owner and look at your token:
it has to be for $repo, with \"Contents\" and \"Workflows\" set to \"Read and write\".
https://github.com/settings/personal-access-tokens
Then run this again."
}

say "Sending Splitlr $version to $web"
echo "If git asks for a password, paste the access token of $owner. Nothing shows while you paste."
heads=$(git ls-remote --heads "$remote") || refused

# Exactly the files of this version, whatever else is in the folder. They go into a commit
# of their own, so nothing here is changed.
index=$(mktemp -d)
trap 'rm -rf "$index"' EXIT
export GIT_INDEX_FILE=$index/index GIT_LITERAL_PATHSPECS=1
git add -f --pathspec-from-file=tool/files.txt
secret=$(git ls-files | grep -iE '\.(jks|keystore|p12)$|(^|/)key\.properties$|^splitlr\.config\.json$|service-?account.*\.json$|adminsdk.*\.json$' || true)
[ -z "$secret" ] || stop "Nothing was sent, because this would be in it and has to stay secret: $secret"
tree=$(git write-tree)

# Your public name on GitHub and its address there, not the e-mail of this computer.
id=$(curl -fsS -m 15 "https://api.github.com/users/$owner" 2>/dev/null | sed -n 's/^ *"id": *\([0-9]*\),*$/\1/p' | head -1 || true)
mail=$owner@users.noreply.github.com
[ -z "$id" ] || mail=$id+$mail
export GIT_AUTHOR_NAME=$owner GIT_COMMITTER_NAME=$owner GIT_AUTHOR_EMAIL=$mail GIT_COMMITTER_EMAIL=$mail

send() { git push -q "$remote" "$1:refs/heads/$2" || refused; }

if printf '%s\n' "$heads" | grep -q 'refs/heads/main$'; then
  git fetch -q "$remote" refs/heads/main
  before=$(git rev-parse FETCH_HEAD)
  if [ "$tree" = "$(git rev-parse "$before^{tree}")" ]; then say "GitHub has exactly this version already."; exit 0; fi
  # The whole folder is sent, so an older one would take away what came since.
  there=$(git show "$before:pubspec.yaml" 2>/dev/null | sed -n 's/^version: \([0-9.]*\).*/\1/p')
  newest=$(printf '%s\n%s\n' "$there" "$version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
  [ "$newest" = "$version" ] || stop "GitHub has Splitlr $there already, and this folder has the older $version. Nothing was sent."
  branch=splitlr-$version-$(date +%m%d%H%M)
  send "$(git commit-tree "$tree" -p "$before" -m "Splitlr $version")" "$branch"
  say "Sent. A page opens where you press \"Create pull request\" and then \"Merge pull request\".
After that it goes live by itself in about half an hour: $web/actions"
  show "$web/compare/main...$branch?expand=1"
else
  # The very first one has nothing to be merged into.
  send "$(git commit-tree "$tree" -m "Splitlr $version")" main
  say "Sent. GitHub is testing and publishing it now, which takes about half an hour.
  How it's going:  $web/actions
  The phone app:   $web/releases/latest"
  show "$web/actions"
fi
