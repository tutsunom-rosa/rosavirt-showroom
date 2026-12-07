#!/usr/bin/env bash
# Show the state of the workshop VMs and make sure the web app answers on every VM.
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

echo "== VMs"
oc get vm -A -l app.kubernetes.io/part-of=webmesh --no-headers | awk '{print $4}' | sort | uniq -c
echo "== VMIs per node"
oc get vmi -A -o wide --no-headers | awk '{print $6}' | sort | uniq -c

if [[ "${CHECK_HTTP:-1}" == "1" ]]; then
  echo "== HTTP check from inside the cluster (expects 'Hello from rhelwebNN')"
  ns1="${NS_PREFIX}-user1"
  oc get vmi -A -l app=webmesh -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{" "}{.status.interfaces[0].ipAddress}{"\n"}{end}' > /tmp/webmesh-vmis.txt
  oc run webmesh-check -n "$ns1" --image=registry.access.redhat.com/ubi9/ubi-minimal --restart=Never \
    --command -- sleep 600 >/dev/null 2>&1 || true
  oc wait -n "$ns1" pod/webmesh-check --for=condition=Ready --timeout=120s >/dev/null
  ng=0
  while read -r ns name ip; do
    if out=$(oc exec -n "$ns1" webmesh-check -- curl -s -m 3 "http://${ip}/" 2>/dev/null) && grep -q "Hello from ${name}" <<<"$out"; then
      echo "OK  ${ns}/${name} (${ip})"
    else
      echo "NG  ${ns}/${name} (${ip:-no ip})"; ng=$((ng+1))
    fi
  done < /tmp/webmesh-vmis.txt
  oc delete pod -n "$ns1" webmesh-check --wait=false >/dev/null
  echo "NG count: ${ng}"
fi
