#!/usr/bin/env bash
# Download or stream episodes from miraculous.now as MKV (video + audio + optional subtitles).
set -euo pipefail

# ---------------------------------------------------------------------------
# Constants & defaults
# ---------------------------------------------------------------------------
readonly SITE_BASE="https://miraculous.now"
readonly INTERNAL_BASE="https://internal.miraculous.now"
readonly USER_AGENT="Mozilla/5.0"

readonly CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/miraculous-now"
readonly STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/miraculous-now"
readonly STATE_FILE="${STATE_DIR}/state"

readonly HEX_MAUVE="#cba6f7"
readonly HEX_TEXT="#cdd6f4"
readonly HEX_SUBTEXT="#a6adc8"

readonly LANG_MENU_ITEMS=(
	"Français (fr)"
	"English (en)"
	"Türkçe (tr)"
	"Español (es)"
	"Deutsch (de)"
	"Italiano (it)"
	"Português (pt)"
	"Russian (ru)"
	"Arabic (ar)"
	"Japanese (ja)"
)
readonly LANG_MENU_CODES=(fr en tr es de it pt ru ar ja)

SEASON="6"
EPISODE="609"
LANG_CODE="fr"
SUB_LANG="tr"
OUTPUT=""
OUTPUT_SET=0
OUTDIR=""
LIMIT_SECONDS=""
JOBS="16"
MODE="download" # download | watch | url | urls
MODE_SET=0
MPV_EXTRA_ARGS=()
FORCE_TUI=0
KEEP_CACHE=0
ARGS_GIVEN=0

# Runtime state
TMPDIR_WORK=""
BG_PIDS=()
ACTIVE_PART_DIRS=()
LAST_BUCKET=-1

EP_CODES=()
EP_TITLES=()
EP_LABELS=()
EP_TITLE=""
SEASON_VALUES=()

# ANSI colors (initialized in setup_colors)
C_MAUVE=""
C_TEXT=""
C_GREEN=""
C_RED=""
C_RESET=""

# ---------------------------------------------------------------------------
# Logging, colors & cleanup
# ---------------------------------------------------------------------------
setup_colors() {
	if { [[ -t 1 ]] || [[ -t 2 ]]; } && [[ -n "${TERM:-}" && "$TERM" != "dumb" && -z "${NO_COLOR:-}" ]]; then
		C_MAUVE=$'\033[38;2;203;166;247m'
		C_TEXT=$'\033[38;2;205;214;244m'
		C_GREEN=$'\033[38;2;166;227;161m'
		C_RED=$'\033[38;2;243;139;168m'
		C_RESET=$'\033[0m'
	fi
}

is_tty() {
	[[ -t 0 && -t 1 ]]
}

log_info() {
	printf '%s%s%s\n' "$C_TEXT" "$*" "$C_RESET" >&2
}

log_warn() {
	printf '%sWarning: %s%s\n' "$C_MAUVE" "$*" "$C_RESET" >&2
}

log_err() {
	printf '%sError: %s%s\n' "$C_RED" "$*" "$C_RESET" >&2
}

die() {
	log_err "$*"
	exit 1
}

require_cmds() {
	local cmd
	for cmd in "$@"; do
		command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is not installed."
	done
}

