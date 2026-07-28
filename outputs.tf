output "kubeconfig" {
  description = "Path to the Kind cluster kubeconfig (from opentofu-kind)"
  value       = local.kubeconfig
}

output "bootstrap_servers" {
  description = "Kafka bootstrap servers (in-cluster)"
  value       = "kafka-0.kafka-headless.kafka.svc.cluster.local:9092,kafka-1.kafka-headless.kafka.svc.cluster.local:9092"
}

output "bootstrap_servers_local" {
  description = "Kafka bootstrap servers (via port-forward to localhost:8082)"
  value       = "localhost:8082"
}

output "minio_backup_prefix" {
  description = "MinIO path for archived Kafka topic data"
  value       = "s3://kafka/topics/"
}

output "verify" {
  description = "Commands to verify Kafka is running"
  value       = <<-EOT
    export KUBECONFIG=${local.kubeconfig}

    kubectl get pods -n kafka
    kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092
    kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --if-not-exists --topic test --partitions 1 --replication-factor 2
    kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --describe --topic test
    kubectl exec -n kafka kafka-0 -c kafka -- bash -c 'echo hello | /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic test'
    kubectl exec -n kafka kafka-0 -c kafka -- /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic test --from-beginning --max-messages 1 --timeout-ms 10000
    kubectl port-forward -n kafka kafka-0 8082:9094

    # list archived topic data in minio
    kubectl run -n kafka mc --rm -it --restart=Never --image=minio/mc:RELEASE.2025-04-16T18-13-26Z --command -- /bin/sh -c 'mc alias set minio http://minio.minio.svc.cluster.local:9000 admin password && mc ls -r minio/kafka/topics/'
  EOT
}
