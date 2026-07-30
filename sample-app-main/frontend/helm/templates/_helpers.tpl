{{- define "voyager-frontend.name" -}}
voyager-frontend
{{- end }}

{{- define "voyager-frontend.fullname" -}}
{{ .Release.Name }}
{{- end }}

{{- define "voyager-frontend.labels" -}}
app.kubernetes.io/name: {{ include "voyager-frontend.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