cleanup() {
	local pid dir
	for pid in "${BG_PIDS[@]}"; do
		if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
			kill "$pid" 2>/dev/null || true
			sleep 0.05
			if kill -0 "$pid" 2>/dev/null; then
				kill -9 "$pid" 2>/dev/null || true
			fi
			wait "$pid" 2>/dev/null || true
		fi
	done
	BG_PIDS=()

	for dir in "${ACTIVE_PART_DIRS[@]}"; do
		if [[ -n "$dir" && -d "$dir" ]]; then
			rm -f "${dir}"/*.part 2>/dev/null || true
		fi
	done
	ACTIVE_PART_DIRS=()

	if [[ -n "$TMPDIR_WORK" && -d "$TMPDIR_WORK" ]]; then
		rm -rf "$TMPDIR_WORK"
	fi
	TMPDIR_WORK=""
}

on_signal() {
	local code="$1"
	printf '\n' >&2
	exit "$code"
}

init_workdir() {
	if [[ -z "$TMPDIR_WORK" ]]; then
		TMPDIR_WORK="$(mktemp -d)"
	fi
}

load_state() {
	[[ -r "$STATE_FILE" ]] || return 0
	local key val
	while IFS='=' read -r key val; do
		case "$key" in
		SEASON)
			if [[ "$val" =~ ^[0-9]+$ ]] && ((10#$val > 0)); then
				SEASON="$((10#$val))"
			fi
			;;
		EPISODE)
			if [[ "$val" =~ ^[A-Za-z0-9]+$ ]]; then
				EPISODE="$val"
			fi
			;;
		LANG_CODE)
			if [[ "$val" =~ ^[A-Za-z0-9_-]+$ ]]; then
				LANG_CODE="$val"
			fi
			;;
		SUB_LANG)
			if [[ -z "$val" || "$val" =~ ^[A-Za-z0-9_-]+$ ]]; then
				SUB_LANG="$val"
			fi
			;;
		MODE)
			if [[ "$val" == "download" || "$val" == "watch" ]]; then
				MODE="$val"
			fi
			;;
		esac
	done <"$STATE_FILE"
}

save_state() {
	mkdir -p "$STATE_DIR" 2>/dev/null || return 0
	local tmp_file="${STATE_FILE}.tmp.$$"
	if {
		printf 'SEASON=%s\n' "$SEASON"
		printf 'EPISODE=%s\n' "$EPISODE"
		printf 'LANG_CODE=%s\n' "$LANG_CODE"
		printf 'SUB_LANG=%s\n' "$SUB_LANG"
		printf 'MODE=%s\n' "$MODE"
	} >"$tmp_file" 2>/dev/null; then
		mv -f "$tmp_file" "$STATE_FILE" 2>/dev/null || rm -f "$tmp_file" 2>/dev/null || true
	else
		rm -f "$tmp_file" 2>/dev/null || true
	fi
}

# ---------------------------------------------------------------------------
# Usage & CLI parsing
# ---------------------------------------------------------------------------
usage() {
	local prog
	prog="$(basename "$0")"
	cat <<EOF
Usage: $prog [OPTIONS]

Download or stream an episode from miraculous.now as a single MKV with video,
chosen audio language, and optional subtitles muxed in and saved as a .vtt sidecar.
Running with no arguments in a terminal launches the interactive gum TUI.

Options:
  --season NUM          Season number, default: $SEASON
  --episode CODE        Episode code, e.g. 609, default: $EPISODE
  --lang CODE           Audio language code, default: $LANG_CODE
  --sub-lang CODE       Subtitle language code, default: $SUB_LANG
  --no-subs             Disable subtitles
  --output FILE         Output MKV file path, overrides --dir and default name
  --dir DIR             Directory to save the MKV into, default: current dir
  --seconds NUM         Download only the first NUM seconds for a quick test
  --jobs NUM            Parallel segment downloads, default: $JOBS
  --keep-cache          Keep downloaded segment cache after completion
  --watch, --play       Stream directly in mpv without saving anything
  --mpv-arg ARG         Pass an extra argument to mpv, repeatable; also --mpv-arg=ARG
  --url                 Print only the master m3u8 URL to stdout
  --urls                Print master, video, audio, and subtitle URLs to stdout
  --tui                 Force interactive gum TUI even when flags are given
  -h, --help            Show this help message and exit

Examples:
  $prog
  $prog --season 6 --episode 609 --lang fr
  $prog --season 1 --episode 101 --lang en --sub-lang en --output my_ep.mkv
  $prog --watch --mpv-arg=--no-cache
  $prog --urls
EOF
}

set_mode() {
	local new_mode="$1"
	if [[ "$MODE_SET" -eq 1 && "$MODE" != "$new_mode" ]]; then
		die "Conflicting mode flags: cannot combine '--${MODE}' with '--${new_mode}'."
	fi
	MODE="$new_mode"
	MODE_SET=1
}

parse_args() {
	ARGS_GIVEN=$#
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--season)
			[[ $# -ge 2 ]] || die "Missing value for --season"
			SEASON="$2"
			shift 2
			;;
		--episode)
			[[ $# -ge 2 ]] || die "Missing value for --episode"
			EPISODE="$2"
			shift 2
			;;
		--lang)
			[[ $# -ge 2 ]] || die "Missing value for --lang"
			LANG_CODE="$2"
			shift 2
			;;
		--sub-lang)
			[[ $# -ge 2 ]] || die "Missing value for --sub-lang"
			SUB_LANG="$2"
			shift 2
			;;
		--no-subs)
			SUB_LANG=""
			shift
			;;
		--output)
			[[ $# -ge 2 ]] || die "Missing value for --output"
			OUTPUT="$2"
			OUTPUT_SET=1
			shift 2
			;;
		--dir)
			[[ $# -ge 2 ]] || die "Missing value for --dir"
			OUTDIR="$2"
			shift 2
			;;
		--seconds)
			[[ $# -ge 2 ]] || die "Missing value for --seconds"
			LIMIT_SECONDS="$2"
			shift 2
			;;
		--jobs)
			[[ $# -ge 2 ]] || die "Missing value for --jobs"
			JOBS="$2"
			shift 2
			;;
		--keep-cache)
			KEEP_CACHE=1
			shift
			;;
		--watch | --play)
			set_mode "watch"
			shift
			;;
		--mpv-arg)
			[[ $# -ge 2 ]] || die "Missing value for --mpv-arg"
			MPV_EXTRA_ARGS+=("$2")
			shift 2
			;;
		--mpv-arg=*)
			MPV_EXTRA_ARGS+=("${1#--mpv-arg=}")
			shift
			;;
		--url)
			set_mode "url"
			shift
			;;
		--urls)
			set_mode "urls"
			shift
			;;
		--tui)
			FORCE_TUI=1
			shift
			;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			die "Unknown argument: $1 (try --help)"
			;;
		esac
	done
}

validate_args() {
	[[ "$SEASON" =~ ^[0-9]+$ ]] || die "Invalid --season '$SEASON' (must be a positive integer)."
	SEASON="$((10#$SEASON))"
	((SEASON > 0)) || die "Invalid --season '$SEASON' (must be >= 1)."

	[[ "$EPISODE" =~ ^[A-Za-z0-9]+$ ]] || die "Invalid --episode '$EPISODE' (alphanumeric only)."
	[[ "$LANG_CODE" =~ ^[A-Za-z0-9_-]+$ ]] || die "Invalid --lang '$LANG_CODE'."
	if [[ -n "$SUB_LANG" ]]; then
		[[ "$SUB_LANG" =~ ^[A-Za-z0-9_-]+$ ]] || die "Invalid --sub-lang '$SUB_LANG'."
	fi

	[[ "$JOBS" =~ ^[0-9]+$ ]] || die "Invalid --jobs '$JOBS' (must be a positive integer)."
	((JOBS >= 1)) || die "Invalid --jobs '$JOBS' (must be >= 1)."

	if [[ "$OUTPUT_SET" -eq 1 && -z "$OUTPUT" ]]; then
		die "Invalid --output: path cannot be empty."
	fi

	if [[ -n "$LIMIT_SECONDS" ]]; then
		awk -v v="$LIMIT_SECONDS" 'BEGIN { exit !(v ~ /^[0-9]+(\.[0-9]+)?$/ && v + 0 > 0) }' ||
			die "Invalid --seconds '$LIMIT_SECONDS' (must be a positive number)."
	fi
}

# ---------------------------------------------------------------------------
# HTTP & HLS playlist helpers
# ---------------------------------------------------------------------------
http_get() {
	local url="$1" out="$2" retries="${3:-3}"
	curl -fsSL --compressed \
		--retry "$retries" \
		--retry-all-errors \
		--retry-delay 2 \
		--connect-timeout 15 \
		--max-time 60 \
		-A "$USER_AGENT" \
		-o "$out" \
		"$url"
}

curl_cfg_escape() {
	local s="$1"
	s="${s//\\/\\\\}"
	s="${s//\"/\\\"}"
	printf '%s' "$s"
}

strip_cr_inplace() {
	local file="$1"
	tr -d '\r' <"$file" >"${file}.norm"
	mv -f "${file}.norm" "$file"
}

url_parts() {
	# Outputs: scheme<TAB>origin<TAB>dir
	awk -v u="$1" 'BEGIN {
		sub(/\?.*$/, "", u)
		sub(/#.*$/, "", u)
		scheme = "https"
		if (match(u, /^[A-Za-z][A-Za-z0-9+.-]*:\/\//)) {
			scheme = substr(u, 1, RLENGTH - 3)
			rest = substr(u, RLENGTH + 1)
		} else {
			rest = u
		}
		slash = index(rest, "/")
		if (slash > 0) {
			host = substr(rest, 1, slash - 1)
			path = substr(rest, slash)
		} else {
			host = rest
			path = "/"
		}
		origin = scheme "://" host
		dir = path
		sub(/[^\/]*$/, "", dir)
		if (dir == "") dir = "/"
		printf "%s\t%s\t%s\n", scheme, origin, origin dir
	}'
}

resolve_url() {
	local base="$1" rel="$2"
	local scheme origin dir
	IFS=$'\t' read -r scheme origin dir < <(url_parts "$base")
	case "$rel" in
	http://* | https://*) printf '%s\n' "$rel" ;;
	//*) printf '%s:%s\n' "$scheme" "$rel" ;;
	/*) printf '%s%s\n' "$origin" "$rel" ;;
	*) printf '%s%s\n' "$dir" "$rel" ;;
	esac
}

select_video_stream() {
	local master_file="$1" base_url="$2"
	local rel
	rel="$(awk '
		/^#EXT-X-STREAM-INF:/ {
			bw = 0
			if (match($0, /BANDWIDTH=[0-9]+/)) {
				bw = substr($0, RSTART + 10, RLENGTH - 10) + 0
			}
			want_uri = 1
			next
		}
		want_uri && !/^#/ && NF {
			if (!found || bw >= best_bw) {
				best_bw = bw
				best_uri = $0
				found = 1
			}
			want_uri = 0
		}
		END {
			if (found) print best_uri
		}
	' "$master_file")"
	[[ -n "$rel" ]] || return 1
	resolve_url "$base_url" "$rel"
}

find_media_track() {
	# Works for both standard #EXT-X-MEDIA and miraculous.now #MAMDEPRESJE:TYPE=SUBTITLES
	local master_file="$1" base_url="$2" track_type="$3" lang="$4"
	local rel
	rel="$(awk -v t="$track_type" -v l="$lang" '
		index($0, "TYPE=" t) > 0 && index($0, "LANGUAGE=\"" l "\"") > 0 {
			if (match($0, /URI="[^"]*"/)) {
				print substr($0, RSTART + 5, RLENGTH - 6)
				exit
			}
		}
	' "$master_file")"
	[[ -n "$rel" ]] || return 1
	resolve_url "$base_url" "$rel"
}

parse_seasons_from_html() {
	local html_file="$1"
	local raw vals v
	SEASON_VALUES=()

	raw="$(grep -o 'seasonsAvailable = \[[^]]*\]' "$html_file" | head -n 1 || true)"
	vals="$(printf '%s\n' "$raw" | grep -o '"[0-9][0-9]*"' | tr -d '"' | sort -nu || true)"
	while IFS= read -r v; do
		[[ "$v" =~ ^[0-9]+$ ]] && SEASON_VALUES+=("$((10#$v))")
	done <<<"$vals"

	if [[ "${#SEASON_VALUES[@]}" -eq 0 ]]; then
		SEASON_VALUES=(1 2 3 4 5 6 7)
	fi
}

parse_episodes_from_html() {
	local html_file="$1"
	local codes_file="${TMPDIR_WORK}/ep_codes.txt"
	local titles_file="${TMPDIR_WORK}/ep_titles.txt"
	local pairs_file="${TMPDIR_WORK}/ep_pairs.txt"
	local nc nt code title suf num

	EP_CODES=()
	EP_TITLES=()
	EP_LABELS=()

	grep -o 'id="ep-thumb-[^"]*"' "$html_file" |
		sed -E 's/.*ep-thumb-([A-Za-z0-9]+)".*/\1/' >"$codes_file" || true

	grep -o 'class="season-episode-title">[^<]*' "$html_file" |
		sed -E "s/.*class=\"season-episode-title\">//; s/[[:space:]]+$//; s/&amp;/\\&/g; s/&#0?39;/'/g; s/&apos;/'/g; s/&quot;/\"/g; s/&lt;/</g; s/&gt;/>/g" >"$titles_file" || true

	nc="$(wc -l <"$codes_file")"
	nt="$(wc -l <"$titles_file")"
	[[ "$nc" -ge 1 && "$nc" -eq "$nt" ]] || return 1

	paste "$codes_file" "$titles_file" | LC_ALL=C sort -t $'\t' -k1,1n >"$pairs_file"
	while IFS=$'\t' read -r code title; do
		[[ -n "$code" ]] || continue
		suf="${code: -2}"
		if [[ "$suf" =~ ^[0-9]+$ ]]; then
			num="$((10#$suf))"
			EP_LABELS+=("$(printf 'E%02d — %s' "$num" "$title")")
		else
			EP_LABELS+=("${code} — ${title}")
		fi
		EP_CODES+=("$code")
		EP_TITLES+=("$title")
	done <"$pairs_file"

	[[ "${#EP_CODES[@]}" -gt 0 ]]
}

