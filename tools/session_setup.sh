#!/bin/sh
# Runs when a Claude Code session starts (.claude/settings.json), so a fresh
# container is safe before the first commit:
# - installs the pre-commit and pre-push hooks (R12, R13, R16);
# - makes sure commits use a no-reply email;
# - says loudly if the private word list is missing (pushes then stop).
cd "$(dirname "$0")/.." || exit 0
[ -d .git ] || exit 0
cp tools/pre-commit tools/pre-push .git/hooks/ && chmod +x .git/hooks/pre-commit .git/hooks/pre-push
e=$(git config user.email)
case "$e" in
  *noreply*) ;;
  *) git config user.email "noreply@anthropic.com"; git config user.name "Claude" ;;
esac
if [ -z "$SOL_PRIVATE_WORDS" ] && [ ! -s .git/sol-private.txt ]; then
  echo "Sol: the private word list is missing (SOL_PRIVATE_WORDS or .git/sol-private.txt). Commits and pushes will stop until it is set."
fi
exit 0
