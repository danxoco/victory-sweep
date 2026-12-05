#!/bin/bash
# victory-sweep (Linux): find the best VIctory-xmem settings for THIS PC.
# Runs the game once per line of a matrix file, by itself, from your last save,
# measures the frame rate of each run, and writes a table you can share.
# It changes none of your saved settings (run.conf is only read).
#
#   ./sweep.sh [-r VICTORY_FOLDER] [-m MINUTES] [-f MATRIX_FILE] [-o WIDTHxHEIGHT] [-n]
#
#   -r  where VIctory-xmem lives (default: $VICTORY_ROOT, ~/VIctory-xmem, /opt/victory/VIctory-xmem)
#   -m  minutes measured per run, 2 to 240 (default 3; the first 60 s are left out of the score)
#   -f  matrix file (default: matrix.conf next to this script's folder)
#   -o  force one output size for every run, e.g. 2560x1440 (default: yours)
#   -n  dry run: print what would be started, start nothing
set -u
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
root=${VICTORY_ROOT:-}; minutes=3; matrix=$here/../matrix.conf; out_size=; dry=
while getopts "r:m:f:o:nh" o; do
  case $o in
    r) root=$OPTARG;; m) minutes=$OPTARG;; f) matrix=$OPTARG;; o) out_size=$OPTARG;; n) dry=1;;
    *) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0;;
  esac
done
if [ -z "$root" ]; then
  for c in "$HOME/VIctory-xmem" /opt/victory/VIctory-xmem "$PWD"; do
    [ -f "$c/run.sh" ] && [ -d "$c/presets" ] && { root=$c; break; }
  done
fi
if [ ! -f "${root:-/nonexistent}/run.sh" ]; then
  echo "VIctory-xmem not found. Say where it is:  ./sweep.sh -r /path/to/VIctory-xmem"; exit 1
fi
root=$(cd "$root" && pwd)
[[ $minutes =~ ^[0-9]+$ ]] && (( minutes >= 2 && minutes <= 240 )) || { echo "-m takes 2 to 240 minutes"; exit 1; }
[ -f "$matrix" ] || { echo "no matrix file: $matrix"; exit 1; }
[ -z "$out_size" ] || [[ $out_size =~ ^[0-9]+x[0-9]+$ ]] || { echo "-o takes WIDTHxHEIGHT, e.g. 2560x1440"; exit 1; }
command -v python3 >/dev/null || { echo "python3 is needed for the results table"; exit 1; }

note() { echo "$1"; command -v notify-send >/dev/null && notify-send -a "victory-sweep" "Settings sweep" "$1" 2>/dev/null; }
running() {
  systemctl --user list-units --state=active --no-legend 'um-*.scope' 2>/dev/null | grep -q . && return 0
  pgrep -f '[v]ictory\.exe run' >/dev/null
}

# The game's own benchmark mode forces 4K + FSR Quality and restarts the game
# afterwards. run-sweep.sh is a copy of run.sh without those two things, so a
# run keeps the settings it is given. It is rebuilt each time from your run.sh.
wrapper=$root/run-sweep.sh
python3 - "$root" <<'PY' || { echo "This VIctory-xmem version has a run.sh this tool does not know. Please open an issue with your commit id."; exit 1; }
import sys
root = sys.argv[1]
s = open(root + '/run.sh').read()
a = s.index('  unset VICTORY_FIDELITYFX_FRAMEGEN VICTORY_FSR_HOST')
b = s.index('  export VICTORY_BVH_BUILDER=$([ "$bench" = rt ]')
s = s[:a] + '  export VICTORY_SKIP_BINK=1   # sweep: keep the settings given, only skip the movies\n' + s[b:]
old = '  if [ -f "$benchdir/bench_stats.txt" ] || (( code != 0 )); then again=1; fi\n'
assert old in s
s = s.replace(old, '  : # sweep: a test run ends here, no restart\n')
open(root + '/run-sweep.sh', 'w').write(s)
PY
chmod +x "$wrapper"