# ---------------------------------------------------------------------------
# Interactive gum TUI
# ---------------------------------------------------------------------------
gum_choose_kv() {
	# $1=header $2=selected_label $3..="Label<TAB>Value"
	local header="$1" selected="$2"
	shift 2
	local args=(
		--header "$header"
		--header.foreground "$HEX_MAUVE"
		--cursor.foreground "$HEX_MAUVE"
		--selected.foreground "$HEX_MAUVE"
		--item.foreground "$HEX_TEXT"
		--label-delimiter $'\t'
		--height 15
	)
	if [[ -n "$selected" ]]; then
		args+=(--selected "${selected//,/\\,}")
	fi
	gum choose "${args[@]}" "$@"
}

lang_label_for_code() {
	local target="$1" i
	for ((i = 0; i < ${#LANG_MENU_CODES[@]}; i++)); do
		if [[ "${LANG_MENU_CODES[$i]}" == "$target" ]]; then
			printf '%s\n' "${LANG_MENU_ITEMS[$i]}"
			return 0
		fi
	done
	return 1
}

mode_label() {
	case "$1" in
	download) printf 'Download here · MKV\n' ;;
	watch) printf 'Watch with mpv\n' ;;
	url | urls) printf 'Print stream URLs\n' ;;
	esac
}

