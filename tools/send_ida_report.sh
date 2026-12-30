#!/bin/bash
# Adapted from neznay/archive/source/tools/map_asset_inventory/chest_probe/ida/send_ida_report.sh.
# This copy archives IDA reports into SpTry2 only; the neznay source remains unchanged.
set -euo pipefail

ARCHIVE="$HOME/SilverPalaceMapInventory"
DEFAULT_DIR="$ARCHIVE/ida_map_recon"
STATE="$ARCHIVE/ida_scripts/.sent_reports.tsv"
REPO="$HOME/SpTry2"
BRANCH="stage5-fname-number-fix"

if [ "$#" -gt 1 ]; then
    echo "Usage: send_ida_report.sh [report_path]"
    exit 2
fi
if [ "$#" -eq 1 ]; then
    REPORT_INPUT="$1"
    case "$REPORT_INPUT" in
        /*) ;;
        *) REPORT_INPUT="$PWD/$REPORT_INPUT" ;;
    esac
else
    REPORT_INPUT="$(/bin/ls -t "$DEFAULT_DIR"/IDA_*.txt 2>/dev/null | /usr/bin/head -n 1 || true)"
fi

test -n "$REPORT_INPUT" && test -f "$REPORT_INPUT" || {
    echo "ERROR: IDA report not found"
    exit 2
}
REPORT_PARENT="$(cd "$(dirname "$REPORT_INPUT")" && pwd)"
REPORT="$REPORT_PARENT/$(basename "$REPORT_INPUT")"
case "$REPORT" in
    "$ARCHIVE"/*) ;;
    *)
        echo "ERROR: report must be inside $ARCHIVE"
        exit 2
        ;;
esac
test -s "$REPORT" || {
    echo "ERROR: report is empty"
    exit 2
}
test -d "$(dirname "$STATE")" || {
    echo "ERROR: established IDA sender state directory not found: $(dirname "$STATE")"
    exit 2
}

REPORT_SHA="$(/usr/bin/shasum -a 256 "$REPORT" | /usr/bin/awk '{print $1}')"
cd "$REPO"
test -d .git || {
    echo "ERROR: SpTry2 Git checkout not found: $REPO"
    exit 2
}
test "$(git branch --show-current)" = "$BRANCH" || {
    echo "ERROR: expected branch $BRANCH; current branch is $(git branch --show-current)"
    exit 2
}
test -z "$(git status --porcelain)" || {
    echo "ERROR: SpTry2 working tree is not clean; refusing to mix unrelated changes"
    git status --short --branch
    exit 2
}

git pull --rebase origin "$BRANCH"
git fetch origin "$BRANCH"
START_LOCAL_SHA="$(git rev-parse HEAD)"
START_REMOTE_SHA="$(git rev-parse "origin/$BRANCH")"
test "$START_LOCAL_SHA" = "$START_REMOTE_SHA" || {
    echo "ERROR: SpTry2 checkout is not synchronized after pull"
    echo "LOCAL_SHA=$START_LOCAL_SHA"
    echo "REMOTE_SHA=$START_REMOTE_SHA"
    exit 2
}

SENT_TRANSFER=""
if [ -f "$STATE" ]; then
    SENT_TRANSFER="$(/usr/bin/awk -F '\t' -v hash="$REPORT_SHA" '$1 == hash && $2 ~ /^reports\// { value=$2 } END { print value }' "$STATE")"
fi
if [ -n "$SENT_TRANSFER" ]; then
    test -f "$REPO/$SENT_TRANSFER" || {
        echo "ERROR: dedup entry exists but report is absent from SpTry2: $SENT_TRANSFER"
        exit 2
    }
    EXISTING_SHA="$(/usr/bin/shasum -a 256 "$REPO/$SENT_TRANSFER" | /usr/bin/awk '{print $1}')"
    REMOTE_EXISTING_SHA="$(git show "origin/$BRANCH:$SENT_TRANSFER" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')"
    test "$EXISTING_SHA" = "$REPORT_SHA" && test "$REMOTE_EXISTING_SHA" = "$REPORT_SHA" || {
        echo "ERROR: dedup entry exists but GitHub report SHA differs"
        exit 2
    }
    echo "REPORT_ALREADY_TRANSFERRED=True"
    echo "REPORT_SHA256=$REPORT_SHA"
    echo "GITHUB_REPORT=https://github.com/skirkzhdimenya-source/SpTry2/blob/$BRANCH/$SENT_TRANSFER"
    echo "LOCAL_READBACK=VERIFIED"
    exit 0
fi

test -d reports || {
    echo "ERROR: SpTry2 reports directory not found"
    exit 2
}
RUN_ID="$(/bin/date '+%Y%m%d_%H%M%S')_$$"
BASE="$(basename "$REPORT" .txt)"
TRANSFER="reports/$BASE"_upload_"$RUN_ID".txt"
test ! -e "$TRANSFER" || {
    echo "ERROR: transfer file already exists: $TRANSFER"
    exit 2
}

cp "$REPORT" "$TRANSFER"
python3 tools/check.py
git add -- "$TRANSFER" INDEX.md
if [ -f BIG_FILES.md ]; then
    git add -- BIG_FILES.md
fi
git commit -m "Transfer IDA report $BASE $RUN_ID"
git push origin "$BRANCH"

git fetch origin "$BRANCH"
LOCAL_SHA="$(git rev-parse HEAD)"
REMOTE_SHA="$(git rev-parse "origin/$BRANCH")"
test "$LOCAL_SHA" = "$REMOTE_SHA" || {
    echo "ERROR: local and remote branch SHA differ"
    echo "LOCAL_SHA=$LOCAL_SHA"
    echo "REMOTE_SHA=$REMOTE_SHA"
    exit 2
}
REMOTE_REPORT_SHA="$(git show "origin/$BRANCH:$TRANSFER" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')"
test "$REMOTE_REPORT_SHA" = "$REPORT_SHA" || {
    echo "ERROR: GitHub report readback SHA mismatch"
    echo "LOCAL_REPORT_SHA=$REPORT_SHA"
    echo "REMOTE_REPORT_SHA=$REMOTE_REPORT_SHA"
    exit 2
}
test -z "$(git status --porcelain)" || {
    echo "ERROR: SpTry2 working tree is not clean after transfer"
    git status --short --branch
    exit 2
}

printf '%s\t%s\t%s\n' "$REPORT_SHA" "$TRANSFER" "$REPORT" >> "$STATE"
echo
echo "RUN_STATUS=PASS"
echo "REPORT_SHA256=$REPORT_SHA"
echo "LOCAL_REPORT=$REPORT"
echo "GITHUB_REPORT=https://github.com/skirkzhdimenya-source/SpTry2/blob/$BRANCH/$TRANSFER"
echo "LOCAL_SHA=$LOCAL_SHA"
echo "REMOTE_SHA=$REMOTE_SHA"
echo "GITHUB_READBACK=VERIFIED"
echo "WORKTREE_CLEAN=YES"
