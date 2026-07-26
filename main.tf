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
      kubectl --kubeconfig="${local.kubeconfig}" wait --for=delete namespace/kafka --timeout=120s 2>/dev/null || true
      kubectl --kubeconfig="${local.kubeconfig}" apply -f "${path.module}/kafka.yaml"
      kubectl --kubeconfig="${local.kubeconfig}" wait --for=condition=ready pod -l app=kafka -n kafka --timeout=300s
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      kubectl --kubeconfig="${self.triggers.kubeconfig}" delete -f "${self.triggers.manifest_path}" --ignore-not-found --wait=false
    EOT
  }
}
