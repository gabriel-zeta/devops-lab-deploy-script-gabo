#!/usr/bin/env bash
# deploy.sh: deploys one version of the app, and puts the old one back if the new one is sick.
# Usage: ./deploy.sh <version>      for example: ./deploy.sh v1.0.0
#
# The plumbing is done for you. Your job is the six numbered blocks below: block 1 is written
# as an example, blocks 2 to 6 are described in plain words. Do them in order, and run the
# script after each block (Part 2 of the lab shows how).

set -euo pipefail   # stop on any error (-e), on an unset variable (-u), and on a failed pipe (-o pipefail)

# ---------- Done for you: settings ----------
DEPLOY_HOME="${DEPLOY_HOME:-$HOME/deploy-lab}"   # where everything lives (setup.sh created it)
KEEP=3                                          # how many releases to keep
LOG="$DEPLOY_HOME/deploy.log"
HEALTH_URL="http://127.0.0.1:8090/healthz"

# ---------- Done for you: helpers ----------
# log "message": prints the message with the time, to the terminal and to deploy.log
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$LOG" >&2; }

usage() { echo "usage: $0 <version>   for example: $0 v1.2.0" >&2; exit 2; }

# healthy: asks the app "are you OK?" once a second, for up to 10 seconds. True as soon as it answers.
healthy() {
  for _ in $(seq 1 10); do
    curl -fs --max-time 2 "$HEALTH_URL" >/dev/null 2>&1 && return 0
    sleep 1
  done
  return 1
}

# switch_to VERSION: points the "current" link at releases/VERSION in ONE step, then restarts the app.
# (It builds the new link under a temporary name, then renames it over "current": a rename is atomic.)
switch_to() {
  ln -sfn "$DEPLOY_HOME/releases/$1" "$DEPLOY_HOME/.current-new"
  mv -T "$DEPLOY_HOME/.current-new" "$DEPLOY_HOME/current"
  "$DEPLOY_HOME/app-ctl.sh" restart
}

# ---------- Done for you: check the argument ----------
[ $# -eq 1 ] || usage
VERSION="$1"
SRC="$DEPLOY_HOME/incoming/$VERSION"            # where the new version waits
DEST="$DEPLOY_HOME/releases/$VERSION"           # where it will live
TMP="$DEPLOY_HOME/releases/.tmp-$VERSION-$$"    # a temporary name while copying ($$ = this script's process id)

# ---------- Done for you: clean up temporary files when the script ends, whatever happens ----------
cleanup() { rm -rf "$TMP" "$DEPLOY_HOME/.current-new" 2>/dev/null || true; }
trap cleanup EXIT

# ---------- Block 1 (example, done): refuse a version that does not exist ----------
if [ ! -d "$SRC" ]; then
  mkdir -p "$DEPLOY_HOME"
  log "ERROR: version $VERSION not found in incoming/"
  exit 2
fi

# ---------- Block 2: remember which version is live now ----------
# TODO: set a variable "previous" to the version "current" points at, or to "" if there is no "current" yet.
#       readlink "$DEPLOY_HOME/current" gives the full path; basename keeps only the last part (v1.0.0).
#       [ -L "$DEPLOY_HOME/current" ] is true when the link exists.
#       Then log a line, for example: deploy v1.1.0 (previous: v1.0.0)
#       If previous is the same as VERSION and the app is healthy, log that and exit 0: nothing to do.
previous=""
if [ -L "$DEPLOY_HOME/current" ]; then
  previous=$(basename "$(readlink "$DEPLOY_HOME/current")")
fi
log "deploy $VERSION (previous: ${previous:-none})"
if [ "$previous" = "$VERSION" ] && healthy; then
  log "$VERSION is already live and healthy, nothing to do"
  exit 0
fi

# ---------- Block 3: copy the new version into releases/, safely ----------
# TODO: only if "$DEST" does not exist yet: log "copying ...", copy "$SRC" to "$TMP" (cp -r),
#       then rename "$TMP" to "$DEST" (mv). A rename is instant, so nobody ever sees a half-copied folder.
if [ ! -d "$DEST" ]; then
  log "copying $VERSION to releases/"
  cp -r "$SRC" "$TMP"
  mv "$TMP" "$DEST"
else
  log "$VERSION is already in releases/, no copy needed"
fi

# ---------- Block 4: switch to the new version ----------
# TODO: log "switching current -> $VERSION", then call:  switch_to "$VERSION"
log "switching current -> $VERSION"
switch_to "$VERSION"

# ---------- Block 5: check the new version, and roll back if it is sick ----------
# TODO: if healthy, log that the health check passed.
#       Otherwise: log that it FAILED and that you roll back; if "$previous" is not empty,
#       switch_to "$previous" and log the result; then exit 1 (the deploy failed).
#       The word "roll" must appear in what you log (for example "rolling back").
if healthy; then
  log "health check passed: $VERSION is live"
else
  log "health check FAILED for $VERSION, rolling back"
  if [ -n "$previous" ]; then
    switch_to "$previous"
    log "rolled back to $previous"
  else
    log "no previous version to roll back to"
  fi
  exit 1
fi
# ---------- Block 6: keep only the newest $KEEP releases ----------
# TODO: list the release folders newest first:   ls -1t "$DEPLOY_HOME/releases"    (the temporary .tmp- folder starts with a dot, so ls does not list it)
#       skip the first $KEEP lines:               ... | tail -n +$((KEEP + 1))
#       and delete each remaining one with rm -rf, EXCEPT the one "current" points at. Log each deletion.
#       Finish with a log line like: deploy of v1.1.0 finished
current=$(basename "$(readlink "$DEPLOY_HOME/current")")
ls -1t "$DEPLOY_HOME/releases" | tail -n +$((KEEP + 1)) | while read -r old; do
  [ "$old" = "$current" ] && continue
  log "pruning old release $old"
  rm -rf "${DEPLOY_HOME:?}/releases/$old"
done
log "deploy of $VERSION finished"
