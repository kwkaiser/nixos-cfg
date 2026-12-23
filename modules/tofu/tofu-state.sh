set -euo pipefail
umask 077

KDBX_DB="@KDBX_DB@"
STATE_GROUP="personal/projects/homelab/tfstate"
ATTACHMENT="terraform.tfstate"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/tofu-state"
ROOT_DIR=""
TMP_DIR=""

usage() {
  cat <<'EOF'
Usage: tofu-state <command> [options]

Commands:
  sync [--root DIR] [--all] [--force-local] [--force-remote]
  pull [--root DIR]
  push [--root DIR]
  lock-file [--root DIR]
  entry-path [--root DIR]
EOF
}

die() {
  printf 'tofu-state: %s\n' "$*" >&2
  exit 1
}

warn() {
  printf 'tofu-state: %s\n' "$*" >&2
}

cleanup() {
  if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

make_tmpdir() {
  if [ -z "$TMP_DIR" ]; then
    TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/tofu-state.XXXXXX")"
  fi
  printf '%s' "$TMP_DIR"
}

ensure_password() {
  if [ -n "${SECRETSPEC_KDBX_PASSWORD:-}" ]; then
    return 0
  fi
  printf 'kdbx password: ' >&2
  IFS= read -rs SECRETSPEC_KDBX_PASSWORD || die "password is required"
  printf '\n' >&2
  export SECRETSPEC_KDBX_PASSWORD
}

kp() {
  printf '%s\n' "$SECRETSPEC_KDBX_PASSWORD" | keepassxc-cli "$@"
}

check_db() {
  ensure_password
  [ -f "$KDBX_DB" ] || die "KeePassXC database not found: $KDBX_DB"
  if ! kp ls -q "$KDBX_DB" >/dev/null 2>&1; then
    die "failed to unlock KeePassXC database: $KDBX_DB"
  fi
}

resolve_root() {
  local dir="${1:-$PWD}"
  local workspace=""
  local has_tf=0
  local tf_file=""
  [ -d "$dir" ] || die "directory does not exist: $dir"
  dir="$(cd "$dir" && pwd -P)"
  for tf_file in "$dir"/*.tf; do
    if [ -e "$tf_file" ]; then
      has_tf=1
      break
    fi
  done
  if [ ! -d "$dir/.terraform" ] && [ "$has_tf" = "0" ]; then
    die "not a terraform root (no .tf files): $dir"
  fi
  if [ -f "$dir/.terraform/environment" ]; then
    workspace="$(cat "$dir/.terraform/environment")"
    if [ -n "$workspace" ] && [ "$workspace" != "default" ]; then
      die "non-default workspace '$workspace' is not supported: $dir"
    fi
  fi
  ROOT_DIR="$dir"
}

compute_slug() {
  local raw=""
  local top=""
  local rel=""
  local repo=""
  if top="$(git -C "$ROOT_DIR" rev-parse --show-toplevel 2>/dev/null)"; then
    top="$(cd "$top" && pwd -P)"
    rel="$(realpath --relative-to="$top" "$ROOT_DIR")"
    repo="$(basename "$top")"
    if [ "$rel" = "." ]; then
      raw="$repo"
    else
      raw="$repo/$rel"
    fi
  else
    raw="${ROOT_DIR#/}"
  fi
  printf '%s' "$raw" | sed 's#/#--#g; s/[^A-Za-z0-9._-]/-/g'
}

entry_path() {
  printf '%s/%s' "$STATE_GROUP" "$(compute_slug)"
}

dirty_marker_path() {
  printf '%s/dirty/%s' "$STATE_DIR" "$(compute_slug)"
}

lock_file_path() {
  printf '%s/locks/%s.lock' "$STATE_DIR" "$(compute_slug)"
}

maybe_acquire_lock() {
  if [ "${TOFU_STATE_LOCKED:-}" = "1" ]; then
    return 0
  fi
  local lock_file=""
  lock_file="$(lock_file_path)"
  mkdir -p "$(dirname "$lock_file")"
  exec 9>"$lock_file"
  if ! flock -n 9; then
    die "another tofu-state operation is already running for $(compute_slug)"
  fi
  export TOFU_STATE_LOCKED=1
}

parse_root_arg() {
  ROOT_ARG="$PWD"
  while [ $# -gt 0 ]; do
    case "$1" in
      --root)
        [ $# -ge 2 ] || die "--root requires a directory"
        ROOT_ARG="$2"
        shift 2
        ;;
      --root=*)
        ROOT_ARG="${1#--root=}"
        shift
        ;;
      *)
        die "unknown argument: $1"
        ;;
    esac
  done
}

ensure_group() {
  local parts=()
  local cur=""
  local part=""
  IFS='/' read -r -a parts <<< "$STATE_GROUP"
  for part in "${parts[@]}"; do
    if [ -z "$cur" ]; then
      cur="$part"
    else
      cur="$cur/$part"
    fi
    kp mkdir -q "$KDBX_DB" "$cur" >/dev/null 2>&1 || true
  done
}

entry_exists() {
  local entry="$1"
  kp show -q "$KDBX_DB" "$entry" >/dev/null 2>&1
}

create_entry() {
  local entry="$1"
  ensure_group
  if entry_exists "$entry"; then
    return 0
  fi
  if ! kp add -q "$KDBX_DB" "$entry" >/dev/null 2>&1; then
    if ! entry_exists "$entry"; then
      return 1
    fi
  fi
  return 0
}

import_state() {
  local entry="$1"
  local file="$2"
  if ! create_entry "$entry"; then
    return 1
  fi
  if ! kp attachment-import -q -f "$KDBX_DB" "$entry" "$ATTACHMENT" "$file" >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

export_remote() {
  local entry="$1"
  local out="$2"
  if ! entry_exists "$entry"; then
    return 1
  fi
  if ! kp attachment-export -q "$KDBX_DB" "$entry" "$ATTACHMENT" "$out" >/dev/null 2>&1; then
    return 2
  fi
  return 0
}

validate_state() {
  local file="$1"
  [ -s "$file" ] || die "state file is empty: $file"
  if ! jq empty "$file" >/dev/null 2>&1; then
    die "state file is not valid JSON: $file"
  fi
}

file_hash() {
  local file="$1"
  sha256sum "$file" | cut -d' ' -f1
}

state_serial() {
  local file="$1"
  jq -r '.serial // 0' "$file" 2>/dev/null || printf '0'
}

state_remote_newer() {
  local local_file="$1"
  local remote_file="$2"
  jq -e -n --slurpfile local "$local_file" --slurpfile remote "$remote_file" '
    (($local[0].lineage // "") == ($remote[0].lineage // ""))
    and (($remote[0].serial // 0) > ($local[0].serial // 0))
  ' >/dev/null 2>&1
}

next_backup_path() {
  local local_state="$1"
  local stamp=""
  local backup=""
  local suffix=1
  stamp="$(date +%Y%m%d-%H%M%S)"
  backup="${local_state}.bak.${stamp}"
  while [ -e "$backup" ]; do
    backup="${local_state}.bak.${stamp}.${suffix}"
    suffix=$((suffix + 1))
  done
  printf '%s' "$backup"
}

mark_dirty() {
  local reason="$1"
  local marker=""
  marker="$(dirty_marker_path)"
  mkdir -p "$(dirname "$marker")"
  {
    printf 'root=%s\n' "$ROOT_DIR"
    printf 'entry=%s\n' "$(entry_path)"
    printf 'reason=%s\n' "$reason"
  } >"$marker"
  chmod 600 "$marker"
}

clear_dirty() {
  rm -f "$(dirty_marker_path)"
}

check_not_dirty() {
  local marker=""
  marker="$(dirty_marker_path)"
  if [ -e "$marker" ]; then
    die "dirty state marker exists ($marker); resolve with 'tofu-state sync --force-local' or recover manually"
  fi
}

cmd_pull() {
  parse_root_arg "$@"
  resolve_root "$ROOT_ARG"
  maybe_acquire_lock
  check_db
  check_not_dirty
  local entry=""
  local local_state=""
  local remote_tmp=""
  local rc=0
  entry="$(entry_path)"
  local_state="$ROOT_DIR/terraform.tfstate"
  remote_tmp="$(make_tmpdir)/remote.tfstate"
  export_remote "$entry" "$remote_tmp" || rc=$?
  if [ "$rc" -eq 0 ]; then
    validate_state "$remote_tmp"
    if [ -f "$local_state" ]; then
      if [ "$(file_hash "$local_state")" != "$(file_hash "$remote_tmp")" ]; then
        if state_remote_newer "$local_state" "$remote_tmp"; then
          warn "warning: KeePassXC state for $entry is newer than local state (KeePassXC serial $(state_serial "$remote_tmp"), local serial $(state_serial "$local_state"))"
          die "run 'tofu-state sync --root $ROOT_DIR' to back up the local state and replace it with the KeePassXC state"
        fi
        die "local state differs from KeePassXC entry $entry; run 'tofu-state sync' to resolve or use --force-local/--force-remote"
      fi
    else
      install -m 600 "$remote_tmp" "$local_state"
    fi
    return 0
  fi
  if [ "$rc" -eq 1 ]; then
    if [ -f "$local_state" ]; then
      die "local state exists but KeePassXC entry does not: $entry; run 'tofu-state sync' to seed it"
    fi
    return 0
  fi
  if [ "$rc" -eq 2 ]; then
    if [ -f "$local_state" ]; then
      die "local state exists but entry $entry has no $ATTACHMENT attachment; run 'tofu-state sync' to seed it"
    fi
    return 0
  fi
  die "failed to read state from KeePassXC entry: $entry"
}

cmd_push() {
  parse_root_arg "$@"
  resolve_root "$ROOT_ARG"
  maybe_acquire_lock
  check_db
  local entry=""
  local local_state=""
  entry="$(entry_path)"
  local_state="$ROOT_DIR/terraform.tfstate"
  if [ ! -f "$local_state" ]; then
    die "no local state to push: $local_state"
  fi
  if ! jq empty "$local_state" >/dev/null 2>&1; then
    mark_dirty "invalid local state JSON"
    die "refusing to push invalid state file: $local_state"
  fi
  if ! import_state "$entry" "$local_state"; then
    mark_dirty "attachment import failed"
    die "failed to update KeePassXC entry $entry; local state kept at $local_state"
  fi
  clear_dirty
  warn "updated KeePassXC entry $entry"
}

sync_root() {
  local force_local="$1"
  local force_remote="$2"
  local entry=""
  local local_state=""
  local remote_tmp=""
  local marker=""
  local rc=0
  local local_exists=0
  local remote_exists=0
  local local_hash=""
  local remote_hash=""
  local local_serial=""
  local remote_serial=""
  local answer=""
  local backup_path=""
  entry="$(entry_path)"
  local_state="$ROOT_DIR/terraform.tfstate"
  marker="$(dirty_marker_path)"
  remote_tmp="$(make_tmpdir)/remote.tfstate"
  if [ -f "$local_state" ]; then
    local_exists=1
    if ! jq empty "$local_state" >/dev/null 2>&1; then
      die "local state is not valid JSON: $local_state"
    fi
  fi
  export_remote "$entry" "$remote_tmp" || rc=$?
  if [ "$rc" -eq 0 ]; then
    remote_exists=1
    if ! jq empty "$remote_tmp" >/dev/null 2>&1; then
      die "remote attachment is not valid JSON: $entry"
    fi
  elif [ "$rc" -ne 1 ] && [ "$rc" -ne 2 ]; then
    die "failed to inspect KeePassXC entry: $entry"
  fi
  if [ -e "$marker" ] && [ "$local_exists" = "0" ]; then
    die "dirty marker exists but local state is missing: $marker"
  fi
  if [ "$local_exists" = "1" ] && [ "$remote_exists" = "1" ]; then
    local_hash="$(file_hash "$local_state")"
    remote_hash="$(file_hash "$remote_tmp")"
    if [ "$local_hash" = "$remote_hash" ]; then
      clear_dirty
      printf 'in sync: %s\n' "$entry"
      return 0
    fi
    if [ "$force_local" = "1" ]; then
      if ! import_state "$entry" "$local_state"; then
        mark_dirty "attachment import failed"
        die "failed to update KeePassXC entry $entry; local state kept at $local_state"
      fi
      clear_dirty
      printf 'pushed local state to %s\n' "$entry"
      return 0
    fi
    if [ "$force_remote" = "1" ]; then
      install -m 600 "$remote_tmp" "$local_state"
      clear_dirty
      printf 'overwrote local state from %s\n' "$entry"
      return 0
    fi
    if state_remote_newer "$local_state" "$remote_tmp"; then
      local_serial="$(state_serial "$local_state")"
      remote_serial="$(state_serial "$remote_tmp")"
      warn "warning: KeePassXC state for $entry is newer than local state (KeePassXC serial $remote_serial, local serial $local_serial)"
      backup_path="$(next_backup_path "$local_state")"
      printf 'tofu-state: move %s to %s and replace it with the KeePassXC state? [y/N] ' "$local_state" "$backup_path" >&2
      IFS= read -r answer || answer=""
      case "$answer" in
        y|Y|yes|YES|Yes)
          ;;
        *)
          die "aborted; use --force-local or --force-remote to resolve"
          ;;
      esac
      mv "$local_state" "$backup_path"
      install -m 600 "$remote_tmp" "$local_state"
      clear_dirty
      printf 'backed up local state to %s\n' "$backup_path"
      printf 'updated %s from KeePassXC\n' "$local_state"
      return 0
    fi
    die "state conflict for $entry (local $local_hash, remote $remote_hash); use --force-local or --force-remote"
  fi
  if [ "$local_exists" = "1" ]; then
    if ! import_state "$entry" "$local_state"; then
      mark_dirty "attachment import failed"
      die "failed to seed KeePassXC entry $entry; local state kept at $local_state"
    fi
    clear_dirty
    printf 'seeded %s from local state\n' "$entry"
    return 0
  fi
  if [ "$remote_exists" = "1" ]; then
    clear_dirty
    printf 'already initialized: %s\n' "$entry"
    return 0
  fi
  if entry_exists "$entry"; then
    clear_dirty
    printf 'already initialized (no state yet): %s\n' "$entry"
    return 0
  fi
  if ! create_entry "$entry"; then
    die "failed to create KeePassXC entry: $entry"
  fi
  clear_dirty
  printf 'created %s (no state yet)\n' "$entry"
}

cmd_sync() {
  local root_arg=""
  local all=0
  local force_local=0
  local force_remote=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --root)
        [ $# -ge 2 ] || die "--root requires a directory"
        root_arg="$2"
        shift 2
        ;;
      --root=*)
        root_arg="${1#--root=}"
        shift
        ;;
      --all)
        all=1
        shift
        ;;
      --force-local)
        force_local=1
        shift
        ;;
      --force-remote)
        force_remote=1
        shift
        ;;
      *)
        die "unknown sync argument: $1"
        ;;
    esac
  done
  if [ "$force_local" = "1" ] && [ "$force_remote" = "1" ]; then
    die "--force-local and --force-remote cannot be combined"
  fi
  if [ "$all" = "1" ] && [ -n "$root_arg" ]; then
    die "--all cannot be combined with --root"
  fi
  if [ "$all" = "1" ]; then
    local top=""
    local root=""
    local -a roots=()
    local -a child_args=()
    if ! top="$(git -C "$PWD" rev-parse --show-toplevel 2>/dev/null)"; then
      die "--all requires a git repository"
    fi
    mapfile -t roots < <(
      find "$top" \( -type d \( -name .git -o -name .terraform \) -prune \) -o \( -type f -name '*.tf' -print \) \
        | while IFS= read -r tf_file; do dirname "$tf_file"; done \
        | sort -u
    )
    [ "${#roots[@]}" -gt 0 ] || die "no terraform roots found under $top"
    for root in "${roots[@]}"; do
      child_args=(sync --root "$root")
      if [ "$force_local" = "1" ]; then
        child_args+=(--force-local)
      fi
      if [ "$force_remote" = "1" ]; then
        child_args+=(--force-remote)
      fi
      "$0" "${child_args[@]}"
    done
    return 0
  fi
  resolve_root "${root_arg:-$PWD}"
  maybe_acquire_lock
  check_db
  sync_root "$force_local" "$force_remote"
}

cmd_lock_file() {
  parse_root_arg "$@"
  resolve_root "$ROOT_ARG"
  local lock_file=""
  lock_file="$(lock_file_path)"
  mkdir -p "$(dirname "$lock_file")"
  printf '%s\n' "$lock_file"
}

cmd_entry_path() {
  parse_root_arg "$@"
  resolve_root "$ROOT_ARG"
  printf '%s\n' "$(entry_path)"
}

if [ $# -eq 0 ]; then
  usage >&2
  exit 1
fi

command="$1"
shift
case "$command" in
  sync)
    cmd_sync "$@"
    ;;
  pull)
    cmd_pull "$@"
    ;;
  push)
    cmd_push "$@"
    ;;
  lock-file)
    cmd_lock_file "$@"
    ;;
  entry-path)
    cmd_entry_path "$@"
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage >&2
    exit 1
    ;;
esac
