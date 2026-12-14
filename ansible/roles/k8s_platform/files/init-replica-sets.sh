#!/usr/bin/env bash
# Initialise MongoDB replica sets rs0, rs1, rs2 in Kubernetes. Idempotent.
# Usage: init-replica-sets.sh [namespace]
set -euo pipefail
NS="${1:-emergency}"

init_set() {
  local rs="$1"
  local svc="mongo-${rs}"
  local pod0="${svc}-0" pod1="${svc}-1" pod2="${svc}-2"

  echo "== ${rs}: waiting for the StatefulSet"
  kubectl -n "$NS" rollout status "statefulset/${svc}" --timeout=300s

  echo "== ${rs}: waiting for mongod on all 3 pods"
  for pod in "$pod0" "$pod1" "$pod2"; do
    for _ in $(seq 1 60); do
      if kubectl -n "$NS" exec "$pod" -- mongosh --quiet --eval 'db.adminCommand("ping").ok' >/dev/null 2>&1; then
        break
      fi
      sleep 2
    done
  done

  echo "== ${rs}: initiating (if needed)"
  kubectl -n "$NS" exec "$pod0" -- mongosh --quiet --eval "
    try {
      rs.status();
      print('already initialized');
    } catch (error) {
      if (error.code === 94 || error.codeName === 'NotYetInitialized') {
        rs.initiate({
          _id: '${rs}',
          members: [
            { _id: 0, host: '${pod0}.${svc}:27017' },
            { _id: 1, host: '${pod1}.${svc}:27017' },
            { _id: 2, host: '${pod2}.${svc}:27017' }
          ]
        });
        print('INIT_DONE ${rs}');
      } else {
        throw error;
      }
    }"

  echo "== ${rs}: waiting for a PRIMARY"
  local primary=""
  for _ in $(seq 1 90); do
    primary="$(kubectl -n "$NS" exec "$pod0" -- mongosh --quiet --eval \
      'try { const p = rs.status().members.find(m => m.stateStr === "PRIMARY"); print(p ? p.name : ""); } catch (e) { print(""); }' \
      2>/dev/null || true)"
    if [[ -n "$primary" ]]; then
      echo "${rs} primary: ${primary}"
      return 0
    fi
    sleep 2
  done
  echo "${rs}: no primary elected after 180 s" >&2
  return 1
}

init_set rs0
init_set rs1
init_set rs2
