#!/usr/bin/env bash
# Remove everything the Plan B setup created. Run after the workshop.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

oc delete namespace -l "$WORKSHOP_LABEL" --wait=false
# Projects the attendees created themselves in module 02
oc get namespace -o name | grep -E '^namespace/vmexamples-user[0-9]+$' | xargs -r oc delete --wait=false
oc delete -f operator-viewer-rbac.yaml --ignore-not-found   # Role/RoleBinding + ClusterRole/ClusterRoleBinding
oc delete clusterrolebinding workshop-users-migrate --ignore-not-found
oc delete -f rbac-olm-view.yaml --ignore-not-found
oc delete group workshop-users --ignore-not-found
rosa delete idp -c "$CLUSTER" "$IDP_NAME" -y || true
rosa delete machinepool -c "$CLUSTER" "$METAL_POOL" -y || true
