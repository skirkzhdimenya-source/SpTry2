#!/bin/bash
# Commit a read-only IDA report already created inside SpTry2/reports/ida/.
# Legacy reports directly inside reports/ remain accepted for verification/resubmission.
set -euo pipefail

REPO="$HOME/SpTry2"
REPORT_DIR="$REPO/reports"
IDA_REPORT_DIR="$REPORT_DIR/ida"
BRANCH="main"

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
    REPORT_INPUT="$(/usr/bin/find "$REPORT_DIR" -maxdepth 2 -type f \( \
        -name 'IDA_TexturePoolSiteConfirmation_*.txt' -o \
        -name 'IDA_StringXrefAudit_*.txt' -o \
        -name 'IDA_FramePacer_AutoTrace_*.txt' -o \
        -name '*_TexturePoolSiteConfirmation_*.txt' -o \
        -name '*_FPS_TextureStreaming_Audit_*.txt' -o \
        -name '*_CameraPitch_Audit_*.txt' \
    \) -exec /usr/bin/stat -f '%m %N' {} + 2>/dev/null | /usr/bin/sort -nr | /usr/bin/head -n 1 | /usr/bin/cut -d' ' -f2- || true)"
fi

test -n "$REPORT_INPUT" && test -f "$REPORT_INPUT" || {
    echo "ERROR: supported IDA report not found in $REPORT_DIR"
    exit 2
}
REPORT_PARENT="$(cd "$(dirname "$REPORT_INPUT")" && pwd)"
REPORT="$REPORT_PARENT/$(basename "$REPORT_INPUT")"
REPORT_NAME="$(basename "$REPORT")"

if [ "$REPORT_PARENT" = "$IDA_REPORT_DIR" ]; then
    case "$REPORT_NAME" in
        *_TexturePoolSiteConfirmation_*.txt|*_FPS_TextureStreaming_Audit_*.txt|*_CameraPitch_Audit_*.txt) ;;
        *)
            echo "ERROR: reports/ida accepts only supported build-labelled IDA reports"
            exit 2
            ;;
    esac
    RELATIVE_REPORT="reports/ida/$REPORT_NAME"
elif [ "$REPORT_PARENT" = "$REPORT_DIR" ]; then
    case "$REPORT_NAME" in
        IDA_TexturePoolSiteConfirmation_*.txt|IDA_StringXrefAudit_*.txt|IDA_FramePacer_AutoTrace_*.txt) ;;
        *)
            echo "ERROR: legacy reports/ accepts only known historical IDA report prefixes"
            exit 2
            ;;
    esac
    RELATIVE_REPORT="reports/$REPORT_NAME"
else
    echo "ERROR: report must be directly inside reports/ida/ (or legacy reports/)"
    exit 2
fi

test -s "$REPORT" || {
    echo "ERROR: report is empty"
    exit 2
}

cd "$REPO"
test -d .git || {
    echo "ERROR: SpTry2 Git checkout not found: $REPO"
    exit 2
}
test "$(git branch --show-current)" = "$BRANCH" || {
    echo "ERROR: expected branch $BRANCH; current branch is $(git branch --show-current)"
    exit 2
}

case "$REPORT_NAME" in
    *_TexturePoolSiteConfirmation_*.txt|IDA_TexturePoolSiteConfirmation_*.txt) COMMIT_MESSAGE="Archive IDA texture-pool confirmation report" ;;
    *_FPS_TextureStreaming_Audit_*.txt) COMMIT_MESSAGE="Archive IDA FPS and texture-streaming audit report" ;;
    *_CameraPitch_Audit_*.txt) COMMIT_MESSAGE="Archive IDA camera-pitch audit report" ;;
    IDA_StringXrefAudit_*.txt) COMMIT_MESSAGE="Archive IDA string/xref audit report" ;;
    IDA_FramePacer_AutoTrace_*.txt) COMMIT_MESSAGE="Archive IDA frame-pacer autotrace report" ;;
    *) echo "ERROR: unsupported IDA report prefix"; exit 2 ;;
