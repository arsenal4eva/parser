#!/usr/bin/env bash

shopt -s extglob

N_LABEL=()
N_KIND=()
N_VALUE=()
N_STYPE=()
N_PARENT=()
N_FIRST=()
N_LAST=()
N_NEXT=()
NEW_ID=-1

reset_tree() {	
	N_LABEL=()
	N_KIND=()
	N_VALUE=()
	N_STYPE=()
	N_PARENT=()
	N_FIRST=()
	N_LAST=()
	N_NEXT=()
	NEW_ID=-1
}

new_node() {
	local label=$1 kind=$2 value=${3-} stype=${4-} parent=${5--1}
	local id=${#N_LABEL[@]}
	N_LABEL[id]=$label
	N_KIND[id]=$kind
	N_VALUE[id]=$value
	N_STYPE[id]=$stype
	N_PARENT[id]=$parent
	N_FIRST[id]=-1
	N_LAST[id]=-1
	N_NEXT[id]=-1
	if ((parent >= 0)); then
		if ((N_FIRST[parent] < 0)); then
			N_FIRST[parent]=$id
		else
			N_NEXT[N_LAST[parent]]=$id
		fi
		N_LAST[parent]=$id
	fi
	NEW_ID=$id
}

FOUND_ID=-1
find_child() {
	local parent=$1 label=$2 child=${N_FIRST[$1]}
	FOUND_ID=-1
	while ((child >= 0)); do
		if [[ ${N_LABEL[child]} == "$label" ]]; then
			FOUND_ID=$child
			return 0
		fi
		child=${N_NEXT[child]}
	done
	return 1
}

child_count() {
	local child=${N_FIRST[$1]} n=0
	while ((child >= 0)); do
		n=$((n + 1))
		child=${N_NEXT[child]}
	done
	CHILD_COUNT=$n
}

attach_child() {
	local parent=$1 child=$2
	N_PARENT[child]=$parent
	N_NEXT[child]=-1
	if ((N_FIRST[parent] < 0)); then
		N_FIRST[parent]=$child
	else
		N_NEXT[N_LAST[parent]]=$child
	fi
	N_LAST[parent]=$child
}

truncate_tree() {
	local n=$1
	N_LABEL=("${N_LABEL[@]:0:n}")
	N_KIND=("${N_KIND[@]:0:n}")
	N_VALUE=("${N_VALUE[@]:0:n}")
	N_STYPE=("${N_STYPE[@]:0:n}")
	N_PARENT=("${N_PARENT[@]:0:n}")
	N_FIRST=("${N_FIRST[@]:0:n}")
	N_LAST=("${N_LAST[@]:0:n}")
	N_NEXT=("${N_NEXT[@]:0:n}")
}


C_RESET="" C_BOLD="" C_TITLE="" C_ACCENT="" C_GUIDE="" C_KEY=""
C_STRING="" C_NUMBER="" C_BOOL="" C_NULL="" C_DATETIME="" C_TAG=""
C_ATTR="" C_DIM="" C_ERROR="" C_OK="" C_JSON="" C_TOML="" C_XML="" C_YAML=""

setup_colors() {
	if ((COLOR_ENABLED)); then
		C_RESET=$'\033[0m'
		C_BOLD=$'\033[1m'
		C_TITLE=$'\033[1;38;5;255m'
		C_ACCENT=$'\033[1;38;5;51m'
		C_GUIDE=$'\033[38;5;240m'
		C_KEY=$'\033[1;38;5;117m'
		C_STRING=$'\033[38;5;114m'
		C_NUMBER=$'\033[38;5;215m'
		C_BOOL=$'\033[38;5;221m'
		C_NULL=$'\033[2;38;5;244m'
		C_DATETIME=$'\033[38;5;147m'
		C_TAG=$'\033[1;38;5;81m'
		C_ATTR=$'\033[38;5;213m'
		C_DIM=$'\033[2;38;5;244m'
		C_ERROR=$'\033[1;38;5;203m'
		C_OK=$'\033[1;38;5;114m'
		C_JSON=$'\033[1;38;5;221m'
		C_TOML=$'\033[1;38;5;209m'
		C_XML=$'\033[1;38;5;81m'
		C_YAML=$'\033[1;38;5;114m'
	fi
}

MAX_SCALAR=88
MAX_KEY=48

trim_ws() {
	local s=$1
	s="${s#"${s%%[![:space:]*]}"}"
	s="${s%"${s##*[![:space:]]}"}"
	TRIM_RESULT=$s
}

escape_text() {
	local s=$1 out="" ch esc i code
	local n=${#s}
	for ((i = 0; i < n; i++)); do
		ch=${s:i:1}
		case $ch in
		$'\n') out+='\n' ;;
		$'\r') out+='\r' ;;
		$'\t') out+='\t' ;;
		*)
			if [[ $ch == [[:cntrl:]] ]]; then
				printf -v code '%d' "'$ch"
				printf -v esc '\\x%02x' "$code"
				out+=$esc
			else
				out+=$ch
			fi
			;;
		esac
	done
	ESC_RESULT=$out
}

