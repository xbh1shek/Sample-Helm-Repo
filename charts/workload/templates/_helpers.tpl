{{/*
Return the short application name. nameOverride lets each umbrella dependency
instance have a unique identity even though they all use the same chart.
*/}}
{{- define "workload.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Build a release-scoped resource name, unless the chart user supplied a full
override. Kubernetes resource names are limited to 63 characters.
*/}}
{{- define "workload.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name (include "workload.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{/*
Common metadata labels. Environment comes from the umbrella chart's global
values and is therefore shared by every workload instance.
*/}}
{{- define "workload.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{ include "workload.selectorLabels" . }}
app.kubernetes.io/component: {{ .Values.componentType | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.global }}
{{- with .environment }}
app.kubernetes.io/environment: {{ . | quote }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Stable pod selector labels. Do not add changing values such as chart version
here: Deployment selectors are immutable after creation.
*/}}
{{- define "workload.selectorLabels" -}}
app.kubernetes.io/name: {{ include "workload.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Derive the ConfigMap name from the same release-scoped base used by resources.
*/}}
{{- define "workload.configMapName" -}}
{{- printf "%s-config" (include "workload.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