esac
REPORT_SHA="$(/usr/bin/shasum -a 256 "$REPORT" | /usr/bin/awk '{print $1}')"

# If this exact report is already tracked, verify it is on the remote branch.
if git ls-files --error-unmatch -- "$RELATIVE_REPORT" >/dev/null 2>&1; then
    test -z "$(git status --porcelain --untracked-files=all)" || {
        echo "ERROR: SpTry2 working tree has unrelated changes"
        git status --short --branch
        exit 2
    }
    git pull --rebase origin "$BRANCH"
    git fetch origin "$BRANCH"
    LOCAL_SHA="$(git rev-parse HEAD)"
    REMOTE_SHA="$(git ls-remote origin "refs/heads/$BRANCH" | /usr/bin/awk '{print $1}')"
    test -n "$REMOTE_SHA" && test "$LOCAL_SHA" = "$REMOTE_SHA" || {
        echo "ERROR: local branch is not synchronized with origin"
        echo "LOCAL_SHA=$LOCAL_SHA"
        echo "REMOTE_SHA=$REMOTE_SHA"
        exit 2
    }
    REMOTE_REPORT_SHA="$(git show "$REMOTE_SHA:$RELATIVE_REPORT" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')"
    test "$REMOTE_REPORT_SHA" = "$REPORT_SHA" || {
        echo "ERROR: tracked report does not match GitHub content"
        echo "LOCAL_REPORT_SHA=$REPORT_SHA"
        echo "REMOTE_REPORT_SHA=$REMOTE_REPORT_SHA"
        exit 2
    }
    echo "REPORT_ALREADY_COMMITTED=True"
    echo "REPORT_SHA256=$REPORT_SHA"
    echo "GITHUB_REPORT=https://github.com/skirkzhdimenya-source/SpTry2/blob/$BRANCH/$RELATIVE_REPORT"
    echo "LOCAL_SHA=$LOCAL_SHA"
    echo "REMOTE_SHA=$REMOTE_SHA"
    echo "GITHUB_READBACK=VERIFIED"
    exit 0
fi

# Before pulling, the only allowed working-tree change is the newly generated report.
INITIAL_STATUS="$(git status --porcelain --untracked-files=all)"
if [ "$INITIAL_STATUS" != "?? $RELATIVE_REPORT" ]; then
    echo "ERROR: expected the report to be the only working-tree change"
    printf '%s\n' "$INITIAL_STATUS"
    exit 2
fi

git pull --rebase origin "$BRANCH"
git fetch origin "$BRANCH"
START_LOCAL_SHA="$(git rev-parse HEAD)"
START_REMOTE_SHA="$(git ls-remote origin "refs/heads/$BRANCH" | /usr/bin/awk '{print $1}')"
test -n "$START_REMOTE_SHA" && test "$START_LOCAL_SHA" = "$START_REMOTE_SHA" || {
    echo "ERROR: SpTry2 is not synchronized after pull"
    echo "LOCAL_SHA=$START_LOCAL_SHA"
    echo "REMOTE_SHA=$START_REMOTE_SHA"
    exit 2
}

test -f "$RELATIVE_REPORT" || {
    echo "ERROR: report disappeared during repository synchronization"
    exit 2
}
STATUS_AFTER_PULL="$(git status --porcelain --untracked-files=all)"
if [ "$STATUS_AFTER_PULL" != "?? $RELATIVE_REPORT" ]; then
    echo "ERROR: working tree changed unexpectedly during pull"
    printf '%s\n' "$STATUS_AFTER_PULL"
    exit 2
fi

# IDA can supply a Homebrew PYTHONHOME while PATH resolves python3 to Xcode.
# Choose an interpreter from the same Python installation and clear overrides
# so the child interpreter discovers its own standard library.
PYTHON_CANDIDATES=()
if [ -n "${PYTHONHOME:-}" ]; then
    PYTHON_CANDIDATES+=("$PYTHONHOME/bin/python3" "$PYTHONHOME/bin/python3.13")