display_key() {
	local s=$1
	if ((${#s} > MAX_KEY)); then
		s="${s:0:MAX_KEY-1}..."
	fi
	escape_text "$s"
	KEY_OUT=$ESC_RESULT
}

quote_string() {
	local s=$1
	if ((${#s} > MAX_SCALAR - 1)); then
		s="${s:0:MAX_SCALAR-2}..."
	fi
	escape_text "$s"
	QUOTED_OUT="\"${ESC_RESULT}\""
}

scalar_value() {
	local value=$1 stype=$2 text
	case $stype in
	string)
		quote_string "$value"
		SCALAR_OUT="${C_STRING}${QUOTED_OUT}${C_RESET}"
		;;
	number)
		text=$value
		((${#text} > MAX_SCALAR)) && text="${text:0:MAX_SCALAR-1}..."
		SCALAR_OUT="${C_NUMBER}${text}${C_RESET}"
		;;
	bool)
		if [[ $value == true || $value == 1 ]]; then
			SCALAR_OUT="${C_BOOL}true${C_RESET}"
		else
			SCALAR_OUT="${C_BOOL}false${C_RESET}"
		fi
		;;
	null)
		SCALAR_OUT="${C_NULL}null${C_RESET}"
		;;
	datetime)
		text=$value
		((${#text} > MAX_SCALAR)) && text="${text:0:MAX_SCALAR-1}..."
		escape_text "$text"
		SCALAR_OUT="${C_DATETIME}${ESC_RESULT}${C_RESET}"
		;;
	*)
		quote_string "$value"
		SCALAR_OUT="${C_STRING}${QUOTED_OUT}${C_RESET}"
		;;
	esac
}

format_node() {
	local node=$1 kind=${N_KIND[$1]} label
	display_key "${N_LABEL[$node]}"
	label=$KEY_OUT
	case $kind in
	attribute)
		scalar_value "${N_VALUE[$node]}" string
		NODE_TEXT="${C_ATTR}${label}${C_RESET} ${C_DIM}=${C_RESET} ${SCALAR_OUT}"
		;;
	text)
		scalar_value "${N_VALUE[$node]}" "${N_STYPE[$node]}"
		NODE_TEXT="${C_DIM}#text${C_RESET} ${C_DIM}=${C_RESET} ${SCALAR_OUT}"
		;;
	xml_leaf)
		scalar_value "${N_VALUE[$node]}" "${N_STYPE[$node]}"
		NODE_TEXT="${C_TAG}${label}${C_RESET} ${C_DIM}=${C_RESET} ${SCALAR_OUT}"
		;;
	element)
		if ((N_FIRST[node] < 0)) && [[ $label == *'>' ]]; then
			label="${label%>} />"
		fi
		NODE_TEXT="${C_TAG}${label}${C_RESET}"
		;;
	root)
		child_count "$node"
		if ((CHILD_COUNT > 0)); then
			NODE_TEXT="${C_TITLE}${label}${C_RESET} ${C_DIM}{${CHILD_COUNT}}${C_RESET}"
		else
			NODE_TEXT="${C_TITLE}${label}${C_RESET}"
		fi
		;;
	file_empty)
		NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}= (empty)${C_RESET}"
		;;
	object)
		if ((N_FIRST[node] < 0)); then
			NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}=${C_RESET} ${C_DIM}{}${C_RESET}"
		else
			child_count "$node"
			NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}{${CHILD_COUNT}}${C_RESET}"
		fi
		;;
	array)
		if ((N_FIRST[node] < 0)); then
			NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}=${C_RESET} ${C_DIM}[]${C_RESET}"
		else
			child_count "$node"
			NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}[${CHILD_COUNT}]${C_RESET}"
		fi
		;;
	*)
		scalar_value "${N_VALUE[$node]}" "${N_STYPE[$node]}"
		NODE_TEXT="${C_KEY}${label}${C_RESET} ${C_DIM}=${C_RESET} ${SCALAR_OUT}"
		;;
	esac
}
LINES=()
R_COUNT=0
R_DEPTH=0

