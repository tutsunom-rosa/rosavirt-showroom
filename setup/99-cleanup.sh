#!/usr/bin/env bash
# Remove everything the Plan B setup created. Run after the workshop.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

oc delete namespace -l "$WORKSHOP_LABEL" --wait=false
# Projects the attendees created themselves in module 02
oc get namespace -o name | grep -E '^namespace/vmexamples-user[0-9]+$' | xargs -r oc delete --wait=false
rosa delete idp -c "$CLUSTER" "$IDP_NAME" -y || true
rosa delete machinepool -c "$CLUSTER" "$METAL_POOL" -y || true
