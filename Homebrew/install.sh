#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in brew node xcodebuild; do
  command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
if [[ "${1:-}" != --built ]]; then bash build-mac.sh; fi
tap=local/profileflow
if ! brew tap | grep -Fxq "$tap"; then
  brew tap-new --no-git "$tap"
fi
dir="$(brew --repository "$tap")/Casks"
mkdir -p "$dir"
if [[ -f "$dir/profileflow.rb" ]] && ! grep -Fq 'url "file://' "$dir/profileflow.rb"; then
  echo "An unrelated cask already exists in $dir" >&2
  exit 1
fi
cp .derived/local/profileflow.rb "$dir/profileflow.rb"
action=install
if brew list --cask profileflow >/dev/null 2>&1; then
  brew list --cask --full-name | grep -Fxq "$tap/profileflow" || exit 1
  action=reinstall
fi
brew "$action" --cask "$tap/profileflow"
