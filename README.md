# Kafka on Kind (OpenTofu)

Deploys [Apache Kafka](https://kafka.apache.org/) in KRaft mode (no ZooKeeper) onto the Kind cluster created by [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind).

## What it does

- Creates a `kafka` namespace on the Kind cluster
- Runs a **2-broker** Kafka 4.3.1 cluster in combined broker+controller mode (`apache/kafka:4.3.1`)
- Schedules each broker on a **different Kind worker node** (required pod anti-affinity)
- Uses replication factor **2** for internal and auto-created topics
- Persists broker data on per-pod PVCs
- Ships broker logs to MinIO (`s3://kafka/logs/<pod>/`) via a sidecar on each broker
- Archives topic `test` to MinIO (`s3://kafka/topics/test/test.jsonl`) via a dedicated backup consumer
- Exposes client port `9092` in-cluster; `kafka-0` also exposes `localhost:8082` via port-forward for local clients
- Exposes broker JVM and Kafka JMX metrics to Prometheus via `jmx-exporter` sidecars and a `ServiceMonitor` (requires [opentofu-monitoring](../opentofu-monitoring))

## Prerequisites

- Kind cluster from [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind) (`../opentofu-kind/.kubeconfig` must exist)
- [opentofu-minio](https://github.com/danielnuriyev/opentofu-minio) — log mirroring (`admin` / `password`)
- [opentofu-monitoring](../opentofu-monitoring) — Prometheus Operator (ServiceMonitor CRD)

Deploy monitoring before Kafka if you want Prometheus scraping on first apply.

## Deploy

```bash
tofu init
tofu apply
```

## Verify

Check pods are running:

```bash
export KUBECONFIG=../opentofu-kind/.kubeconfig
kubectl get pods -n kafka
```

Test from inside the cluster:

```bash
kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092

kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server localhost:9092 \
  --create --if-not-exists --topic test --partitions 1 --replication-factor 2

kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server localhost:9092 --describe --topic test

kubectl exec -n kafka kafka-0 -c kafka -- bash -c \
  'echo hello | /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic test'

kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-console-consumer.sh \
  --bootstrap-server localhost:9092 --topic test --from-beginning --max-messages 1 --timeout-ms 10000
```

Expected consumer output includes `hello`. The topic description should show `ReplicationFactor: 2`.

Connect from your machine (port-forward `kafka-0` only):

```bash
kubectl port-forward -n kafka kafka-0 8082:9094
# bootstrap servers: localhost:8082
```

In-cluster bootstrap servers:

```text
kafka-0.kafka-headless.kafka.svc.cluster.local:9092,kafka-1.kafka-headless.kafka.svc.cluster.local:9092
```

List archived topic data in MinIO:

```bash
kubectl run -n kafka mc --rm -it --restart=Never \
  --image=minio/mc:RELEASE.2025-04-16T18-13-26Z --command -- /bin/sh -c '
    mc alias set minio http://minio.minio.svc.cluster.local:9000 admin password
    mc ls -r minio/kafka/topics/
  '
```

If Kafka was redeployed, repair Debezium:

```bash
cd ../opentofu-debezium
tofu apply -replace=null_resource.debezium
```

## Cleanup

```bash
tofu destroy   # removes Kafka from the cluster
```

The Kind cluster is managed separately in [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind).

## Files

| File | Purpose |
|------|---------|
| `main.tf` | Kafka deployment via kubectl |
| `kafka.yaml` | Kafka KRaft Kubernetes manifest |
| `outputs.tf` | Bootstrap servers and verify commands |
