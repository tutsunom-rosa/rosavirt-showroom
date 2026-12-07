# Common settings for the Plan B (multi-user) setup scripts.
# Override any value by exporting it before running a script.
export CLUSTER="${CLUSTER:-prod-zrmm2}"            # ROSA cluster name (rosa list clusters)
export NUM_USERS="${NUM_USERS:-25}"                # user1 .. userN (20 attendees + spares)
export IDP_NAME="${IDP_NAME:-workshop}"            # htpasswd IdP shown on the login page
export METAL_POOL="${METAL_POOL:-metal}"           # machine pool name for bare metal workers
export METAL_INSTANCE_TYPE="${METAL_INSTANCE_TYPE:-m5.metal}"
export METAL_REPLICAS="${METAL_REPLICAS:-3}"
export VM_PASSWORD="${VM_PASSWORD:-rosavirt}"      # cloud-user password inside the RHEL VMs (shown in the guide)
export NS_PREFIX="${NS_PREFIX:-webmesh}"           # per-user namespace: ${NS_PREFIX}-userN
export WORKSHOP_LABEL="${WORKSHOP_LABEL:-workshop=rosavirt}"