render_children() {
	local parent=$1 prefix=$2 depth=$3 child=${N_FIRST[$1]}
	local is_last connector next_prefix
	while ((child >= 0)); do
		is_last=0
		((N_NEXT[child] < 0)) && is_last=1
		connector="|--"
		((is_last)) && connector="└──"
		format_node "$child"
		LINES+=("${C_GUIDE}${prefix}${connector}${C_RESET}${NODE_TEXT}")
		R_COUNT=$((R_COUNT + 1))
		((depth > R_DEPTH)) && R_DEPTH=$depth
		if ((N_FIRST[child] >= 0)); then
			next_prefix="${prefix}|   "
			((is_last)) && next_prefix="${prefix}    "
			render_children "$child" "$next_prefix" $((depth + 1))
		fi
		child=${N_NEXT[child]}
	done
}

render_body() {
	LINES=()
	R_COUNT=0
	R_DEPTH=0
	local root=0 kind=${N_KIND[0]} empty
	case $kind in
	empty)
		LINES+=("${C_GUIDE}└── ${C_RESET}${C_DIM}(empty document)${C_RESET}")
		;;
	object | array)
		if ((N_FIRST[0] < 0)); then
			empty="{}"
			[[ $kind == array ]] && empty="[]"
			LINES+=("${C_GUIDE}└── ${C_RESET}${C_DIM}${empty}${C_RESET}")
		else
			render_children 0 "" 1
		fi
		;;
	scalar)
		scalar_value "${N_VALUE[0]}" "${N_STYPE[0]}"
		LINES+=("${C_GUIDE}└── ${C_RESET}${SCALAR_OUT}")
		R_COUNT=1
		R_DEPTH=1
		;;
	*)
		format_node 0
		LINES+=("${C_GUIDE}└── ${C_RESET}${NODE_TEXT}")
		R_COUNT=1
		R_DEPTH=1
		if ((N_FIRST[0] >= 0)); then
			render_children 0 "    " 2
		fi
		;;
	esac
}

human_size() {
	local size=$1
	if ((size < 1024)); then
		HUMAN_SIZE="${size} B"
		return
	fi
	local v=$((size*10 / 1024)) unit=KB
	if ((v >= 10240)); then
		v=$((size * 10 / 1048576))
		unit=MB
	fi
	if ((v >= 10240)); then
		v=$((size * 10 / 1073741824))
		unit=GB
	fi
	HUMAN_SIZE="$((v / 10)).$((v % 10)) $unit"
}

format_badge() {
	local fmt=$1 text=$2 color
	case $fmt in
	json) color=$C_JSON ;;
	toml) color=$C_TOML ;;
	xml) color=$C_XML ;;
	yaml) color=$C_YAML ;;
	*) color=$C_TITLE ;;
	esac
	BADGE_OUT="${color}${text}${C_RESET}"
}

render_header() {
	local path=$1 fmt=$2 size=$3 nodes=$4 depth=$5 word
	human_size "$size"
	((nodes == 1)) && word="node" || word="nodes"
	format_badge "$fmt" "${fmt^^}"
	HEADER="${C_ACCENT}◆${C_RESET} ${C_TITLE}${path}${C_RESET}  ${C_DIM}·${C_RESET}  ${BADGE_OUT}  ${C_DIM}· ${nodes}  ${word} · depth ${depth} · ${HUMAN_SIZE}${C_RESET}"
}

P_S="" P_POS=0 P_LEN=0 P_ERR=""
STR_OUT="" ESC_APPEND="" HEX_RESULT=""

