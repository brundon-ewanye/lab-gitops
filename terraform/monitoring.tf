resource "kubernetes_namespace" "monitoring" {
  metadata {
    name   = "monitoring"
    labels = { owner = "brundon", env = "lab" }
  }
}

resource "helm_release" "prometheus" {
  name       = "prometheus"
  namespace  = kubernetes_namespace.monitoring.metadata[0].name
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus"
  version    = "31.3.1"
  values = [yamlencode({
    serverFiles = {
      "recording_rules.yml" = {
        groups = [{
          name = "sli"
          rules = [{
            record = "sli:demo_availability:ratio"
            expr   = "kube_deployment_status_replicas_available{namespace='demo',deployment='demo'} / kube_deployment_spec_replicas{namespace='demo',deployment='demo'}"
            labels = { owner = "brundon" }
          }]
        }]
      }
      "alerting_rules.yml" = {
        groups = [{
          name = "demo"
          rules = [{
            alert       = "DemoIndisponible"
            expr        = "sli:demo_availability:ratio < 1"
            "for"       = "2m"
            labels      = { severity = "warning", owner = "brundon" }
            annotations = { summary = "Des replicas de l'application demo ne sont pas disponibles" }
          }]
        }]
      }
    }
    server = {
      retention        = "2d"
      persistentVolume = { enabled = false }
      resources = {
        requests = { cpu = "50m", memory = "128Mi" }
        limits   = { memory = "384Mi" }
      }
    }
    alertmanager = {
      persistence = { enabled = false }
      resources = {
        requests = { cpu = "10m", memory = "32Mi" }
        limits   = { memory = "64Mi" }
      }
    }
    "prometheus-pushgateway" = { enabled = false }
    "kube-state-metrics" = {
      resources = {
        requests = { cpu = "10m", memory = "32Mi" }
        limits   = { memory = "64Mi" }
      }
    }
    "prometheus-node-exporter" = {
      resources = {
        requests = { cpu = "10m", memory = "16Mi" }
        limits   = { memory = "32Mi" }
      }
    }
  })]
}

resource "helm_release" "grafana" {
  name       = "grafana"
  namespace  = kubernetes_namespace.monitoring.metadata[0].name
  repository = "https://grafana.github.io/helm-charts"
  chart      = "grafana"
  version    = "10.5.15"
  values = [yamlencode({
    persistence = { enabled = false }
    resources = {
      requests = { cpu = "50m", memory = "96Mi" }
      limits   = { memory = "192Mi" }
    }
    datasources = {
      "datasources.yaml" = {
        apiVersion = 1
        datasources = [{
          name      = "Prometheus"
          type      = "prometheus"
          url       = "http://prometheus-server"
          access    = "proxy"
          isDefault = true
          }, {
          name   = "Loki"
          type   = "loki"
          url    = "http://loki:3100"
          access = "proxy"
        }]
      }
    }
  })]
}
