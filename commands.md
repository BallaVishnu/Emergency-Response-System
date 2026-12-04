# Find the replica set containing a request or resource (searches all 3 shards).
# Set KIND=requests/resources and ID to the full ID exactly as returned by the API.
KIND=requests ID=req-f418b41e599d; for s in 0 1 2; do svc="mongo-rs${s}"; kubectl exec -n emergency "${svc}-0" -- mongosh "mongodb://${svc}-0.${svc}:27017,${svc}-1.${svc}:27017,${svc}-2.${svc}:27017/emergency?replicaSet=rs${s}" --quiet --eval "const d=db.getSiblingDB('emergency').getCollection('${KIND}').findOne({_id:'${ID}'},{_id:1}); print(d ? 'FOUND in rs${s}: '+JSON.stringify(d) : 'not found in rs${s}');"; done

kubectl get nodes
kubectl get namespaces
kubectl get pods -n emergency
kubectl get sts -n emergency (stateful sets)
kubectl get svc -n emergency (services)

# enter a container
kubectl exec -it POD -n emergency -- bash

# port forward
kubectl port-forward service/api 8000:8000 -n emergency

# go inside mongodb:
kubectl exec -it mongo-rs1-0 -n emergency -- bash mongosh

use emergency

db.requests.findOne({
    _id: "req-YOUR_REQUEST_ID"
})

# describe shards
kubectl describe statefulset mongo-rs0 -n emergency
kubectl describe deployment api -n emergency

# go inside a shard:
kubectl exec mongo-rs1-0 -n emergency -- bash -lc \
'mongosh --quiet \
  --username "$MONGO_INITDB_ROOT_USERNAME" \
  --password "$MONGO_INITDB_ROOT_PASSWORD" \
  --authenticationDatabase admin \
  emergency --eval '\''db.requests.findOne({_id:"req-YOUR_REQUEST_ID"})'\'''


# all pods
kubectl get pods -n emergency
kubectl get pods -n emergency -o wide
kubectl get pods -n emergency -l app=mongo-rs0
kubectl get pods -n emergency -l app=mongo-rs1
kubectl get pods -n emergency -l app=mongo-rs2

# watch live
kubectl get pods -n emergency -w

# volumes
kubectl get pvc
kubectl get pvc -n emergency

# describe
kubectl describe pod POD_NAME -n emergency
kubectl describe deployment api -n emergency
kubectl describe statefulset mongo-rs0 -n emergency
kubectl describe service api -n emergency


# to see which shard has what:
establish port forwarding:
kubectl port-forward -n emergency service/api 8000:8000

# G. Inspect Kubernetes probe configurations
kubectl describe deployment api -n emergency

Check the events and probe failures:
kubectl get events -n emergency --sort-by='.lastTimestamp'


## check mongodb replica shard health
kubectl exec mongo-rs0-0 -n emergency -- bash -lc \
'mongosh --quiet \
  --username "$MONGO_INITDB_ROOT_USERNAME" \
  --password "$MONGO_INITDB_ROOT_PASSWORD" \
  --authenticationDatabase admin \
  --eval '\''rs.status().members.map(m => ({
    name: m.name,
    state: m.stateStr,
    health: m.health
  }))'\'''

# restart pods and deployments
kubectl rollout restart deployment/api -n emergency
kubectl rollout status deployment/api -n emergency

kubectl rollout restart deployment/matching-worker -n emergency
kubectl rollout restart deployment/frontend -n emergency
kubectl rollout restart deployment/rabbitmq -n emergency (--all)

kubectl rollout restart statefulset/mongo-rs0 -n emergency

roll back - kubectl rollout undo deployment/api -n emergency

# scaling
kubectl scale deployment matching-worker --replicas=4 -n emergency
kubectl get deployment matching-worker -n emergency
kubectl get pods -n emergency -l app=matching-worker

or
./scripts/scale-service.sh 4 (matchign worker)
./scripts/scale-service.sh 3 api (api)
./scripts/scale-service.sh 3 frontend

# worker autoscaling
kubectl get hpa -n emergency (check hpa)
kubectl describe hpa matching-worker -n emergency
kubectl get hpa matching-worker -n emergency -w (watch autoscaling)


# cpu usage
kubectl top pods -n emergency
kubectl get events -n emergency



# Heartbeat and health-check status
# Keep this running in one terminal; use another terminal for the curl commands below.
kubectl port-forward -n emergency service/api 8000:8000

# API health: /health is liveness; /health/ready checks MongoDB and RabbitMQ.
curl -i http://localhost:8000/health
curl -i http://localhost:8000/health/ready

# Shared heartbeat registry: API and worker pods should show HEALTHY.
curl -sS http://localhost:8000/storage/status


# Check a worker pod directly. Set WORKER_POD to a name from kubectl get pods.
# Run this port-forward in one terminal, then query it from another.
kubectl port-forward -n emergency pod/WORKER_POD 18000:8000
curl -i http://localhost:18000/health
curl -i http://localhost:18000/health/live
curl -i http://localhost:18000/health/ready

# Simulate a worker instance failure. Kubernetes should replace this pod.
kubectl get pods -n emergency -l app=matching-worker
kubectl delete pod WORKER_POD -n emergency
kubectl get pods -n emergency -l app=matching-worker -w

# After more than HEARTBEAT_TIMEOUT_SECONDS (default 5) plus one monitor pass,
# the deleted pod's old node_id should be UNHEALTHY and the replacement HEALTHY.
sleep 7
curl -sS http://localhost:8000/storage/status

# Check readiness during a RabbitMQ outage. This affects readiness, not the
# heartbeat of a still-running API/worker process.
# Use a direct API pod port-forward because readiness removes it from service endpoints.
kubectl get pods -n emergency -l app=api
kubectl port-forward -n emergency pod/API_POD 18001:8000
# In another terminal, after scaling RabbitMQ down, this should return HTTP 503.
kubectl scale deployment/rabbitmq -n emergency --replicas=0
curl -i http://localhost:18001/health/ready
kubectl scale deployment/rabbitmq -n emergency --replicas=1
kubectl rollout status deployment/rabbitmq -n emergency --timeout=300s

# Watch probe failures, restarts, and replica counts.
# Run the watch in its own terminal; stop it with Ctrl+C.
kubectl get pods -n emergency -w
kubectl describe pods -n emergency -l app=matching-worker
kubectl get events -n emergency --sort-by='.lastTimestamp'

# Scale API or frontend directly; worker count is managed by its CPU HPA (2-6).
./scripts/scale-service.sh 3 api
./scripts/scale-service.sh 3 frontend
./scripts/scale-service.sh 4 matching-worker
kubectl get hpa matching-worker -n emergency -w


# check one single api pod - port forwarding
kubectl get pods -n emergency -l app=api -o wide
kubectl port-forward -n emergency pod/API_POD_NAME 18001:8000

another terminal:
curl -i http://localhost:18001/health/ready
curl -sS http://localhost:18001/storage/status


KIND=requests ID=req-d7fc62849df1
for s in 0 1 2; do
  first="mongo${s}0"
  second="mongo${s}1"
  third="mongo${s}2"
  docker compose exec -T "$first" mongosh \
    "mongodb://${first}:27017,${second}:27017,${third}:27017/emergency?replicaSet=rs${s}" \
    --quiet --eval "const d=db.getSiblingDB('emergency').getCollection('${KIND}').findOne({_id:'${ID}'},{_id:1}); print(d ? 'FOUND in rs${s}: '+JSON.stringify(d) : 'not found in rs${s}');"
done