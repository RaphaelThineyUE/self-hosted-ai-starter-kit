#!/usr/bin/env bash

set -u

ROOT_DIR=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT_DIR"

failures=0

print_section() {
  printf '\n%s\n' "$1"
}

report_ok() {
  printf 'OK   %s\n' "$1"
}

report_fail() {
  printf 'FAIL %s\n' "$1"
  failures=$((failures + 1))
}

check_command() {
  if command -v "$1" >/dev/null 2>&1; then
    report_ok "command available: $1"
  else
    report_fail "missing command: $1"
  fi
}

container_status() {
  docker inspect --format '{{.State.Status}}{{if .State.Health}}|{{.State.Health.Status}}{{end}}' "$1" 2>/dev/null
}

check_container() {
  local name="$1"
  local status

  status=$(container_status "$name")
  if [[ -z "$status" ]]; then
    report_fail "container missing: $name"
    return
  fi

  case "$status" in
    running|running\|healthy|running\|starting)
      report_ok "container $name is $status"
      ;;
    *)
      report_fail "container $name is $status"
      ;;
  esac
}

check_http() {
  local label="$1"
  local url="$2"
  local expected_csv="$3"
  local code
  local output_file

  output_file=$(mktemp)
  code=$(curl -sS -L -o "$output_file" -w '%{http_code}' --max-time 20 "$url" 2>/dev/null || true)
  rm -f "$output_file"

  case ",${expected_csv}," in
    *",${code},"*)
      report_ok "$label responded with HTTP $code"
      ;;
    *)
      report_fail "$label responded with HTTP $code"
      ;;
  esac
}

check_pg() {
  local label="$1"
  local container="$2"
  local user="$3"
  local database="$4"

  if docker exec "$container" pg_isready -U "$user" -d "$database" >/dev/null 2>&1; then
    report_ok "$label accepts connections"
  else
    report_fail "$label is not accepting connections"
  fi
}

print_section "Prerequisites"
check_command docker

print_section "Compose Services"
docker compose ps

print_section "Container State"
check_container n8n
check_container open-webui
check_container ollama
check_container qdrant
check_container self-hosted-ai-starter-kit-postgres-1
check_container supabase-db
check_container supabase-auth
check_container supabase-rest
check_container realtime-dev.supabase-realtime
check_container supabase-kong
check_container supabase-studio

print_section "HTTP Endpoints"
check_http "n8n" "http://localhost:5678/" "200"
check_http "Open WebUI" "http://localhost:3000/" "200"
check_http "Ollama" "http://localhost:11434/api/tags" "200"
check_http "Qdrant" "http://localhost:6333/readyz" "200"
check_http "Supabase Auth" "http://localhost:54321/auth/v1/health" "200,401"
check_http "Supabase REST" "http://localhost:54321/rest/v1/" "200,401"
check_http "Supabase Studio" "http://localhost:3001/" "200"

print_section "Database Readiness"
check_pg "n8n Postgres" "self-hosted-ai-starter-kit-postgres-1" "${POSTGRES_USER:-rapha}" "${POSTGRES_DB:-n8n}"
check_pg "Supabase Postgres" "supabase-db" "postgres" "postgres"

print_section "Summary"
if [[ "$failures" -eq 0 ]]; then
  report_ok "all health checks passed"
  exit 0
fi

report_fail "$failures health check(s) failed"
exit 1