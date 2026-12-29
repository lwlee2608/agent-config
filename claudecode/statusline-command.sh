#!/bin/bash
input=$(cat)

model=$(echo "$input" | jq -r '.model.display_name')
effort=$(echo "$input" | jq -r '.effort.level // empty')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
current_tokens=$(echo "$input" | jq -r '.context_window.total_input_tokens // empty')
max_tokens=$(echo "$input" | jq -r '.context_window.context_window_size // empty')
five_hour_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
five_hour_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
total_cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')
transcript=$(echo "$input" | jq -r '.transcript_path // empty')
cwd=$(echo "$input" | jq -r '.workspace.current_dir // empty')
cwd=${cwd/#$HOME/'~'}
session_id=$(echo "$input" | jq -r '.session_id // empty')
# Undocumented: statusline input has no Remote Control field, so read Claude Code's session registry
remote=$(jq -r --arg id "$session_id" 'select(.sessionId == $id) | .bridgeSessionId // empty' ~/.claude/sessions/*.json 2>/dev/null)

if [ -f "$transcript" ]; then
  read -r cached uncached elapsed last_call ttl < <(jq -nr '
    reduce inputs as $e ({u: {}, s: null, a: null, c: null, ttl: 300};
        (if $e.message.usage then .u[($e.requestId // $e.uuid)] = $e.message.usage else . end)
      | (if $e.message.usage and $e.timestamp and ($e.isSidechain | not)
         then .c = $e.timestamp
            | .ttl = (($e.message.usage.cache_creation // {}) as $cc
                | if ($cc.ephemeral_1h_input_tokens // 0) > 0 then 3600
                  elif ($cc.ephemeral_5m_input_tokens // 0) > 0 then 300
                  else .ttl end)
         else . end)
      | (if $e.type == "user" and $e.origin.kind == "human" and ($e.isSidechain | not)
         then .s = $e.timestamp | .a = null
         elif $e.type == "assistant" and $e.timestamp
         then .a = $e.timestamp
         else . end))
    | [([.u[]] | map(.cache_read_input_tokens // 0) | add // 0),
       ([.u[]] | map((.input_tokens // 0) + (.cache_creation_input_tokens // 0)) | add // 0),
       (if .s and .a
        then ((.a[0:19] + "Z" | fromdateiso8601) - (.s[0:19] + "Z" | fromdateiso8601))
        else "-" end),
       (if .c then (.c[0:19] + "Z" | fromdateiso8601) else "-" end),
       .ttl]
    | @tsv' "$transcript" 2>/dev/null)
  name=$(grep -o '"customTitle":"[^"]*"' "$transcript" | tail -1 | cut -d'"' -f4)
  [ -z "$name" ] && name=$(grep -o '"aiTitle":"[^"]*"' "$transcript" | tail -1 | cut -d'"' -f4)
fi

fmt_k() {
  awk -v n="$1" 'BEGIN { printf "%dk", int(n / 1000 + 0.5) }'
}

fmt_d() {
  awk -v n="$1" 'BEGIN {
    n = int(n)
    if (n < 60) printf "%ds", n
    else if (n < 3600) printf "%dm%02ds", n / 60, n % 60
    else printf "%dh%02dm", n / 3600, (n % 3600) / 60
  }'
}

fmt_t() {
  awk -v n="$1" 'BEGIN { if (n < 1000) printf "%d", n; else printf "%.1fk", n / 1000 }'
}

c() { printf '\033[0m\033[%sm%s\033[0m\033[2m' "$1" "$2"; }

[ -n "$name" ] && name="$(c '1;38;5;250' "$name")"
[ -n "$remote" ] && name="${name:+$name }$(c '38;5;114' "󰑔")"
line="$(c '38;5;180' "$model")"
[ -n "$name" ] && line="$name • $line"
[ -n "$effort" ] && line="$line $(c '38;5;255' "[$effort]")"
head="$line"
line=""

window="${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-$max_tokens}"

if [ -n "$current_tokens" ] && [ -n "$window" ] && [ "$window" -gt 0 ] 2>/dev/null; then
  used_int=$(awk -v c="$current_tokens" -v w="$window" 'BEGIN { printf "%d", (c * 100 / w) + 0.5 }')
elif [ -n "$used" ]; then
  used_int=$(printf '%.0f' "$used")
fi

if [ -n "$used_int" ]; then
  width=18
  filled=$(( used_int * width / 100 ))
  [ "$filled" -gt "$width" ] && filled=$width
  empty=$(( width - filled ))

  ctx='38;5;252'
  if [ -n "$current_tokens" ]; then
    if [ "$current_tokens" -lt 200000 ]; then ctx='38;5;114'
    elif [ "$current_tokens" -le 500000 ]; then ctx='38;5;221'
    else ctx='38;5;167'
    fi
  fi

  esc=$'\033'
  bar="${esc}[0m${esc}[${ctx}m"
  for ((i = 0; i < filled; i++)); do bar+="━"; done
  bar+="${esc}[38;5;238m"
  for ((i = 0; i < empty; i++)); do bar+="━"; done
  bar+="${esc}[0m${esc}[2m"

  line="$line  $(c '38;5;250' '[')$bar$(c '38;5;250' ']') $(c "$ctx" "${used_int}%")"

  if [ -n "$current_tokens" ] && [ -n "$window" ]; then
    cur_k=$(fmt_k "$current_tokens")
    win_k=$(fmt_k "$window")
    line="$line  $(c "$ctx" "${cur_k} / ${win_k}") $(c '38;5;250' tokens)"
  fi
fi

if [ -n "$total_cost" ]; then
  cost_str=$(c '38;5;250' "$(awk -v c="$total_cost" 'BEGIN { printf "$%.2f", c }')")
  if [ -n "$cached" ] && [ $((cached + uncached)) -gt 0 ]; then
    hit=$(awk -v r="$cached" -v u="$uncached" 'BEGIN { printf "%d", (r * 100 / (r + u)) + 0.5 }')
    cost_str="$cost_str (${hit}% cached, $(fmt_t "$uncached") new)"
  fi
  head="$head • $cost_str"
fi

if [ -n "$elapsed" ] && [ "$elapsed" != "-" ] 2>/dev/null; then
  line="$line • 󰔟 $(fmt_d "$elapsed")"
fi

if [ -n "$last_call" ] && [ "$last_call" != "-" ]; then
  left=$(( last_call + ttl - $(date +%s) ))
  if [ "$left" -gt 0 ]; then
    line="$line • $(c '38;5;208' "󰈸") $(fmt_d "$left")"
  else
    line="$line • $(c '38;5;51' "󰜗 cold")"
  fi
fi

# if [ -n "$five_hour_pct" ]; then
#   five_int=$(printf '%.0f' "$five_hour_pct")
#   rate_str="5h: ${five_int}%"
#   if [ -n "$five_hour_reset" ]; then
#     reset_time=$(date -d "@$five_hour_reset" +"%-I:%M%p" 2>/dev/null | tr 'AP' 'ap')
#     [ -n "$reset_time" ] && rate_str="$rate_str (resets $reset_time)"
#   fi
#   line="$line  •  $rate_str"
# fi

line="${line#  }"
line="${line# • }"
printf "\033[2m%s\033[0m" "$head"
[ -n "$line" ] && printf "\n\033[2m%s\033[0m" "$line"
folder="${cwd##*/}"
[ -n "$cwd" ] && printf "\n%s\033[0m" "$(c '38;5;240' "${cwd%"$folder"}")$(c '38;5;250' "$folder")"
