{{- define "projeto-final.name" -}}
{{- .Chart.Name -}}
{{- end -}}

{{- define "projeto-final.labels" -}}
app.kubernetes.io/part-of: {{ include "projeto-final.name" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ .Release.Name }}
environment: {{ .Values.environment }}
{{- end -}}

{{- define "projeto-final.serviceFQDN" -}}
{{- printf "%s.%s.svc.cluster.local" .name .context.Release.Namespace -}}
{{- end -}}

{{/* DNS indicado diretamente nos pods, só quando o kubelet não o tem (dns.nameserver) */}}
{{- define "projeto-final.dns" -}}
{{- if .Values.dns.nameserver }}
dnsPolicy: None
dnsConfig:
  nameservers: [{{ .Values.dns.nameserver | quote }}]
  searches:
    - {{ .Release.Namespace }}.svc.cluster.local
    - svc.cluster.local
    - cluster.local
  options:
    - name: ndots
      value: "5"
{{- end }}
{{- end -}}