fi
PYTHON_CANDIDATES+=(
    /opt/homebrew/bin/python3
    /opt/homebrew/bin/python3.13
    /usr/local/bin/python3
)
PYTHON_BIN=""
for candidate in "${PYTHON_CANDIDATES[@]}"; do
    if [ -x "$candidate" ]; then
        PYTHON_BIN="$candidate"
        break
    fi
done
if [ -z "$PYTHON_BIN" ]; then
    PYTHON_BIN="$(/usr/bin/env -u PYTHONHOME -u PYTHONPATH /bin/bash -c 'command -v python3' 2>/dev/null || true)"
fi
test -n "$PYTHON_BIN" && test -x "$PYTHON_BIN" || {
    echo "ERROR: no usable Python 3 interpreter found"
    exit 2
}
echo "PYTHON_EXECUTABLE=$PYTHON_BIN"
env -u PYTHONHOME -u PYTHONPATH "$PYTHON_BIN" --version
env -u PYTHONHOME -u PYTHONPATH "$PYTHON_BIN" tools/check.py

# tools/check.py regenerates INDEX.md and may regenerate BIG_FILES.md.
# Only this report and these generated metadata files may now be changed.
while IFS= read -r line; do
    [ -n "$line" ] || continue
    path="$(printf '%s' "$line" | /usr/bin/cut -c4-)"
    case "$path" in
        "$RELATIVE_REPORT"|"INDEX.md"|"BIG_FILES.md") ;;
        *)
            echo "ERROR: unexpected working-tree change after tools/check.py: $line"
            exit 2
            ;;
    esac
done <<< "$(git status --porcelain --untracked-files=all)"

git add -- "$RELATIVE_REPORT" INDEX.md
if [ -f BIG_FILES.md ]; then
    git add -- BIG_FILES.md
fi
git diff --cached --quiet && {
    echo "ERROR: no staged report or generated metadata changes"
    exit 2
}

REPORT_BLOB_SHA="$(git hash-object "$RELATIVE_REPORT")"
git commit -m "$COMMIT_MESSAGE"
git push origin "$BRANCH"

LOCAL_SHA="$(git rev-parse HEAD)"
REMOTE_SHA="$(git ls-remote origin "refs/heads/$BRANCH" | /usr/bin/awk '{print $1}')"
test -n "$REMOTE_SHA" && test "$LOCAL_SHA" = "$REMOTE_SHA" || {
    echo "ERROR: local and remote branch SHA differ"
    echo "LOCAL_SHA=$LOCAL_SHA"
    echo "REMOTE_SHA=$REMOTE_SHA"
    exit 2
}
REMOTE_BLOB_SHA="$(git ls-tree "$REMOTE_SHA" "$RELATIVE_REPORT" | /usr/bin/awk '{print $3}')"
REMOTE_REPORT_SHA="$(git show "$REMOTE_SHA:$RELATIVE_REPORT" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')"
test "$REMOTE_BLOB_SHA" = "$REPORT_BLOB_SHA" && test "$REMOTE_REPORT_SHA" = "$REPORT_SHA" || {
    echo "ERROR: GitHub report readback hash mismatch"
    echo "LOCAL_BLOB_SHA=$REPORT_BLOB_SHA"
    echo "REMOTE_BLOB_SHA=$REMOTE_BLOB_SHA"
    echo "LOCAL_REPORT_SHA=$REPORT_SHA"
    echo "REMOTE_REPORT_SHA=$REMOTE_REPORT_SHA"
    exit 2
}
test -z "$(git status --porcelain --untracked-files=all)" || {
    echo "ERROR: SpTry2 working tree is not clean after commit/push"
    git status --short --branch
    exit 2
}

echo
echo "RUN_STATUS=PASS"
echo "REPORT_PATH=$REPORT"
echo "REPORT_SHA256=$REPORT_SHA"
echo "GITHUB_REPORT=https://github.com/skirkzhdimenya-source/SpTry2/blob/$BRANCH/$RELATIVE_REPORT"
echo "LOCAL_SHA=$LOCAL_SHA"
echo "REMOTE_SHA=$REMOTE_SHA"
echo "REPORT_READBACK=VERIFIED"
echo "WORKTREE_CLEAN=YES"
