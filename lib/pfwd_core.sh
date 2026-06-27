# shellcheck shell=bash
# Shared registry logic for pfwd.

PFWD_DEFAULT_REGISTRY="${XDG_CONFIG_HOME:-$HOME/.config}/pfwd/registry.json"

pfwd_registry_path() {
  printf '%s\n' "${PFWD_REGISTRY:-$PFWD_DEFAULT_REGISTRY}"
}

pfwd_die() {
  printf 'pfwd: %s\n' "$*" >&2
  exit 1
}

pfwd_validate_name() {
  local name="$1"
  [[ "$name" =~ ^[a-z][a-z0-9-]{1,31}$ ]] || pfwd_die "invalid name: $name"
}

pfwd_validate_port() {
  local port="$1"
  [[ "$port" =~ ^[0-9]+$ ]] || pfwd_die "port must be numeric"
  (( port >= 1 && port <= 65535 )) || pfwd_die "port out of range: $port"
}

pfwd_validate_target() {
  local target="$1"
  local pattern='^[A-Za-z0-9._:-]+$'
  [[ "$target" =~ $pattern ]] || pfwd_die "invalid target: $target"
}

pfwd_validate_note() {
  local note="${1:-}"
  local pattern='^[A-Za-z0-9._:/, -]*$'
  [[ "$note" =~ $pattern ]] || pfwd_die "note contains unsupported characters"
  (( ${#note} <= 80 )) || pfwd_die "note too long"
}

pfwd_init_registry() {
  local file dir
  file="$(pfwd_registry_path)"
  dir="$(dirname "$file")"
  mkdir -p "$dir"
  if [[ ! -f "$file" ]]; then
    printf '{\n  "forwards": []\n}\n' > "$file"
  fi
}

pfwd_load() {
  local file line
  local pattern='"name": "([^"]+)", "port": ([0-9]+), "target": "([^"]+)", "note": "([^"]*)"'
  file="$(pfwd_registry_path)"
  PFWD_NAMES=()
  PFWD_PORTS=()
  PFWD_TARGETS=()
  PFWD_NOTES=()
  [[ -f "$file" ]] || return 0
  while IFS= read -r line; do
    if [[ "$line" =~ $pattern ]]; then
      PFWD_NAMES+=("${BASH_REMATCH[1]}")
      PFWD_PORTS+=("${BASH_REMATCH[2]}")
      PFWD_TARGETS+=("${BASH_REMATCH[3]}")
      PFWD_NOTES+=("${BASH_REMATCH[4]}")
    fi
  done < <(grep -E '^[[:space:]]*\{.*"name":' "$file" || true)
}

pfwd_save() {
  local file tmp i last comma
  file="$(pfwd_registry_path)"
  tmp="${file}.tmp.$$"
  last=$((${#PFWD_NAMES[@]} - 1))
  {
    printf '{\n  "forwards": [\n'
    for ((i=0; i<${#PFWD_NAMES[@]}; i++)); do
      comma=","
      [[ "$i" -eq "$last" ]] && comma=""
      printf '    {"name": "%s", "port": %s, "target": "%s", "note": "%s"}%s\n' "${PFWD_NAMES[$i]}" "${PFWD_PORTS[$i]}" "${PFWD_TARGETS[$i]}" "${PFWD_NOTES[$i]}" "$comma"
    done
    printf '  ]\n}\n'
  } > "$tmp"
  mv "$tmp" "$file"
}

pfwd_port_owner() {
  local port="$1" i
  for ((i=0; i<${#PFWD_PORTS[@]}; i++)); do
    if [[ "${PFWD_PORTS[$i]}" == "$port" ]]; then
      printf '%s\n' "${PFWD_NAMES[$i]}"
      return 0
    fi
  done
  return 1
}

pfwd_name_index() {
  local name="$1" i
  for ((i=0; i<${#PFWD_NAMES[@]}; i++)); do
    if [[ "${PFWD_NAMES[$i]}" == "$name" ]]; then
      printf '%s\n' "$i"
      return 0
    fi
  done
  return 1
}

pfwd_add() {
  local name="$1" port="$2" target="$3" note="${4:-}" owner
  pfwd_validate_name "$name"
  pfwd_validate_port "$port"
  pfwd_validate_target "$target"
  pfwd_validate_note "$note"
  pfwd_init_registry
  pfwd_load
  if owner="$(pfwd_port_owner "$port")"; then
    pfwd_die "port $port already registered to $owner"
  fi
  if pfwd_name_index "$name" >/dev/null; then
    pfwd_die "name already registered: $name"
  fi
  PFWD_NAMES+=("$name")
  PFWD_PORTS+=("$port")
  PFWD_TARGETS+=("$target")
  PFWD_NOTES+=("$note")
  pfwd_save
  printf 'registered %s -> %s (port %s)\n' "$name" "$target" "$port"
}

pfwd_remove() {
  local name="$1" idx i
  local names=() ports=() targets=() notes=()
  pfwd_init_registry
  pfwd_load
  idx="$(pfwd_name_index "$name")" || pfwd_die "name not found: $name"
  for ((i=0; i<${#PFWD_NAMES[@]}; i++)); do
    [[ "$i" == "$idx" ]] && continue
    names+=("${PFWD_NAMES[$i]}")
    ports+=("${PFWD_PORTS[$i]}")
    targets+=("${PFWD_TARGETS[$i]}")
    notes+=("${PFWD_NOTES[$i]}")
  done
  PFWD_NAMES=("${names[@]}")
  PFWD_PORTS=("${ports[@]}")
  PFWD_TARGETS=("${targets[@]}")
  PFWD_NOTES=("${notes[@]}")
  pfwd_save
  printf 'removed %s\n' "$name"
}

pfwd_list() {
  local i
  pfwd_init_registry
  pfwd_load
  printf '%-16s %-6s %-22s %s\n' "NAME" "PORT" "TARGET" "NOTE"
  for ((i=0; i<${#PFWD_NAMES[@]}; i++)); do
    printf '%-16s %-6s %-22s %s\n' "${PFWD_NAMES[$i]}" "${PFWD_PORTS[$i]}" "${PFWD_TARGETS[$i]}" "${PFWD_NOTES[$i]}"
  done
}

pfwd_check() {
  local port="$1" owner
  pfwd_validate_port "$port"
  pfwd_init_registry
  pfwd_load
  if owner="$(pfwd_port_owner "$port")"; then
    printf 'port %s is registered to %s\n' "$port" "$owner"
    return 1
  fi
  printf 'port %s is free\n' "$port"
  return 0
}
