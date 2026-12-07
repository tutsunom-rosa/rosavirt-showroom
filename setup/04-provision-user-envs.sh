#!/usr/bin/env bash
# Per user: namespace ${NS_PREFIX}-userN, admin RoleBinding, and two RHEL 9 web VMs (rhelweb01/02).
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

echo "== Checking the rhel9 boot source"
ready=$(oc get datasource rhel9 -n openshift-virtualization-os-images \
  -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || true)
if [[ "$ready" != "True" ]]; then
  echo "DataSource openshift-virtualization-os-images/rhel9 is not Ready ('${ready}')." >&2
  oc get datasource,dataimportcron -n openshift-virtualization-os-images >&2 || true
  exit 1
fi

first="${FIRST_USER:-1}"
for i in $(seq "$first" "$NUM_USERS"); do
  u="user${i}"; ns="${NS_PREFIX}-${u}"
  echo "== ${u} -> ${ns}"
  oc create namespace "$ns" --dry-run=client -o yaml | oc apply -f -
  oc label namespace "$ns" "$WORKSHOP_LABEL" --overwrite
  oc create rolebinding "${u}-admin" --clusterrole=admin --user="$u" -n "$ns" \
    --dry-run=client -o yaml | oc apply -f -
  for vm in rhelweb01 rhelweb02; do
    sed -e "s|__NAME__|${vm}|g" -e "s|__NAMESPACE__|${ns}|g" -e "s|__VM_PASSWORD__|${VM_PASSWORD}|g" \
      vm-rhelweb.yaml.tmpl | oc apply -f -
  done
  sleep "${PER_USER_SLEEP:-5}"   # spread the clone load on the storage backend
done
echo "Done. Run ./05-check.sh to watch the VMs come up."
