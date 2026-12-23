set -euo pipefail

REAL_TOFU="@REAL_TOFU@"

die() {
  printf 'tofu: %s\n' "$*" >&2
  exit 1
}

args=("$@")
dir="$PWD"
subcommand=""
i=0
while [ "$i" -lt "${#args[@]}" ]; do
  arg="${args[$i]}"
  case "$arg" in
    -chdir=*)
      dir="${arg#-chdir=}"
      ;;
    -chdir)
      i=$((i + 1))
      [ "$i" -lt "${#args[@]}" ] || die "-chdir requires a directory"
      dir="${args[$i]}"
      ;;
    -*)
      ;;
    *)
      subcommand="$arg"
      break
      ;;
  esac
  i=$((i + 1))
done

if [ -z "$subcommand" ]; then
  exec "$REAL_TOFU" "$@"
fi

always_push=0
case "$subcommand" in
  plan|apply)
    always_push=1
    ;;
  destroy|import|refresh|state|taint|untaint|output|show|console)
    ;;
  *)
    exec "$REAL_TOFU" "$@"
    ;;
esac

if [ ! -d "$dir" ]; then
  exec "$REAL_TOFU" "$@"
fi
dir="$(cd "$dir" && pwd -P)"
has_tf=0
for tf_file in "$dir"/*.tf; do
  if [ -e "$tf_file" ]; then
    has_tf=1
    break
  fi
done
if [ ! -d "$dir/.terraform" ] && [ "$has_tf" = "0" ]; then
  exec "$REAL_TOFU" "$@"
fi

lock_file="$(tofu-state lock-file --root "$dir")"
mkdir -p "$(dirname "$lock_file")"
exec 9>"$lock_file"
if ! flock -n 9; then
  die "another tofu-state operation is already running for $dir"
fi
export TOFU_STATE_LOCKED=1

rc=0
tofu-state pull --root "$dir" || rc=$?
if [ "$rc" -ne 0 ]; then
  exit "$rc"
fi

state_file="$dir/terraform.tfstate"
before=""
if [ -f "$state_file" ]; then
  before="$(sha256sum "$state_file" | cut -d' ' -f1)"
fi

set +e
"$REAL_TOFU" "$@"
tofu_rc=$?
set -e

after=""
if [ -f "$state_file" ]; then
  after="$(sha256sum "$state_file" | cut -d' ' -f1)"
fi

push_rc=0
if [ -f "$state_file" ] && { [ "$always_push" = "1" ] || [ "$after" != "$before" ]; }; then
  tofu-state push --root "$dir" || push_rc=$?
  if [ "$push_rc" -ne 0 ]; then
    printf 'tofu: failed to save state to KeePassXC; local state kept at %s\n' "$state_file" >&2
    exit "$push_rc"
  fi
fi

rm -f "$state_file" "${state_file}.backup"
exit "$tofu_rc"
