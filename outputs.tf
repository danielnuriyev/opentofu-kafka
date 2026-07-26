output "kubeconfig" {
  description = "Path to the Kind cluster kubeconfig (from opentofu-kind)"
  value       = local.kubeconfig
}

output "bootstrap_servers" {
  description = "Kafka bootstrap servers (in-cluster)"
  value       = "kafka.kafka.svc.cluster.local:9092"
}

output "bootstrap_servers_local" {
  description = "Kafka bootstrap servers (via port-forward to localhost:9094)"
  value       = "localhost:9094"
}

output "verify" {
  description = "Commands to verify Kafka is running"
  value       = <<-EOT
    export KUBECONFIG=${local.kubeconfig}

    kubectl get pods -n kafka
    kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092
    kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --if-not-exists --topic test --partitions 1 --replication-factor 1
    kubectl exec -n kafka deploy/kafka -- bash -c 'echo hello | /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic test'
    kubectl exec -n kafka deploy/kafka -- /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic test --from-beginning --max-messages 1 --timeout-ms 10000
    kubectl port-forward -n kafka svc/kafka 9094:9094
  EOT
}
