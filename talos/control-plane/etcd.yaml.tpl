{{ if semverCompare ">= 1.15.0-0" (.Node.RuntimeData.TalosVersion | default .TalosVersion) -}}
apiVersion: v1alpha1
kind: EtcdMemberConfig
extraArgs:
  listen-metrics-urls: http://0.0.0.0:2381
advertisedSubnets:
  - 192.168.20.0/24
{{- else -}}
cluster:
  etcd:
    extraArgs:
      listen-metrics-urls: http://0.0.0.0:2381
    advertisedSubnets:
      - 192.168.20.0/24
{{- end }}
