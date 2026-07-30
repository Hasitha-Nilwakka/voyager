{{- define "voyager-backend.name" -}}
voyager-backend
{{- end }}

{{- define "voyager-backend.fullname" -}}
{{ .Release.Name }}
{{- end }}

{{- define "voyager-backend.labels" -}}
app.kubernetes.io/name: {{ include "voyager-backend.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
