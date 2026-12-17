# Helm Template Helpers: `indent`, `nindent`, and `toYaml`

Helm templates combine Go-template expressions with YAML. The template's
whitespace and the rendered YAML's indentation both matter: a manifest can look
neat in a template and still render as invalid YAML.

This guide explains three commonly used functions:

- `indent` adds spaces to every line in a string.
- `nindent` starts with a newline, then indents every line.
- `toYaml` serializes a structured Helm value as YAML text.

## 1. `indent` and `nindent`

Suppose a named template returns these labels:

```yaml
app: web
env: prod
```

### Why `indent` can break YAML

This template line is already indented by four spaces:

```yaml
metadata:
  labels:
    {{ include "my.labels" . | indent 4 }}
```

`indent 4` adds four spaces to **every** line, including the first one. The
template's existing four spaces are also present before that first line, so
the rendered YAML becomes:

```yaml
metadata:
  labels:
        app: web
    env: prod
```

The `env` key is aligned as a sibling of `labels` under `metadata`, instead of
being part of the `labels` mapping. The YAML may still parse, but the Kubernetes
object has the wrong structure and will be rejected because `metadata.env` is
not a valid metadata field.

### Use `nindent` for nested YAML

Use the whitespace-trimming marker `{{-` and `nindent` instead:

```yaml
metadata:
  labels:
    {{- include "my.labels" . | nindent 4 }}
```

It renders as:

```yaml
metadata:
  labels:
    app: web
    env: prod
```

The left trim marker (`{{-`) removes the spaces and newline immediately before
the template action. `nindent 4` then starts a new line and indents every line
of the included text by four spaces. This gives the output one consistent
indentation level under `labels:`.

### Quick comparison

| Function | What it does | Typical use |
|---|---|---|
| `indent N` | Adds `N` spaces to every line; does not add a leading newline | Indenting a string when the surrounding template already handles the line break |
| `nindent N` | Adds a newline, then `N` spaces to every line | Inserting a YAML block under a parent key |

For multi-line YAML blocks nested under a key, `nindent` is usually the clearer
choice.

## 2. `toYaml`

Values in `values.yaml` are structured data, such as maps and lists. `toYaml`
serializes that data into a properly formatted YAML string for use in a
template.

For example, the values file might contain:

```yaml
resources:
  limits:
    cpu: 500m
    memory: 512Mi
  requests:
    cpu: 250m
    memory: 256Mi
```

Insert the complete object into a Deployment template with:

```yaml
spec:
  containers:
    - name: app
      image: nginx
      resources:
        {{- toYaml .Values.resources | nindent 8 }}
```

The rendered result is:

```yaml
spec:
  containers:
    - name: app
      image: nginx
      resources:
        limits:
          cpu: 500m
          memory: 512Mi
        requests:
          cpu: 250m
          memory: 256Mi
```

Without serialization, printing a structured value directly may produce an
unhelpful Go representation instead of YAML. `toYaml` preserves the map's
structure, while `nindent 8` positions it beneath `resources:`.

## 3. Why `{{- toYaml ... | nindent N }}` is a common pattern

Consider this template:

```yaml
resources:
  {{- toYaml .Values.resources | nindent 8 }}
```

1. `{{-` trims the newline and spaces before the template action.
2. `toYaml` converts the values object into YAML text.
3. `nindent 8` adds a newline and indents each rendered line by eight spaces.

Together, they keep the template readable and the rendered YAML correctly
nested.

## Common mistakes

- **Using `indent` after already indenting the template action:** the first
  rendered line can end up deeper than the remaining lines.
- **Forgetting a newline before an inserted block:** use `nindent` when the
  block needs to start on its own line.
- **Choosing the wrong indentation depth:** match the number of spaces to the
  desired location in the rendered YAML, not just how the template source
  looks.
- **Printing maps or lists without `toYaml`:** serialize structured values
  before inserting them into a manifest.

When in doubt, render the chart and inspect the output:

```sh
helm template sample-platform charts/platform -f environments/test.yaml
```