# One line of the matrix: "rt|nort | label | VAR=value ... [PRESET=name]"
# PRESET=name is expanded here from presets/name.conf, so it wins over run.conf.
expand() {
  local tok
  for tok in "$@"; do
    case $tok in
      PRESET=*)
        local f=$root/presets/${tok#PRESET=}.conf
        [ -f "$f" ] || { echo "no preset file: $f" >&2; return 1; }
        echo "VICTORY_PRESET=${tok#PRESET=}"
        grep -E '^[A-Z0-9_]+=' "$f"
        ;;
      *=*) echo "$tok";;
    esac
  done
}

stamp=$(date +%Y%m%d-%H%M%S)
res=$here/../results/$stamp
total=$(grep -cvE '^\s*(#|$)' "$matrix")
if [ -z "$dry" ]; then
  if running; then echo "The game is running. Close it first, then start the sweep again."; exit 2; fi
  mkdir -p "$res"; res=$(cd "$res" && pwd)
  : > "$res/runs.tsv"
  echo "Sweep: $total runs of $minutes min (about $(( total * (minutes + 2) )) minutes). Leave the PC alone."
fi

n=0
while IFS='|' read -r bench label vars; do
  bench=$(echo $bench); label=$(echo $label)
  case $bench in ''|\#*) continue;; rt|nort) ;; *) echo "skipping line (first field must be rt or nort): $bench | $label"; continue;; esac
  n=$((n+1))
  mapfile -t kv < <(expand $vars) || exit 1
  if [ -n "$out_size" ]; then kv+=("VICTORY_OUTPUT=$out_size" "VICTORY_FULLSCREEN_RES=$out_size"); fi
  if [ -n "$dry" ]; then echo "$n/$total [$bench] $label: ${kv[*]:-(your settings)}"; continue; fi
  # the game can take a minute to close
  for _ in $(seq 36); do running || break; sleep 5; done
  if running; then note "Stopped: the game is open. Run the sweep again when you are done."; break; fi
  note "Run $n of $total: $label. About $(( (total - n + 1) * (minutes + 2) )) minutes left."
  before=$(ls "$root"/local/run/play-*.log 2>/dev/null | tail -1)
  sleep 5
  args=(play "VICTORY_BENCH=$bench" "VICTORY_BENCH_MINUTES=$minutes" "${kv[@]}")
  if command -v systemd-run >/dev/null && [ "${SWEEP_DIRECT:-0}" != 1 ]; then
    systemctl --user reset-failed 'vi-sweep-*' 2>/dev/null
    systemd-run --user --collect -q --wait --unit "vi-sweep-$$-$n" --working-directory="$root" "$wrapper" "${args[@]}" </dev/null
  else
    ( cd "$root" && "$wrapper" "${args[@]}" ) </dev/null >/dev/null 2>&1
  fi
  code=$?
  log=$(ls "$root"/local/run/play-*.log 2>/dev/null | tail -1)
  [ "$log" = "$before" ] && log=
  bdir=$(ls -d "$root"/local/benchmark/*-"$bench" 2>/dev/null | tail -1)
  mkdir -p "$res/$n"
  [ -n "$bdir" ] && [ "$bdir" -nt "$res/runs.tsv" ] && cp "$bdir"/bench_stats.txt "$bdir"/screenshot.png "$res/$n/" 2>/dev/null
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$n" "$bench" "$label" "${kv[*]:-}" "$log" "$code" >> "$res/runs.tsv"
  echo "  -> $(tr '\n' ' ' < "$res/$n/bench_stats.txt" 2>/dev/null || echo 'no score (the run did not finish)')"
done < "$matrix"
[ -n "$dry" ] && exit 0

python3 "$here/report.py" "$res" "$root"
note "Sweep done. Results: $res/results.md"
