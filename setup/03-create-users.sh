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

# Since OpenShift Virtualization 4.2x, live migration is NOT part of the namespace admin role.
# Put all workshop users in a group and grant kubevirt.io:migrate cluster-wide (module 02 runs in
# vmexamples-userN, which the attendees create themselves, so a per-namespace binding is not enough).
oc adm groups new workshop-users --dry-run=client -o yaml | oc apply -f -
oc adm groups add-users workshop-users $(seq -f 'user%g' 1 "$NUM_USERS")
oc create clusterrolebinding workshop-users-migrate --clusterrole=kubevirt.io:migrate --group=workshop-users \
  --dry-run=client -o yaml | oc apply -f -

# Module 01 shows the OpenShift Virtualization operator in "Installed Operators" (Project: openshift-cnv).
oc apply -f operator-viewer-rbac.yaml
# Read-only OLM access so that Ecosystem -> Installed Operators works for the attendees (module 01).
oc apply -f rbac-olm-view.yaml
echo "It can take a few minutes until the '${IDP_NAME}' button appears on the console login page."
