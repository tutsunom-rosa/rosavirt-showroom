#!/usr/bin/env bash
# The Trident environment ships with KubeVirt software emulation enabled (no /dev/kvm on m5.xlarge).
# After the metal workers are Ready, turn emulation off so VMs use KVM and land on metal nodes only.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

echo "== Nodes that expose /dev/kvm"
oc get nodes -o custom-columns='NAME:.metadata.name,TYPE:.metadata.labels.node\.kubernetes\.io/instance-type,KVM:.status.allocatable.devices\.kubevirt\.io/kvm'

current=$(oc get kubevirt -n openshift-cnv kubevirt-kubevirt-hyperconverged \
  -o jsonpath='{.spec.configuration.developerConfiguration.useEmulation}' 2>/dev/null || true)
echo "== KubeVirt useEmulation: '${current:-<unset>}'"
if [[ "$current" != "true" ]]; then
  echo "Emulation is already off. Nothing to do."; exit 0
fi

ann=$(oc get hco kubevirt-hyperconverged -n openshift-cnv \
  -o jsonpath='{.metadata.annotations.kubevirt\.kubevirt\.io/jsonpatch}' 2>/dev/null || true)
if [[ -z "$ann" ]] || ! grep -q useEmulation <<<"$ann"; then
  echo "useEmulation is not set via the HCO jsonpatch annotation. Check how it was configured:" >&2
  oc get hco kubevirt-hyperconverged -n openshift-cnv -o jsonpath='{.metadata.annotations}' >&2; echo >&2
  exit 1
fi

echo "Current HCO jsonpatch annotation: $ann"
new=$(jq -c '[.[] | select(.path | test("useEmulation") | not)]' <<<"$ann")
if [[ "$new" == "[]" ]]; then
  oc annotate hco kubevirt-hyperconverged -n openshift-cnv kubevirt.kubevirt.io/jsonpatch-
else
  oc annotate hco kubevirt-hyperconverged -n openshift-cnv --overwrite "kubevirt.kubevirt.io/jsonpatch=$new"
fi

echo "== Waiting for KubeVirt to pick up the change"
for _ in $(seq 1 30); do
  v=$(oc get kubevirt -n openshift-cnv kubevirt-kubevirt-hyperconverged \
      -o jsonpath='{.spec.configuration.developerConfiguration.useEmulation}' 2>/dev/null || true)
  [[ "$v" != "true" ]] && { echo "useEmulation is now '${v:-<unset>}'"; exit 0; }
  sleep 10
done
echo "useEmulation is still true. Check the HCO / KubeVirt CR manually." >&2; exit 1
