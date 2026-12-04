## Experiment A: Stop one replica member
you want to stop mongo-rs0-1.

First, check its role:
kubectl exec mongo-rs0-0 -n emergency -- bash -lc \
'mongosh --quiet \
  --username "$MONGO_INITDB_ROOT_USERNAME" \
  --password "$MONGO_INITDB_ROOT_PASSWORD" \
  --authenticationDatabase admin \
  --eval '\''rs.status().members.map(m => ({
    name: m.name,
    state: m.stateStr
  }))'\'''


if mongo-rs0-1 is SECONDARY, delete it:
kubectl delete pod mongo-rs0-1 -n emergency

primary:
kubectl delete pod mongo-rs0-1 -n emergency

check from a surviving member
kubectl exec mongo-rs0-0 -n emergency -- bash -lc \
'mongosh --quiet \
  --username "$MONGO_INITDB_ROOT_USERNAME" \
  --password "$MONGO_INITDB_ROOT_PASSWORD" \
  --authenticationDatabase admin \
  --eval '\''rs.status().members.map(m => ({
    name: m.name,
    state: m.stateStr
  }))'\'''

watch pods:
kubectl get pods -n emergency -w


## stopping entire shard
kubectl scale statefulset mongo-rs1 -n emergency --replicas=0
kubectl get pods -n emergency -l app=mongo-rs1

## restore shard
kubectl scale statefulset mongo-rs1 -n emergency --replicas=3
watch: 
kubectl get pods -n emergency -l app=mongo-rs1 -w

#wait until ready : kubectl rollout status statefulset/mongo-rs1 \
  -n emergency --timeout=300s



## failure
# worker failure
kubectl delete pod -l app=matching-worker -n emergency
kubectl get pods -n emergency -w

## worker liveness probe check
kubectl exec -n emergency WORKER_POD -- sh -c 'kill -STOP 1'

kubectl get pods -n emergency -l app=matching-worker -w
kubectl describe pod WORKER_POD -n emergency


# clear data
for s in 0 1 2; do
  kubectl exec -n emergency "mongo-rs${s}-0" -- mongosh \
    "mongodb://mongo-rs${s}-0.mongo-rs${s}:27017,mongo-rs${s}-1.mongo-rs${s}:27017,mongo-rs${s}-2.mongo-rs${s}:27017/emergency?replicaSet=rs${s}" \
    --quiet --eval "const d=db.getSiblingDB('emergency'); printjson({requests:d.requests.deleteMany({}).deletedCount, resources:d.resources.deleteMany({}).deletedCount})"
done