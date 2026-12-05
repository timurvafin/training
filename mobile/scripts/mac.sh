#!/bin/bash
# Runs Flutter on the Mac from a Linux container: syncs mobile/ to the Mac
# with rsync over the agent-sandbox bridge (hostctl), then runs the command
# there. Xcode, simulators and the iPhone exist only on the Mac.
#
#   scripts/mac.sh sync                 sync only
#   scripts/mac.sh test [args]          flutter test
#   scripts/mac.sh analyze [args]       flutter analyze
#   scripts/mac.sh build [args]         flutter build ios --no-codesign --debug
#   scripts/mac.sh run [args]           flutter run (adds GIT_SHA define)
#   scripts/mac.sh flutter|xcrun ...    any flutter/xcrun command
#   scripts/mac.sh pull PATH [DIR]      copy a file from the Mac copy back
#
# Mac copy: ~/src/personal/training-app. Files ignored by .gitignore (build/,
# .dart_tool/, Pods/, ios/Flutter/Secrets.xcconfig) are neither sent nor
# deleted there, so caches and secrets on the Mac survive --delete.
set -euo pipefail

readonly remote_dir=src/personal/training-app

# rsync remote shell: rsync calls "$0 __rsh HOST COMMAND...", hostctl
# already knows the host.
if [[ "${1:-}" == __rsh ]]; then
  shift 2
  exec hostctl "$@"
fi

mobile=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
readonly mobile

sync() {
  hostctl mkdir -p "$remote_dir" </dev/null
  rsync -a --delete --filter=':- .gitignore' --exclude=.DS_Store \
    -e "$mobile/scripts/mac.sh __rsh" "$mobile/" "mac:$remote_dir/"
}

# Runs a command in the Mac copy; brew comes first because an old
# /usr/local/bin/pod shadows the brew one (README).
remote() {
  # shellcheck disable=SC2016 # expands on the Mac
  hostctl bash -c 'export PATH=/opt/homebrew/bin:$PATH; cd "$HOME/$0" && exec "$@"' \
    "$remote_dir" "$@"
}

command=${1:-}
[[ -n "$command" ]] || { sed -n '6,13p' "$0" >&2; exit 2; }
shift

case "$command" in
  sync) sync ;;
  # Flutter waits on an open stdin when none is needed, so close it.
  test) sync && remote flutter test "$@" </dev/null ;;
  analyze) sync && remote flutter analyze "$@" </dev/null ;;
  build) sync && remote flutter build ios --no-codesign --debug "$@" </dev/null ;;
  run)
    sha=$(git -C "$mobile" rev-parse --short HEAD)
    sync && remote flutter run --dart-define=GIT_SHA="$sha" "$@"
    ;;
  flutter | xcrun) sync && remote "$command" "$@" </dev/null ;;
  pull)
    [[ $# -ge 1 ]] || { echo 'Usage: mac.sh pull PATH [DIR]' >&2; exit 2; }
    mac-get "$remote_dir/$1" "${2:-.}"
    ;;
  *) echo "Unknown command: $command" >&2; exit 2 ;;
esac
