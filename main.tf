terraform {
  required_version = ">= 1.12.5"

  backend "local" {
    path = ".terraform.tfstate"
  }

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.3.0"
    }
  }
}

locals {
  kubeconfig = "${path.module}/../opentofu-kind/.kubeconfig"
}

resource "null_resource" "kafka" {
  triggers = {
    manifest      = filemd5("${path.module}/kafka.yaml")
    kubeconfig    = local.kubeconfig
    manifest_path = "${path.module}/kafka.yaml"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -euo pipefail
      test -f "${local.kubeconfig}" || { echo "Kubeconfig not found. Run tofu apply in opentofu-kind first."; exit 1; }
      kubectl --kubeconfig="${local.kubeconfig}" get namespace minio >/dev/null || { echo "MinIO namespace not found. Run tofu apply in opentofu-minio first."; exit 1; }
      kubectl --kubeconfig="${local.kubeconfig}" get crd servicemonitors.monitoring.coreos.com >/dev/null || {
        echo "ServiceMonitor CRD not found. Run tofu apply in opentofu-monitoring first."
        exit 1
      }
      kubectl --kubeconfig="${local.kubeconfig}" wait --for=delete namespace/kafka --timeout=120s 2>/dev/null || true
      kubectl --kubeconfig="${local.kubeconfig}" apply -f "${path.module}/kafka.yaml"
      kubectl --kubeconfig="${local.kubeconfig}" wait --for=condition=ready pod/kafka-0 pod/kafka-1 -n kafka --timeout=600s

      kafka_targets_up=false
      for i in $(seq 1 36); do
        if kubectl --kubeconfig="${local.kubeconfig}" exec -n monitoring \
          prometheus-kube-prometheus-prometheus-0 -c prometheus -- \
          wget -qO- 'http://localhost:9090/api/v1/query?query=count(up{service="kafka"}==1)' 2>/dev/null \
          | grep -q '"value":\[.*,"2"\]'; then
          echo "kafka prometheus targets up (2/2)"
          kafka_targets_up=true
          break
        fi
        sleep 5
      done
      if [ "$kafka_targets_up" != true ]; then
        echo "Kafka Prometheus targets did not become ready (check Prometheus targets UI)"
        exit 1
      fi
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      kubectl --kubeconfig="${self.triggers.kubeconfig}" delete -f "${self.triggers.manifest_path}" --ignore-not-found --wait=false
    EOT
  }
}
