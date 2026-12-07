#!/usr/bin/env bash
# Create user1..userN with a shared password on a new htpasswd IdP.
# ROSA requires: >= 14 chars, upper + lower case, and a digit or symbol.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh
: "${USER_PASSWORD:?export USER_PASSWORD='...' first (>=14 chars, upper/lower, digit or symbol)}"

users=""
for i in $(seq 1 "$NUM_USERS"); do users+="user${i}:${USER_PASSWORD},"; done
users="${users%,}"

rosa create idp -c "$CLUSTER" --type htpasswd --name "$IDP_NAME" --users "$users"
rosa list idps -c "$CLUSTER"
echo "It can take a few minutes until the '${IDP_NAME}' button appears on the console login page."
