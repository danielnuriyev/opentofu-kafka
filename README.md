# Kafka on Kind (OpenTofu)

Deploys [Apache Kafka](https://kafka.apache.org/) in KRaft mode (no ZooKeeper) onto the Kind cluster created by [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind).

## What it does

- Creates a `kafka` namespace on the Kind cluster
- Runs a single Kafka 4.3.1 broker in combined broker+controller mode (`apache/kafka:4.3.1`)
- Exposes client port `9092` in-cluster and `9094` for the host listener (`localhost:8082` via port-forward)

## Prerequisites

- Kind cluster from [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind) (`https://github.com/danielnuriyev/opentofu-kind/.kubeconfig` must exist)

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
kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092

kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server localhost:9092 \
  --create --if-not-exists --topic test --partitions 1 --replication-factor 1

kubectl exec -n kafka deploy/kafka -- bash -c \
  'echo hello | /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic test'

kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-console-consumer.sh \
  --bootstrap-server localhost:9092 --topic test --from-beginning --max-messages 1 --timeout-ms 10000
```

Expected consumer output includes `hello`.

Connect from your machine:

```bash
kubectl port-forward -n kafka svc/kafka 8082:9094
# bootstrap servers: localhost:8082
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