tui_cancel() {
	log_info "Cancelled — nothing downloaded."
	exit 0
}

run_tui() {
	require_cmds gum
	init_workdir

	local step=0 fetched_season="" confirmed=0 back_target=4
	local seasons_html="${TMPDIR_WORK}/tui_seasons.html"
	local ep_html="${TMPDIR_WORK}/tui_episodes.html"
	local choice sel_label i opts

	clear

	if gum spin --spinner dot --spinner.foreground "$HEX_MAUVE" --title "Loading available seasons..." -- \
		curl -fsSL --compressed --retry 2 --connect-timeout 15 --max-time 60 -A "$USER_AGENT" "${SITE_BASE}/en/" -o "$seasons_html"; then
		parse_seasons_from_html "$seasons_html"
	else
		SEASON_VALUES=(1 2 3 4 5 6 7)
	fi

	while [[ "$confirmed" -eq 0 ]]; do
		case "$step" in
		0) # Season
			opts=()
			for i in "${SEASON_VALUES[@]}"; do
				opts+=("Season ${i}"$'\t'"${i}")
			done
			opts+=("← Quit"$'\t'"__quit__")
			sel_label="Season ${SEASON}"
			choice="$(gum_choose_kv "Select season" "$sel_label" "${opts[@]}")" || tui_cancel
			[[ "$choice" == "__quit__" ]] && tui_cancel
			SEASON="$choice"
			step=1
			;;

		1) # Episode
			EP_TITLE=""
			if [[ "$SEASON" != "$fetched_season" ]]; then
				if gum spin --spinner dot --spinner.foreground "$HEX_MAUVE" --title "Loading Season ${SEASON} episodes..." -- \
					curl -fsSL --compressed --retry 2 --connect-timeout 15 --max-time 60 -A "$USER_AGENT" \
					"${SITE_BASE}/en/watch?s=${SEASON}&e=${SEASON}01&l=en" -o "$ep_html" &&
					parse_episodes_from_html "$ep_html"; then
					fetched_season="$SEASON"
				else
					fetched_season=""
				fi
			fi

			if [[ -n "$fetched_season" ]]; then
				opts=()
				sel_label=""
				for ((i = 0; i < ${#EP_CODES[@]}; i++)); do
					opts+=("${EP_LABELS[$i]}"$'\t'"${EP_CODES[$i]}")
					if [[ "${EP_CODES[$i]}" == "$EPISODE" ]]; then
						sel_label="${EP_LABELS[$i]}"
					fi
				done
				opts+=("← Back"$'\t'"__back__")
				choice="$(gum_choose_kv "Season ${SEASON} — choose episode · ${#EP_CODES[@]} episodes" "$sel_label" "${opts[@]}")" || tui_cancel

				if [[ "$choice" == "__back__" ]]; then
					step=0
				else
					EPISODE="$choice"
					for ((i = 0; i < ${#EP_CODES[@]}; i++)); do
						if [[ "${EP_CODES[$i]}" == "$EPISODE" ]]; then
							EP_TITLE="${EP_TITLES[$i]}"
							break
						fi
					done
					step=2
				fi
			else
				log_warn "Could not load episode list; enter episode code manually, e.g. 609."
				while true; do
					choice="$(
						gum input \
							--header "Season ${SEASON} — episode code · type 'back' to go back" \
							--header.foreground "$HEX_MAUVE" \
							--cursor.foreground "$HEX_MAUVE" \
							--placeholder "$EPISODE" \
							--value "$EPISODE"
					)" || tui_cancel
					case "$choice" in
					b | B | back)
						step=0
						break
						;;
					*)
						choice="${choice:-$EPISODE}"
						if [[ "$choice" =~ ^[A-Za-z0-9]+$ ]]; then
							EPISODE="$choice"
							step=2
							break
						fi
						log_warn "Please enter a valid episode code."
						;;
					esac
				done
			fi
			;;

		2) # Audio language
			opts=()
			for ((i = 0; i < ${#LANG_MENU_ITEMS[@]}; i++)); do
				opts+=("${LANG_MENU_ITEMS[$i]}"$'\t'"${LANG_MENU_CODES[$i]}")
			done
			opts+=("← Back"$'\t'"__back__")
			sel_label="$(lang_label_for_code "$LANG_CODE" || true)"
			choice="$(gum_choose_kv "Audio language" "$sel_label" "${opts[@]}")" || tui_cancel
			if [[ "$choice" == "__back__" ]]; then
				step=1
			else
				LANG_CODE="$choice"
				step=3
			fi
			;;

		3) # Subtitle language
			opts=()
			for ((i = 0; i < ${#LANG_MENU_ITEMS[@]}; i++)); do
				opts+=("${LANG_MENU_ITEMS[$i]}"$'\t'"${LANG_MENU_CODES[$i]}")
			done
			opts+=("None"$'\t'"__none__")
			opts+=("← Back"$'\t'"__back__")
			if [[ -n "$SUB_LANG" ]]; then
				sel_label="$(lang_label_for_code "$SUB_LANG" || true)"
			else
				sel_label="None"
			fi
			choice="$(gum_choose_kv "Subtitle language" "$sel_label" "${opts[@]}")" || tui_cancel
			case "$choice" in
			__back__) step=2 ;;
			__none__)
				SUB_LANG=""
				step=4
				;;
			*)
				SUB_LANG="$choice"
				step=4
				;;
			esac
			;;

		4) # Mode
			opts=(
				"Download here · MKV"$'\t'"download"
				"Watch with mpv"$'\t'"watch"
				"Print stream URLs"$'\t'"urls"
				"← Back"$'\t'"__back__"
			)
			sel_label="$(mode_label "$MODE")"
			choice="$(gum_choose_kv "Mode" "$sel_label" "${opts[@]}")" || tui_cancel
			if [[ "$choice" == "__back__" ]]; then
				step=3
			else
				MODE="$choice"
				step=5
			fi
			;;

		5) # Save folder (download mode without explicit --output)
			if [[ "$OUTPUT_SET" -eq 1 || "$MODE" != "download" ]]; then
				step=6
			else
				choice="$(
					gum input \
						--header "Save folder · leave empty for current folder, or type 'back'" \
						--header.foreground "$HEX_MAUVE" \
						--cursor.foreground "$HEX_MAUVE" \
						--placeholder "${OUTDIR:-current folder}" \
						--value "$OUTDIR"
				)" || tui_cancel
				case "$choice" in
				b | B | back)
					step=4
					;;
				*)
					case "$choice" in
					"~") OUTDIR="$HOME" ;;
					~/*) OUTDIR="${HOME}/${choice#\~/}" ;;
					*) OUTDIR="$choice" ;;
					esac
					step=6
					;;
				esac
			fi
			;;

		6) # Confirm
			back_target=4
			if [[ "$OUTPUT_SET" -eq 0 && "$MODE" == "download" ]]; then
				back_target=5
			fi

			local ep_summary folder_line
			if [[ -n "$EP_TITLE" ]]; then
				ep_summary="Season ${SEASON} — ${EP_TITLE} · ${EPISODE}"
			else
				ep_summary="Season ${SEASON}, Episode ${EPISODE}"
			fi
			if [[ "$MODE" == "download" ]]; then
				if [[ "$OUTPUT_SET" -eq 1 ]]; then
					folder_line="Output:    ${OUTPUT}"
				else
					folder_line="Folder:    ${OUTDIR:-.}"
				fi
			else
				folder_line=""
			fi

			local summary_lines=(
				"Episode:   ${ep_summary}"
				"Audio:     ${LANG_CODE:-none}   |   Subtitles: ${SUB_LANG:-none}"
				"Mode:      $(mode_label "$MODE")"
			)
			if [[ -n "$folder_line" ]]; then
				summary_lines+=("$folder_line")
			fi

			clear
			gum style \
				--border normal \
				--border-foreground "$HEX_SUBTEXT" \
				--padding "0 2" \
				--margin "0 0 1 0" \
				--foreground "$HEX_TEXT" \
				"${summary_lines[@]}"

			opts=(
				"Start"$'\t'"start"
				"← Back"$'\t'"back"
				"Cancel"$'\t'"cancel"
			)
			choice="$(gum_choose_kv "Confirm" "Start" "${opts[@]}")" || tui_cancel
			case "$choice" in
			start) confirmed=1 ;;
			back) step="$back_target" ;;
			cancel) tui_cancel ;;
			esac
			;;
		esac
	done
}

# ---------------------------------------------------------------------------
# Segment downloading, progress, assembly & muxing
# ---------------------------------------------------------------------------
draw_combined_progress() {
	local v_cur="$1" v_tot="$2" a_cur="$3" a_tot="$4"
	local cur=$((v_cur + a_cur)) tot=$((v_tot + a_tot))
	local pct=0 bucket
	if ((tot > 0)); then
		pct=$((cur * 100 / tot))
	fi
	((pct > 100)) && pct=100

	if [[ -t 2 ]]; then
		printf '\r%sVideo %s%s/%s %s· Audio %s%s/%s %s· %s%%%s\033[K' \
			"$C_MAUVE" "$C_TEXT" "$v_cur" "$v_tot" \
			"$C_MAUVE" "$C_TEXT" "$a_cur" "$a_tot" \
			"$C_MAUVE" "$pct" "$C_RESET" >&2
	else
		bucket=$((pct / 10))
		if ((bucket != LAST_BUCKET)); then
			printf 'Video %s/%s · Audio %s/%s · %s%%\n' \
				"$v_cur" "$v_tot" "$a_cur" "$a_tot" "$pct" >&2
			LAST_BUCKET=$bucket
		fi
	fi
}

make_segment_list() {
	# Writes <6-digit-index><TAB><resolved-url> lines to $3
	local playlist="$1" base_url="$2" out_file="$3"
	local scheme origin dir
	IFS=$'\t' read -r scheme origin dir < <(url_parts "$base_url")

	awk -v lim="${LIMIT_SECONDS:-}" \
		-v scheme="$scheme" -v origin="$origin" -v dir="$dir" '
		function resolve(u) {
			if (u ~ /^https?:\/\//) return u
			if (u ~ /^\/\//) return scheme ":" u
			if (u ~ /^\//) return origin u
			return dir u
		}
		BEGIN {
			cum = 0
			idx = 0
			take = (lim == "") ? 1 : 0
		}
		/^#EXTINF:/ {
			if (lim != "") {
				val = substr($0, 9)
				sub(/,.*$/, "", val)
				take = (cum < lim + 0) ? 1 : 0
				cum += val + 0
			}
			next
		}
		/^#/ || /^[[:space:]]*$/ { next }
		{
			if (take) {
				idx++
				printf "%06d\t%s\n", idx, resolve($0)
			}
		}
	' "$playlist" >"$out_file"
}

expected_duration() {
	local playlist="$1"
	awk -v lim="${LIMIT_SECONDS:-}" '
		BEGIN { cum = 0; sum = 0 }
		/^#EXTINF:/ {
			val = substr($0, 9)
			sub(/,.*$/, "", val)
			d = val + 0
			if (lim == "" || cum < lim + 0) sum += d
			cum += d
		}
		END { printf "%.1f\n", sum + 0 }
	' "$playlist"
}

fetch_download_assets() {
	local video_m3u8="$1" audio_m3u8="$2" sub_cache="$3"
	local cfg="${TMPDIR_WORK}/assets.cfg"

	{
		printf 'url = "%s"\noutput = "%s"\n' "$(curl_cfg_escape "$VIDEO_URL")" "$(curl_cfg_escape "$video_m3u8")"
		printf 'url = "%s"\noutput = "%s"\n' "$(curl_cfg_escape "$AUDIO_URL")" "$(curl_cfg_escape "$audio_m3u8")"
		if [[ -n "$SUB_LANG" && -n "$SUB_URL" ]]; then
			printf 'url = "%s"\noutput = "%s"\n' "$(curl_cfg_escape "$SUB_URL")" "$(curl_cfg_escape "$sub_cache")"
		fi
	} >"$cfg"

	curl -fsSL --compressed \
		--parallel --parallel-immediate --parallel-max 3 \
		--remove-on-error \
		--retry 3 --retry-all-errors --retry-delay 2 \
		--connect-timeout 15 --max-time 60 \
		-A "$USER_AGENT" \
		--config "$cfg" || true

	[[ -s "$video_m3u8" ]] || die "Failed to fetch video playlist."
	[[ -s "$audio_m3u8" ]] || die "Failed to fetch audio playlist."
	strip_cr_inplace "$video_m3u8"
	strip_cr_inplace "$audio_m3u8"
	grep -q '#EXTINF' "$video_m3u8" || die "Video playlist is invalid — missing #EXTINF."
	grep -q '#EXTINF' "$audio_m3u8" || die "Audio playlist is invalid — missing #EXTINF."
}

download_all_segments() {
	local video_list="$1" audio_list="$2" cache_dir="$3"
	local video_dir="${cache_dir}/video"
	local audio_dir="${cache_dir}/audio"
	local cfg_file="${TMPDIR_WORK}/segments.cfg"
	local progress_fifo="${TMPDIR_WORK}/progress.fifo"
	local video_total audio_total video_done=0 audio_done=0 pending=0
	local idx url seg_path part_path curl_pid curl_rc=0 failed=0
	local exit_code _http_code eff_path

	mkdir -p "$video_dir" "$audio_dir"
	rm -f "${video_dir}"/*.part "${audio_dir}"/*.part 2>/dev/null || true

	video_total="$(wc -l <"$video_list")"
	audio_total="$(wc -l <"$audio_list")"
	((video_total > 0)) || die "No segments found for Video."
	((audio_total > 0)) || die "No segments found for Audio."

	: >"$cfg_file"
	while IFS=$'\t' read -r idx url; do
		seg_path="${video_dir}/${idx}.seg"
		if [[ -s "$seg_path" ]]; then
			((video_done += 1))
		else
			part_path="${video_dir}/${idx}.part"
			printf 'url = "%s"\noutput = "%s"\n' \
				"$(curl_cfg_escape "$url")" "$(curl_cfg_escape "$part_path")" >>"$cfg_file"
			((pending += 1))
		fi
	done <"$video_list"

	while IFS=$'\t' read -r idx url; do
		seg_path="${audio_dir}/${idx}.seg"
		if [[ -s "$seg_path" ]]; then
			((audio_done += 1))
		else
			part_path="${audio_dir}/${idx}.part"
			printf 'url = "%s"\noutput = "%s"\n' \
				"$(curl_cfg_escape "$url")" "$(curl_cfg_escape "$part_path")" >>"$cfg_file"
			((pending += 1))
		fi
	done <"$audio_list"

	if ((video_done + audio_done > 0 && pending > 0)); then
		log_info "Resuming — Video ${video_done}/${video_total} · Audio ${audio_done}/${audio_total} already cached"
	fi

	if ((pending > 0)); then
		rm -f "$progress_fifo"
		mkfifo "$progress_fifo"

		ACTIVE_PART_DIRS=("$video_dir" "$audio_dir")
		LAST_BUCKET=-1
		draw_combined_progress "$video_done" "$video_total" "$audio_done" "$audio_total"

		curl -fsSL \
			--parallel --parallel-immediate --parallel-max "$JOBS" \
			--remove-on-error \
			--retry 5 --retry-all-errors --retry-delay 2 \
			--connect-timeout 20 --max-time 120 \
			-A "$USER_AGENT" \
			-w '%{exitcode}\t%{http_code}\t%{filename_effective}\n' \
			--config "$cfg_file" >"$progress_fifo" &
		curl_pid=$!
		BG_PIDS=("$curl_pid")

		while IFS=$'\t' read -r exit_code _http_code eff_path; do
			if [[ "$exit_code" == "0" && -s "$eff_path" ]]; then
				mv -f "$eff_path" "${eff_path%.part}.seg"
				if [[ "$eff_path" == "${video_dir}/"* ]]; then
					((video_done += 1))
				else
					((audio_done += 1))
				fi
				draw_combined_progress "$video_done" "$video_total" "$audio_done" "$audio_total"
			else
				rm -f "$eff_path" 2>/dev/null || true
				((failed += 1))
			fi
		done <"$progress_fifo"

		wait "$curl_pid" || curl_rc=$?
		BG_PIDS=()
		ACTIVE_PART_DIRS=()
		rm -f "$progress_fifo"

		draw_combined_progress "$video_done" "$video_total" "$audio_done" "$audio_total"
		printf '\n' >&2

		if ((failed > 0)); then
			die "Some segments failed to download — ${failed} failed. Re-run to resume."
		fi
		if ((curl_rc != 0)); then
			die "Download aborted with curl exit code ${curl_rc}. Re-run to resume."
		fi
		if ((video_done < video_total || audio_done < audio_total)); then
			die "Download incomplete: Video ${video_done}/${video_total}, Audio ${audio_done}/${audio_total}."
		fi
	fi

	log_info "All segments ready: Video ${video_total} · Audio ${audio_total}"
}

build_seg_nul_list() {
	local list_file="$1" dest_dir="$2" nul_file="$3"
	local idx _url seg_path

	: >"$nul_file"
	while IFS=$'\t' read -r idx _url; do
		seg_path="${dest_dir}/${idx}.seg"
		[[ -s "$seg_path" ]] || die "Missing segment ${idx}.seg in ${dest_dir}"
		printf '%s\0' "$seg_path" >>"$nul_file"
	done <"$list_file"
}

prepare_subtitles() {
	local sub_cache="$1" output="$2"
	local sub_output="${output%.mkv}.${SUB_LANG}.vtt"

	if [[ -z "$SUB_LANG" ]]; then
		return 0
	fi
	if [[ -z "$SUB_URL" ]]; then
		log_warn "No '${SUB_LANG}' subtitle track for this episode; continuing without subtitles."
		return 0
	fi

	if [[ -s "$sub_cache" ]] && grep -q 'WEBVTT' "$sub_cache"; then
		cp "$sub_cache" "$sub_output"
		log_info "Subtitle ${SUB_LANG}: muxing in + saved sidecar ${sub_output}"
		SUB_FILE="$sub_cache"
		SUB_OUTPUT="$sub_output"
	else
		log_warn "Subtitle download for '${SUB_LANG}' looked invalid; continuing without subtitles."
	fi
}

mux_streams() {
	local video_list="$1" audio_list="$2" cache_dir="$3" part_output="$4"
	local video_nul="${TMPDIR_WORK}/video_files.nul"
	local audio_nul="${TMPDIR_WORK}/audio_files.nul"
	local video_fifo="${TMPDIR_WORK}/video.fifo"
	local audio_fifo="${TMPDIR_WORK}/audio.fifo"
	local v_pid a_pid ff_rc=0 v_rc=0 a_rc=0

	build_seg_nul_list "$video_list" "${cache_dir}/video" "$video_nul"
	build_seg_nul_list "$audio_list" "${cache_dir}/audio" "$audio_nul"

	rm -f "$video_fifo" "$audio_fifo"
	mkfifo "$video_fifo" "$audio_fifo"

	xargs -0 cat <"$video_nul" >"$video_fifo" &
	v_pid=$!
	xargs -0 cat <"$audio_nul" >"$audio_fifo" &
	a_pid=$!
	BG_PIDS=("$v_pid" "$a_pid")

	local ff_cmd=(ffmpeg -nostdin -hide_banner -loglevel warning -stats -y -f mpegts -i "$video_fifo" -f mpegts -i "$audio_fifo")
	local ff_maps=(-map 0:v:0 -map 1:a:0 -metadata:s:a:0 "language=${LANG_CODE}")
	if [[ -n "$SUB_FILE" ]]; then
		ff_cmd+=(-i "$SUB_FILE")
		ff_maps+=(-map 2:s:0 -metadata:s:s:0 "language=${SUB_LANG}" -c:s copy)
	fi

	"${ff_cmd[@]}" "${ff_maps[@]}" -c:v copy -c:a copy "$part_output" || ff_rc=$?
	if ((ff_rc != 0)); then
		kill -9 "$v_pid" "$a_pid" 2>/dev/null || true
	fi
	wait "$v_pid" 2>/dev/null || v_rc=$?
	wait "$a_pid" 2>/dev/null || a_rc=$?
	BG_PIDS=()
	rm -f "$video_fifo" "$audio_fifo"

	if ((ff_rc != 0 || v_rc != 0 || a_rc != 0)); then
		die "Muxing failed — segments are kept in ${cache_dir}; re-run to resume/retry."
	fi
}

verify_duration() {
	local part_output="$1" expected="$2" has_subs="$3"
	local actual tag_dur

	actual="$(ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 "$part_output" || true)"
	if [[ ! "$actual" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
		tag_dur="$(ffprobe -v error -select_streams v:0 -show_entries stream_tags=DURATION -of csv=p=0 "$part_output" || true)"
		if [[ "$tag_dur" =~ ^[0-9]+:[0-9]+:[0-9]+(\.[0-9]+)?$ ]]; then
			actual="$(awk -F: '{ printf "%.3f\n", ($1 * 3600) + ($2 * 60) + $3 }' <<<"$tag_dur")"
		elif [[ "$has_subs" -eq 0 ]]; then
			actual="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$part_output" || true)"
		fi
	fi

	if ! awk -v a="$actual" -v e="$expected" '
		BEGIN {
			if (e + 0 <= 0) exit 0
			if (a !~ /^[0-9]+(\.[0-9]+)?$/) exit 1
			exit (a + 0 < (e + 0) * 0.95) ? 1 : 0
		}
	'; then
		die "Download INCOMPLETE — video is ${actual:-unknown}s, expected ${expected}s. Left as ${part_output}; cache kept for resume."
	fi

	ACTUAL_VIDEO_DUR="$actual"
}

# ---------------------------------------------------------------------------
# Modes & main
# ---------------------------------------------------------------------------
fetch_master_streams() {
	local page_url="${SITE_BASE}/en/watch?s=${SEASON}&e=${EPISODE}&l=${LANG_CODE}"
	local page_file="${TMPDIR_WORK}/page.html"
	local master_file="${TMPDIR_WORK}/master.m3u8"
	local token

	log_info "Fetching episode page... season=${SEASON} episode=${EPISODE} lang=${LANG_CODE} subs=${SUB_LANG:-none}"
	http_get "$page_url" "$page_file" 3 || die "Failed to fetch episode page (${page_url})."

	token="$(grep -o "var userToken = '[^']*'" "$page_file" | head -n 1 | cut -d"'" -f2 || true)"
	[[ -n "$token" ]] || die "Could not find userToken on the page (episode may not exist, or the site changed)."

	MASTER_URL="${INTERNAL_BASE}/m3u8.m3u8?lang=${LANG_CODE}&s=${SEASON}&e=${EPISODE}&token=${token}"
	log_info "Fetching stream playlist..."
	http_get "$MASTER_URL" "$master_file" 3 || die "Failed to fetch stream playlist."
	strip_cr_inplace "$master_file"
	grep -q '#EXTM3U' "$master_file" || die "Playlist request failed (token expired? re-run the script)."

	VIDEO_URL="$(select_video_stream "$master_file" "$MASTER_URL")" ||
		die "No video stream found in playlist."
	AUDIO_URL="$(find_media_track "$master_file" "$MASTER_URL" "AUDIO" "$LANG_CODE")" ||
		die "No audio track for language '${LANG_CODE}' (try --lang en)."

	SUB_URL=""
	if [[ -n "$SUB_LANG" ]]; then
		SUB_URL="$(find_media_track "$master_file" "$MASTER_URL" "SUBTITLES" "$SUB_LANG" || true)"
	fi
}

mode_print_urls() {
	if [[ "$MODE" == "urls" ]]; then
		printf 'master=%s\n' "$MASTER_URL"
		printf 'video=%s\n' "$VIDEO_URL"
		printf 'audio_%s=%s\n' "$LANG_CODE" "$AUDIO_URL"
		if [[ -n "$SUB_URL" ]]; then
			printf 'subtitle_%s=%s\n' "$SUB_LANG" "$SUB_URL"
		fi
	else
		printf '%s\n' "$MASTER_URL"
	fi
}

mode_watch() {
	require_cmds mpv
	local title mpv_cmd
	title="$(printf 'Miraculous S%02dE%s' "$SEASON" "$EPISODE")"
	if [[ -n "$EP_TITLE" ]]; then
		title="${title} — ${EP_TITLE}"
	fi

	log_info "Playing in mpv (streaming, nothing downloaded)... audio=${LANG_CODE} subs=${SUB_LANG:-none}"
	mpv_cmd=(mpv --title="$title" "${MPV_EXTRA_ARGS[@]}" "$VIDEO_URL" --audio-file="$AUDIO_URL")
	if [[ -n "$SUB_URL" ]]; then
		mpv_cmd+=(--sub-file="$SUB_URL")
	fi

	save_state
	cleanup
	exec "${mpv_cmd[@]}"
}

mode_download() {
	require_cmds ffmpeg ffprobe

	if [[ "$OUTPUT_SET" -eq 0 ]]; then
		local fname
		fname="$(printf 'S%02dE%s_%s.mkv' "$SEASON" "$EPISODE" "$LANG_CODE")"
		if [[ -n "$OUTDIR" ]]; then
			OUTPUT="${OUTDIR}/${fname}"
		else
			OUTPUT="$fname"
		fi
	fi

	local out_dir part_output cache_dir expected_seg sub_cache has_subs=0
	local video_m3u8="${TMPDIR_WORK}/video.m3u8"
	local audio_m3u8="${TMPDIR_WORK}/audio.m3u8"
	local video_segs="${TMPDIR_WORK}/video_segs.txt"
	local audio_segs="${TMPDIR_WORK}/audio_segs.txt"

	out_dir="$(dirname "$OUTPUT")"
	mkdir -p "$out_dir"
	part_output="${OUTPUT}.part.mkv"
	cache_dir="${CACHE_ROOT}/s${SEASON}_e${EPISODE}_${LANG_CODE}${SUB_LANG:+_${SUB_LANG}}${LIMIT_SECONDS:+_lim${LIMIT_SECONDS}}"
	sub_cache="${TMPDIR_WORK}/subs_${SUB_LANG:-none}.vtt"

	fetch_download_assets "$video_m3u8" "$audio_m3u8" "$sub_cache"

	make_segment_list "$video_m3u8" "$VIDEO_URL" "$video_segs"
	make_segment_list "$audio_m3u8" "$AUDIO_URL" "$audio_segs"
	expected_seg="$(expected_duration "$video_m3u8")"

	log_info "Downloading segments · expected ${expected_seg}s · jobs=${JOBS}"
	download_all_segments "$video_segs" "$audio_segs" "$cache_dir"

	SUB_FILE=""
	SUB_OUTPUT=""
	prepare_subtitles "$sub_cache" "$OUTPUT"
	if [[ -n "$SUB_FILE" ]]; then
		has_subs=1
	fi

	log_info "Muxing -> ${part_output}"
	mux_streams "$video_segs" "$audio_segs" "$cache_dir" "$part_output"

	ACTUAL_VIDEO_DUR=""
	verify_duration "$part_output" "$expected_seg" "$has_subs"

	mv -f "$part_output" "$OUTPUT"
	save_state
	if [[ "$KEEP_CACHE" -eq 0 ]]; then
		rm -rf "$cache_dir"
	fi

	printf '%sDone: %s · video %ss%s\n' "$C_GREEN" "$OUTPUT" "$ACTUAL_VIDEO_DUR" "$C_RESET" >&2
	if [[ -n "$SUB_OUTPUT" ]]; then
		log_info "Subtitles: ${SUB_OUTPUT} · also muxed as '${SUB_LANG}' track inside the MKV"
	fi
}

main() {
	setup_colors
	trap cleanup EXIT
	trap 'on_signal 130' INT
	trap 'on_signal 143' TERM

	load_state
	parse_args "$@"
	validate_args

	if [[ "$FORCE_TUI" -eq 1 ]] || { [[ "$ARGS_GIVEN" -eq 0 ]] && is_tty; }; then
		is_tty || die "--tui requires an interactive terminal."
		run_tui
		validate_args
	fi

	require_cmds curl grep awk sed tr xargs
	init_workdir

	MASTER_URL=""
	VIDEO_URL=""
	AUDIO_URL=""
	SUB_URL=""
	fetch_master_streams

	case "$MODE" in
	url | urls) mode_print_urls ;;
	watch) mode_watch ;;
	download) mode_download ;;
	*) die "Internal error: unknown mode '$MODE'" ;;
	esac
}

main "$@"
