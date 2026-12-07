#!/usr/bin/env bash
# The Trident environment ships with KubeVirt software emulation enabled (no /dev/kvm on m5.xlarge).
# After the metal workers are Ready, turn emulation off so VMs use KVM and land on metal nodes only.
#
# Emulation can be enabled in two ways; both are handled here:
#   a) env KVM_EMULATION=true on the OLM Subscription of OpenShift Virtualization (Trident env uses this)
#   b) a kubevirt.kubevirt.io/jsonpatch annotation on the HyperConverged CR
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

kv_emulation() {
  oc get kubevirt -n openshift-cnv kubevirt-kubevirt-hyperconverged \
    -o jsonpath='{.spec.configuration.developerConfiguration.useEmulation}' 2>/dev/null || true
}

echo "== Nodes that expose /dev/kvm"
oc get nodes -o custom-columns='NAME:.metadata.name,TYPE:.metadata.labels.node\.kubernetes\.io/instance-type,KVM:.status.allocatable.devices\.kubevirt\.io/kvm'

current=$(kv_emulation)
echo "== KubeVirt useEmulation: '${current:-<unset>}'"
if [[ "$current" != "true" ]]; then
  echo "Emulation is already off. Nothing to do."; exit 0
fi

changed=0

# a) Subscription env
sub=$(oc get subscription -n openshift-cnv -o json \
  | jq -r '.items[] | select(.spec.name=="kubevirt-hyperconverged") | .metadata.name' | head -n1)
if [[ -n "$sub" ]]; then
  env_json=$(oc get subscription "$sub" -n openshift-cnv -o json | jq -c '.spec.config.env // []')
  if jq -e 'any(.[]; .name=="KVM_EMULATION")' <<<"$env_json" >/dev/null; then
    new_env=$(jq -c '[.[] | select(.name!="KVM_EMULATION")]' <<<"$env_json")
    echo "Removing KVM_EMULATION from Subscription ${sub} (env: ${env_json})"
    if [[ "$new_env" == "[]" ]]; then
      oc patch subscription "$sub" -n openshift-cnv --type=merge -p '{"spec":{"config":{"env":null}}}'
    else
      oc patch subscription "$sub" -n openshift-cnv --type=merge -p "{\"spec\":{\"config\":{\"env\":${new_env}}}}"
    fi
    changed=1
  fi
fi

# b) HCO jsonpatch annotation
ann=$(oc get hco kubevirt-hyperconverged -n openshift-cnv \
  -o jsonpath='{.metadata.annotations.kubevirt\.kubevirt\.io/jsonpatch}' 2>/dev/null || true)
if [[ -n "$ann" ]] && grep -q useEmulation <<<"$ann"; then
  echo "Removing useEmulation from the HCO jsonpatch annotation: $ann"
  new=$(jq -c '[.[] | select(.path | test("useEmulation") | not)]' <<<"$ann")
  if [[ "$new" == "[]" ]]; then
    oc annotate hco kubevirt-hyperconverged -n openshift-cnv kubevirt.kubevirt.io/jsonpatch-
  else
    oc annotate hco kubevirt-hyperconverged -n openshift-cnv --overwrite "kubevirt.kubevirt.io/jsonpatch=$new"
  fi
  changed=1
fi

if [[ "$changed" == "0" ]]; then
  echo "Could not find where emulation is enabled. Check the Subscription and HCO in openshift-cnv." >&2
  exit 1
fi

echo "== Waiting for KubeVirt to pick up the change (OLM restarts hco-operator first)"
for _ in $(seq 1 60); do
  v=$(kv_emulation)
  [[ "$v" != "true" ]] && { echo "useEmulation is now '${v:-<unset>}'"; break; }
  sleep 10
done
[[ "$(kv_emulation)" == "true" ]] && { echo "useEmulation is still true. Check the HCO / KubeVirt CR manually." >&2; exit 1; }

echo "== Waiting for /dev/kvm to be advertised on the metal nodes"
for _ in $(seq 1 30); do
  n=$(oc get nodes -l workshop-node=metal -o jsonpath='{range .items[*]}{.status.allocatable.devices\.kubevirt\.io/kvm}{"\n"}{end}' | grep -c '^[1-9]' || true)
  [[ "$n" -ge 1 ]] && break
  sleep 10
done
oc get nodes -o custom-columns='NAME:.metadata.name,TYPE:.metadata.labels.node\.kubernetes\.io/instance-type,KVM:.status.allocatable.devices\.kubevirt\.io/kvm'
