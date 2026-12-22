#!/bin/bash
# Ships the current commit to TestFlight from this Mac. No CI, no runner, nothing to click.
#
#   scripts/ship.sh "What changed, for the testers"
#
# Builds the pushed commit (never the working folder), so it is safe to keep editing meanwhile.
# Steps: checks -> unit tests -> archive -> upload -> wait for Apple -> give it to every tester group -> tag b<N>.
#
#   SHIP_DRY_RUN=1   stop after building and signing; nothing is uploaded or tagged
#   SHIP_IGNORE_LOAD=1   don't wait for the Mac to have memory and CPU to spare
#
# If it fails after "Uploaded build N", don't ship again: run scripts/ship.sh --distribute N.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cache="$HOME/Library/Caches/sleeptune-ship"
src="$cache/src"                 # clean checkout of the commit being shipped
derived="$cache/derived"         # kept between runs, so the next build is quicker
logs="$cache/logs"
simulator="${SHIP_SIMULATOR:-iPhone 17 Pro}"
mkdir -p "$logs"
cd "$root"

say()  { printf '\n== %s\n' "$*"; }
fail() { printf '\nship: %s\n' "$*" >&2; exit 1; }

run_fastlane() {
  local secret="$HOME/.local/bin/secret"
  export ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_CONTENT
  ASC_KEY_ID="$("$secret" get ASC_KEY_ID)"         || fail "ASC_KEY_ID is not in the Keychain (secret set ASC_KEY_ID)"
  ASC_ISSUER_ID="$("$secret" get ASC_ISSUER_ID)"   || fail "ASC_ISSUER_ID is not in the Keychain"
  ASC_KEY_CONTENT="$("$secret" get ASC_KEY_P8_BASE64 | base64 -d)" || fail "ASC_KEY_P8_BASE64 is not in the Keychain"
  export PATH="/opt/homebrew/opt/ruby@3.3/bin:$PATH"
  export BUNDLE_PATH="$cache/bundle" SHIP_DERIVED_DATA="$derived"
  export FASTLANE_SKIP_UPDATE_CHECK=1 FASTLANE_HIDE_CHANGELOG=1 LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
  export FASTLANE_XCODEBUILD_SETTINGS_TIMEOUT=60 FASTLANE_XCODEBUILD_SETTINGS_RETRIES=3
  bundle check >/dev/null 2>&1 || bundle install --jobs 4 --quiet
  nice -n 10 bundle exec fastlane "$@"
}

if [ "${1:-}" = "--distribute" ]; then
  [ -n "${2:-}" ] || fail "which build? scripts/ship.sh --distribute 7"
  run_fastlane distribute build:"$2"
  exit
fi

notes="${1:-}"
[ -n "$notes" ] || fail 'say what changed: scripts/ship.sh "Median sleeping heart rate, ..."'

# One ship at a time; two would fight over the build number and the checkout.
lock="$cache/lock"
if ! mkdir "$lock" 2>/dev/null; then
  holder="$(cat "$lock/pid" 2>/dev/null || true)"
  if [ -n "$holder" ] && kill -0 "$holder" 2>/dev/null; then fail "another ship is running (pid $holder)"; fi
  rm -rf "$lock"; mkdir "$lock"
fi
echo $$ > "$lock/pid"
trap 'rm -rf "$lock"' EXIT

say "Checking the commit"
[ -z "$(git status --porcelain)" ] || fail "there are uncommitted changes; commit or remove them first"
git fetch -q origin
commit="$(git rev-parse HEAD)"
[ -n "$(git branch -r --contains "$commit")" ] || fail "$(git rev-parse --short HEAD) isn't on GitHub; push it first"
git merge-base --is-ancestor origin/main "$commit" || fail "this branch lacks commits that are on main; merge origin/main in first, or the build would lose them"
echo "$(git log -1 --format='%h %s')"

disk="$(df -g "$HOME" | awk 'NR==2 {print $4}')"
[ "$disk" -ge 15 ] || fail "only ${disk} GB of disk left"

# Load jumps for a few minutes whenever a simulator starts or stops (Spotlight), so wait for a quiet Mac.
if [ -z "${SHIP_IGNORE_LOAD:-}" ]; then
  max_load=$(( $(sysctl -n hw.ncpu) * 3 ))
  give_up=$(( SECONDS + 45 * 60 ))
  while :; do
    free="$(memory_pressure | awk -F': ' '/free percentage/ {print $2+0}')"
    load="$(sysctl -n vm.loadavg | awk '{print int($2)}')"
    echo "memory free ${free}%, load ${load} (at most ${max_load})"
    if [ "$free" -ge 20 ] && [ "$load" -le "$max_load" ]; then break; fi
    [ "$SECONDS" -lt "$give_up" ] || fail "the Mac stayed too busy for 45 minutes; nothing was shipped"
    sleep 30
  done
fi

say "Clean checkout"
git worktree remove --force "$src" 2>/dev/null || true
rm -rf "$src"
git worktree prune
git worktree add -q --detach "$src" "$commit"
cd "$src"

# A commit's tree that already passed isn't tested twice.
tree="$(git rev-parse 'HEAD^{tree}')"
if grep -qx "$tree" "$cache/green" 2>/dev/null; then
  say "Tests already passed on exactly this code"
else
  say "Unit tests"
  # By ID: given a name, xcodebuild only looks on the newest iOS installed.
  device="$(xcrun simctl list devices available | grep -F "    $simulator (" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | tail -1 || true)"
  [ -n "$device" ] || fail "no simulator called $simulator; set SHIP_SIMULATOR to one from: xcrun simctl list devices"
  if ! nice -n 10 xcodebuild test -project SleepTune.xcodeproj -scheme SleepTune \
      -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$derived" \
      -jobs 4 -parallel-testing-enabled NO > "$logs/test.log" 2>&1; then
    grep -E "error:|\*\* " "$logs/test.log" | sort -u | tail -20
    fail "tests failed; nothing was shipped. Log: $logs/test.log"
  fi
  grep -E "Executed [0-9]+ tests" "$logs/test.log" | tail -1
  echo "$tree" >> "$cache/green"
fi

say "Build and upload"
export RELEASE_NOTES="$notes"
run_fastlane beta