read_hex_escape() {
	local n=$1 digits
	if ((P_POS + n > P_LEN)); then
		P_ERR="incomplete escape sequence"
		return 1
	fi
	digits=${P_S:P_POS:n}
	if [[ ! $digits =~ ^[0-9a-fA_F]+$ ]]; then
		P_ERR="invalid hex escape sequence"
		return 1
	fi
	P_POS=$((P_POS + n))
	local cp=$((16#$digits)) h ch
	if ((cp == 0)); then
		HEX_RESULT=""
		return 0
	fi
	if ((cp > 0x10FFFF)); then
		HEX_RESULT="?"
		return 0
	fi
	printf -v h '%08x' "$cp"
	printf -v ch '%b' "\\U$h"
	HEX_RESULT=$ch
	return 0
}

scan_escape() {
	local e=${P_S:P_POS:1}
	P_POS=$((P_POS + 1))
	ESC_APPEND=""
	case $e in
	'"') ESC_APPEND='"' ;;
	"\\") ESC_APPEND='\' ;;
	/) ESC_APPEND='/' ;;
	b) ESC_APPEND=$'\b' ;;
	f) ESC_APPEND=$'\f' ;;
	n) ESC_APPEND=$'\n' ;;
	r) ESC_APPEND=$'\r' ;;
	t) ESC_APPEND=$'\t' ;;
	a) ESC_APPEND=$'\a' ;;
	v) ESC_APPEND=$'\v' ;;
	e) ESC_APPEND=$'\033' ;;
	0) ESC_APPEND=$"" ;;
	x)
		read_hex_escape 2 || return 1
		ESC_APPEND=$HEX_RESULT
		;;
	u)
		read_hex_escape 4 || return 1
		ESC_APPEND=$HEX_RESULT
		;;
	*)
		P_ERR="invalid escape sequence \\$e"
		return 1
	esac
	return 0
}

scan_double_string() {
	local -a parts=()
	local ch
	if [[ ${P_S:P_POS:1} != '"' ]]; then
		P_ERR="expected opening quote"
		return 1
	fi
	P_POS=$((P_POS + 1))
	while ((P_POS < P_LEN)); do
		ch=${P_S:P_POS:1}
		if [[ $ch == '"' ]]; then
			P_POS=$((P_POS + 1))
			local IFS=""
			STR_OUT="${parts[*]}"
			return 0
		fi
		if [[ $ch == "\\" ]]; then
			P_POS=$((P_POS + 1))
			if ((P_POS >= P_LEN)); then
				P_ERR="unterminated escape sequence"
				return 1
			fi
			scan_escape || return 1
			parts+=("$ESC_APPEND")
			continue
		fi
		if [[ $ch == $'\n' || $ch == $'\r' ]]; then
			P_ERR="unterminated string"
			return 1
		fi
	done
	P_ERR="unterminated string"
	return 1
}

scan_toml_literal_string() {
	P_POS=$((P_POS + 1))
	local -a parts=()
	local ch
	while ((P_POS < P_LEN)); do
		ch=${P_S:P_POS:1}
		if [[ $ch == "'" ]]; then
			P_POS=$((P_POS + 1))
			local IFS=""
			STR_OUT="${parts[*]}"
			return 0
		fi
		if [[ $ch == $'\n' || $ch == $'\r' ]]; then
			P_ERR="unterminated literal string"
			return 1
		fi
		parts+=("$ch")
		P_POS=$((P_POS + 1))
	done
	P_ERR="unterminated literal string"
	return 1
}

scan_yaml_single_string() {
	P_POS=$((P_POS + 1))
	local -a parts=()
	local ch next
	while ((P_POS < P_LEN)); do
		ch=${P_S:P_POS:1}
		if [[ $ch == '"' ]]; then
			next=${P_S:P_POS+1:1}
			if [[ $next == "'" ]]; then
				parts+=("'")
				P_POS=$((P_POS + 2))
				continue
			fi
			P_POS=$((P_POS + 1))
			local IFS=""
			STR_OUT="${parts[*]}"
			return 0
		fi
		parts+=("$ch")
		P_POS=$((P_POS + 1))
	done
	P_ERR="unterminated single-quoted string"
	return 1
}

json_skip_ws() {
	local c
	while ((P_POS < P_LEN)); do
		c=${P_S:P_POS:1}
		case $c in
		'  '  | $'\t' | $'\n' | $'\r') P_POS=$((P_POS + 1)) ;;
		*) break ;;
		esac
	done
}

