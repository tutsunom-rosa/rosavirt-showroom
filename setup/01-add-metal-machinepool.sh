#!/usr/bin/env bash
# Add a bare metal machine pool so that VMs run with hardware virtualization (/dev/kvm).
# Requires: rosa CLI logged in (rosa whoami), aws CLI with the sandbox credentials.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

echo "== EC2 'Running On-Demand Standard instances' vCPU quota (m5.metal = 96 vCPU each)"
aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A \
  --query 'Quota.Value' --output text || echo "(could not read quota)"
need=$((96 * METAL_REPLICAS))
echo "   -> ${METAL_REPLICAS} x ${METAL_INSTANCE_TYPE} needs about ${need} vCPU on top of the existing workers"

echo "== Existing machine pools"
rosa list machinepools -c "$CLUSTER"

# HCP machine pools are single-AZ. Set SUBNET=subnet-xxxx to choose the subnet explicitly.
extra=()
[[ -n "${SUBNET:-}" ]] && extra+=(--subnet "$SUBNET")

rosa create machinepool -c "$CLUSTER" \
  --name "$METAL_POOL" \
  --instance-type "$METAL_INSTANCE_TYPE" \
  --replicas "$METAL_REPLICAS" \
  --labels "workshop-node=metal" \
  "${extra[@]}"

echo "== Waiting for metal nodes to become Ready (this usually takes 15-30 min)"
until [[ "$(oc get nodes -l workshop-node=metal --no-headers 2>/dev/null | grep -cw Ready || true)" -ge "$METAL_REPLICAS" ]]; do
  oc get nodes -l workshop-node=metal --no-headers 2>/dev/null || true
  sleep 60
done
oc get nodes -l workshop-node=metal