parse_json_value() {
	local parent=$1 label=$2 c node key idx tok rest
	json_skip_ws
	if ((P_POS >= P_LEN)); then
		P_ERR="unexpected end of input"
		return 1
	fi
	c=${P_S:P_POS:1}
	case $c in
	'{')
		new_node "$label" object "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		json_skip_ws
		if [[ ${P_S:P_POS:1} == "}" ]]; then
			P_POS=$((P_POS + 1))
			return 0
		fi
		while :; do
			json_skip_ws
			if [[ ${P_S:P_POS:1} != '"' ]]; then
				P_ERR="expected string key in object"
				return 1
			fi
			scan_double_string || return 1
			key=$STR_OUT
			json_skip_ws
			if [[ ${P_S:P_POS:1} != ':' ]]; then
				P_ERR="expected ':' after object key"
				return 1
			fi
			P_POS=$((P_POS + 1))
			parse_json_value "$node" "$key" || return 1
			json_skip_ws
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == '}' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or '}' in object"
				return 1
			fi
		done
		;;
	'[')
		new_node "$label" array "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		json_skip_ws
		if [[ ${P_S:P_POS:1} == ']' ]]; then
			P_POS=$((P_POS + 1))
			return 0
		fi
		idx=0
		while :; do
			parse_json_value "$node" "[$idx]" || return 1
			idx=$((idx + 1))
			json_skip_ws
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == ']' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or ']' in array"
				return 1
			fi
		done
		;;
	'"')
		scan_double_string || return 1
		new_node "$label" scalar "$STR_OUT" string "$parent"
		;;
	t)
		if [[ ${P_S:P_POS:4} == true ]]; then
			P_POS=$((P_POS + 4))
			new_node "$label" scalar "true" bool "$parent"
		else
			P_ERR="invalid literal"
			return 1
		fi
		;;
	f)
		if [[ ${P_S:P_POS:5} == false ]]; then
			P_POS=$((P_POS + 5))
			new_node "$label" scalar "false" bool "$parent"
		else
			P_ERR="invalid literal"
			return 1
		fi
		;;
	n)
		if [[ ${P_S:P_POS:4} == null ]]; then
			P_POS=$((P_POS + 4))
			new_node "$label" scalar "null" null "$parent"
		else
			P_ERR="invalid literal"
			return 1
		fi
		;;
	*)
		rest=${P_S:P_POS}
		if [[ $rest =~ ^-?(0|[1-9][0-9]*)(\.[0-9+)?([eE][+-]?[0-9]+)? ]]; then
			tok=${BASH_REMATCH[0]}
			P_POS=$((P_POS + ${#tok}))
			new_node "$label" scalar "$tok" number "$parent"
		else
			P_ERR="invalid JSON value near: ${rest:0:20}"
			return 1
		fi
		;;
	esac
	return 0
}

parse_json() {
	P_S=$1
	P_POS=0
	P_LEN=${#P_S}
	P_ERR=""
	parse_json_value -1 "" || return 1
	json_skip_ws
	if ((P_POS < P_LEN)); then
		P_ERR="unexpected trailing content after JSON value"
		return 1
	fi
	return 0
}

T_KEYS=()
TCH=-1

t_skip_spaces() {
	local c
	while ((P_POS < P_LEN)); do
		c=${P_S:P_POS:1}
		case $c in
		' ' | $'\t') P_POS=$((P_POS + 1)) ;;
		*) break ;;
		esac
	done
}

t_skip_ws_comments() {
	local c
	while ((P_POS < P_LEN)); do
		c=${P_S:P_POS:1}
		case $c in
		' ' | $'\t' | $'\n' | $'\r') P_POS=$((P_POS + 1)) ;;
		'#')
			while ((P_POS < P_LEN)) && [[ ${P_S:P_POS:1} != $'\n' ]]; do
				P_POS=$((P_POS + 1))
			done
			;;
		*) break ;;
		esac
	done
}

toml_parse_key_path() {
	T_KEYS=()
	local c rest seg
	while :; do
		t_skip_spaces
		c=${P_S:P_POS:1}
		if [[ $c == '"' ]]; then
			scan_double_string || return 1
			seg=$STR_OUT
		elif [[ $c == "'" ]]; then
			scan_toml_literal_string || return 1
			seg=$STR_OUT
		else
			rest=${P_S:P_POS}
			if [[ ! $rest =~ ^[A-Za-z0-9_-]+ ]]; then
				P_ERR="expected TOML key"
				return 1
			fi
			seg=${BASH_REMATCH[0]}
			P_POS=$((P_POS + ${#seg}))
		fi
		T_KEYS+=("$seg")
		t_skip_spaces
		if [[ ${P_S:P_POS:1} == '.' ]]; then
			P_POS=$((P_POS + 1))
			continue
		fi
		break
	done
	return 0
}

toml_table_child() {
	local parent=$1 key=$2 kind last
}














































