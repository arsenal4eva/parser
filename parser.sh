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
	find_child "$parent" "$key"
	if ((FOUND_ID >= 0)); then
		kind=${N_KIND[$FOUND_ID]}
		if [[ $kind == object ]]; then
			TCH=$FOUND_ID
			return 0
		fi
		if [[ $kind == array ]]; then
			last=${N_LAST[$FOUND_ID]}
			if ((last >= 0)) && [[ ${N_KIND[$last]} == object ]]; then
				TCH=$last
				return 0
			fi
		fi
		P_ERR="key conflict for '$key'"
		return 1
	fi
	new_node "$key" object "" "" "$parent"
	TCH=$NEW_ID
	return 0
}

toml_navigate_table() {
	local node=$1 k
	for k in "${T_KEYS[@]}"; do
		toml_table_child "$node" "$k" || return 1
		node=$TCH
	done
	TCH=$node
	return 0
}

toml_open_array_table() {
	local node=$1 n=${#T_KEYS[@]} i last arr idx
	for ((i = 0; i < n - 1; i++)); do
		toml_table_child "$node" "${T_KEYS[i]}" || return 1
		node=$TCH
	done
	last=${T_KEYS[n - 1]}
	find_child "$node" "$last"
	if ((FOUND_ID >= 0)); then
		if [[ ${N_KIND[$FOUND_ID]} != array ]]; then
			P_ERR="key '$last' is not an array of tables"
			return 1
		fi
		arr=$FOUND_ID
	else
		new_node "$last" array "" "" "$node"
		arr=$NEW_ID
	fi
	child_count "$arr"
	idx=$CHILD_COUNT
	new_node "[$idx]" object "" "" "$arr"
	TCH=$NEW_ID
	return 0
}

toml_parse_ml_basic_string() {
	P_POS=$((P_POS + 3))
	local ch next
	if [[ ${P_S:P_POS:1} == $'\n' ]]; then
		P_POS=$((P_POS + 1))
	elif [[ ${P_S:P_POS:2} == $'\r\n' ]]; then
		P_POS=$((P_POS + 2))
	fi
	local -a parts=()
	while ((P_POS < P_LEN)); do
		if [[ ${P_S:P_POS:3} == '"""' ]]; then
			P_POS=$((P_POS + 3))
			local IFS=""
			STR_OUT="${parts[*]}"
			return 0
		fi
		ch=${P_S:P_POS:1}
		if [[ $ch == "\\" ]]; then
			next=${P_S:P_POS+1:1}
			if [[ $next == $'\n' || $next == $'\r' ]]; then
				P_POS=$((P_POS + 2))
				if [[ $next == $'\r' && ${P_S:P_POS:1} == $'\n' ]]; then
					P_POS=$((P_POS + 1))
				fi
				while ((P_POS < P_LEN)); do
					ch=${P_S:P_POS:1}
					case $ch in
					' ' | $'\t' | $'\n' | $'\r') P_POS=$((P_POS + 1)) ;;
					*) break ;;
					esac
				done
				continue
			fi
			P_POS=$((P_POS + 1))
			scan_escape || return 1
			parts+=("$ESC_APPEND")
			continue
		fi
		parts+=("$ch")
		P_POS=$((P_POS + 1))
	done
	P_ERR="unterminated multiline basic string"
	return 1
}

toml_parse_ml_literal_string() {
	P_POS=$((P_POS + 3))
	local ch
	if [[ ${P_S:P_POS:1} == $'\n' ]]; then
		P_POS=$((P_POS + 1))
	elif [[ ${P_S:P_POS:2} == $'\r\n' ]]; then
		P_POS=$((P_POS + 2))
	fi
	local -a parts=()
	while ((P_POS < P_LEN)); do
		if [[ ${P_S:P_POS:3} == "'''" ]]; then
			P_POS=$((P_POS + 3))
			local IFS=""
			STR_OUT="${parts[*]}"
			return 0
		fi
		ch=${P_S:P_POS:1}
		parts+=("$ch")
		P_POS=$((P_POS + 1))
	done
	P_ERR="unterminated multiline literal string"
	return 1
}

toml_parse_value() {
	local parent=$1 label=$2 c node idx rest tok stype start ch norm nkeys target i
	t_skip_spaces
	if ((P_POS >= P_LEN)); then
		P_ERR="expected TOML value"
		return 1
	fi
	c=${P_S:P_POS:1}
	case $c in
	'"')
		if [[ ${P_S:P_POS:3} == '"""' ]]; then
			toml_parse_ml_basic_string || return 1
		else
			scan_double_string || return 1
		fi
		new_node "$label" scalar "$STR_OUT" string "$parent"
		;;
	"'")
		if [[ ${P_S:P_POS:3} == "'''" ]]; then
			toml_parse_ml_literal_string || return 1
		else
			scan_toml_literal_string || return 1
		fi
		new_node "$label" scalar "$STR_OUT" string "$parent"
		;;
	'[')
		new_node "$label" array "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		idx=0
		while :; do
			t_skip_ws_comments
			if [[ ${P_S:P_POS:1} == ']' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			fi
			if ((P_POS >= P_LEN)); then
				P_ERR="unterminated array"
				return 1
			fi
			toml_parse_value "$node" "[$idx]" || return 1
			idx=$((idx + 1))
			t_skip_ws_comments
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == ']' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or ']' in TOML array"
				return 1
			fi
		done
		;;
	'{')
		new_node "$label" object "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		t_skip_ws_comments
		if [[ ${P_S:P_POS:1} == '}' ]]; then
			P_POS=$((P_POS + 1))
			return 0
		fi
		while :; do
			t_skip_ws_comments
			toml_parse_key_path || return 1
			nkeys=${#T_KEYS[@]}
			t_skip_spaces
			if [[ ${P_S:P_POS:1} != '=' ]]; then
				P_ERR="expected '=' in inline table"
				return 1
			fi
			P_POS=$((P_POS + 1))
			target=$node
			for ((i=0; i < nkeys - 1; i++)); do
				toml_table_child "$target" "${T_KEYS[i]}" || return 1
				target=$TCH
			done
			toml_parse_value "$target" "${T_KEYS[nkeys - 1]}" || return 1
			t_skip_ws_comments
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or '}' in inline table"
				return 1
			fi
		done
		;;
	*)
		rest=${P_S:P_POS}
		if [[ $rest =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt\ ]+[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?([Zz]|[+-][0-9]{2}:[0-9]{2})?)? ]]; then
			tok=${BASH_REMATCH[0]}
			P_POS=$((P_POS + ${#tok}))
			stype=datetime
		elif [[ $rest =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)? ]]; then
			tok=${BASH_REMATCH[0]}
			P_POS=$((P_POS + ${#tok}))
			stype=datetime
		else
			start=$P_POS
			while ((P_POS < P_LEN)); do
				ch=${P_S:P_POS:1}
				case $ch in
				$'\n' | '#' | ',' | ']' | '}') break ;;
				esac
				P_POS=$((P_POS + 1))
			done
			tok=${P_S:start:P_POS-start}
			trim_ws "$tok"
			tok=$TRIM_RESULT
			if [[ -z $tok ]]; then
				P_ERR="expected TOML value"
				return 1
			fi
			if [[ $tok == true || $tok == false ]]; then
				stype=bool
			else
				norm=${tok//_/}
				if [[ $norm =~ ^[+-]?(inf|nan)$ ]]; then
					stype=number
					tok=$norm
				elif [[ $norm =~ ^[+-]?0x[0-9a-fA-F]+$ || $norm =~ ^0o[0-7]+$ || $norm =~ ^0b[01]+$ || $norm =~ ^[+-]?(0|[1-9][0-9]*)$ ]]; then
					stype=number
					tok=$norm
				elif [[ $norm =~ ^[+-]?((0|[1-9][0-9]*)(\.[0-9]+)?|\.[0-9]+)([eE][+-]?[0-9]+)?$ ]]; then
					stype=number
					tok=$norm
				else
					P_ERR="invalid TOML value: $tok"
					return 1
				fi
			fi
		fi
		new_node "$label" scalar "$tok" "$stype" "$parent"
		;;
	esac
	return 0
}

parse_toml() {
	P_S=$1
	P_POS=0
	P_LEN=${#P_S}
	P_ERR=""
	new_node "" object "" "" -1
	local root=$NEW_ID cur=$NEW_ID c is_array nkeys target i
	while :; do
		t_skip_ws_comments
		((P_POS >= P_LEN)) && break
		c=${P_S:P_POS:1}
		if [[ $c == '[' ]]; then
			is_array=0
			if [[ ${P_S:P_POS+1:1} == '[' ]]; then
				is_array=1
				P_POS=$((P_POS + 2))
			else
				P_POS=$((P_POS + 1))
			fi
			toml_parse_key_path || return 1
			t_skip_spaces
			if ((is_array)); then
				if [[ ${P_S:P_POS:2} != ']]' ]]; then
					P_ERR="expected ']]' after array of tables header"
					return 1
				fi
				P_POS=$((P_POS + 2))
				toml_open_array_table "$root" || return 1
				cur=$TCH
			else
				if [[ ${P_S:P_POS:1} != ']' ]]; then
					P_ERR="expected ']' after table header"
					return 1
				fi
				P_POS=$((P_POS + 1))
				toml_navigate_table "$root" || return 1
				cur=$TCH
			fi
		else
			toml_parse_key_path || return 1
			nkeys=${#T_KEYS[@]}
			t_skip_spaces
			if [[ ${P_S:P_POS:1} != '=' ]]; then
				P_ERR="expected '=' after key"
				return 1
			fi
			P_POS=$((P_POS + 1))
			target=$cur
			for ((i = 0; i < nkeys - 1; i++)); do
				toml_table_child "$target" "${T_KEYS[i]}" || return 1
				target=$TCH
			done
			toml_parse_value "$target" "${T_KEYS[nkeys - 1]}" || return 1
			t_skip_spaces
			c=${P_S:P_POS:1}
			if [[ -n $c && $c != $'\n' && $c != $'\r' && $c != '#' ]]; then
				P_ERR="unexpected character after TOML value: $c"
				return 1
			fi
		fi
	done
	return 0
}

X_S="" X_POS=0 X_LEN=0 X_ERR="" XML_NODE_ID=-1
XML_DECODED=""

xml_starts_with() {
	[[ ${X_S:X_POS:${#1}} == "$1" ]]
}

xml_advance_past() {
	local marker=$1 rest=${X_S:X_POS}
	if [[ $rest == *"$marker"* ]]; then
		local pre=${rest%%"$marler"*}
		X_POS=$((X_POS + ${#pre} + ${#marker}))
		return 0
	fi
	X_ERR="expected '$marker'"
	return 1
}

xml_decode() {
	local s=$1 out="" i=0 ch rest cp h dec
	local n=${#s}
	local re_named='^&(amp|lt|gt|quot|apos);'
	local re_hex='^&#x([0-9A-Fa-f]+);'
	local re_dec='^&#([0-9]+);'
	while ((i < n)); do
		ch=${s:i:1}
		if [[ $ch == '&' ]]; then
			rest=${s:i}
			if [[ $rest =~ $re_named ]]; then
				case ${BASH_REMATCH[1]} in
				amp) out+='&' ;;
				lt) out+='<' ;;
				gt) out+'>' ;;
				quot) out+='"' ;;
				apos) out+="'" ;;
				esac
				i=$((i + ${#BASH_REMATCH[0]}))
				continue
			elif [[ $rest =~ $re_hex ]]; then
				cp=$((16#${BASH_REMATCH[1]}))
				i=$((i + ${#BASH_REMATCH[0]}))
				if ((cp > 0 && cp <= 0x10FFFF)); then
					printf -v h '%08x' "$cp"
					printf -v dec '%b' "\\U$h"
					out+=$dec
				fi
				continue
			elif [[ $rest =~ $re_dec ]]; then
				cp=$((10#${BASH_REMATCH[1]}))
				i=$((i + ${#BASH_REMATCH[0]}))
				if ((cp > 0 && cp <= 0x10FFFF)); then
					printf -v h '%08x' "$cp"
					printf -v dec '%b' "\\U$h"
					out+=$dec
				fi
				continue
			fi
		fi
		out+=$ch
		i=$((i + 1))
	done
	XML_DECODED=$out
}

xml_skip_decl() {
	X_POS=$((X_POS + 2))
	local depth=0 ch quote=""
	while ((X_POS < X_LEN)); do
		ch=${X_S:X_POS:1}
		X_POS=$((X_POS + 1))
		if [[ -n $quote ]]; then
			[[ $ch == "$quote" ]] && quote=""
			continue
		fi
		case $ch in
		'"' | "'") quote=$ch ;;
		'[') depth=$((depth + 1));;
		']') ((depth > 0)) && depth=$((depth - 1)) ;;
		'>')
			if ((depth == 0)); then
				return 0
			fi
			;;
		esac
	done
	X_ERR="unterminated declaration"
	return 1
}

xml_parse_element() {
	local parent=$1 ch name start astart aname q vstart rawval aval cname cstart
	local node i selfclose has_elem
	X_POS=$((X_POS + 1))
	start=$X_POS
	while ((X_POS < X_LEN)); do
		ch=${X_S:X_POS:1}
		case $ch in
		[[:space:]] | '/' | '>') break ;;
		esac
		X_POS=$((X_POS + 1))
	done
	name=${X_S:start:X_POS-start}
	if [[ -z $name ]]; then
		X_ERR="expected XML tag name"
		return 1
	fi

	local -a anames=() avals=()
	selfclose=0
	while :; do
		while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} == [[:space:]] ]]; do
			X_POS=$((X_POS + 1))
		done
		if ((X_POS >= X_LEN)); then
			X_ERR="unterminated start tag <$name>"
			return 1
		fi
		ch=${X_S:X_POS:1}
		if [[ $ch == '/' ]]; then
			if [[ ${X_S:X_POS:2} == '/>' ]]; then
				X_POS=$((X_POS + 2))
				selfclose=1
				break
			fi
			X_ERR="malformed self closing tag <$name>"
			return 1
		elif [[ $ch == '>' ]]; then
			X_POS=$((X_POS + 1))
			break
		fi
		astart=$X_POS
		while ((X_POS < X_LEN)); do
			ch=${X_S:X_POS:1}
			case $ch in
			[[:space:]] | '=' | '/' | '>') break ;;
			esac
			X_POS=$((X_POS + 1))
		done
		aname=${X_S:astart:X_POS-astart}
		if [[ -z $aname ]]; then
			X_ERR="invalid attribute in <$name>"
			return 1
		fi
		while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} == [[:space:]] ]]; do
			X_POS=$((X_POS + 1))
		done
		if [[ ${X_S:X_POS:1} != '=' ]]; then
			X_ERR="expected '=' after attribute $aname"
			return 1
		fi
		X_POS=$((X_POS + 1))
		while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} == [[:space:]] ]]; do
			X_POS=$((X_POA + 1))
		done
		q=${X_S:X_POS:1}
		if [[ $q != '"' && $q != "'" ]]; then
			X_ERR="expected quoted value for attribute $aname"
			return 1
		fi
		X_POS=$((X_POS + 1))
		vstart=$X_POS
		while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} != "$q" ]]; do
			X_POS=$((X_POS + 1))
		done
		if ((X_POS >= X_LEN)); then
			X_ERR="unterminated value for attribute $aname"
			return 1
		fi
		rawval=${X_S:vstart:X_POS-vstart}
		X_POS=$((X_POS + 1))
		xml_decode "$rawval"
		aval=$XML_DECODED
		anames+=("$aname")
		avals+=("$aval")
	done
	
	new_node "<$name>" element "" "" "$parent"
	node=$NEW_ID
	for ((i = 0; i < ${#anames[@]}; i++)); do
		new_node "@${anames[i]}" attribute "${avals[i]}" string "$node"
	done
	if ((selfclose)); then
		XML_NODE_ID=$node
		return 0
	fi

	local -a texts=()
	local tstart val
	has_elem=0
	while :; do
		if ((X_POS >= X_LEN)); then
			X_ERR="unclosed XML tag <$name>"
			return 1
		fi
		ch=${X_S:X_POS:1}
		if [[ $ch == '<' ]]; then
			if xml_starts_with '</'; then
				X_POS=$((X_POS + 2))
				cstart=$X_POS
				while ((X_POS < X_LEN)); do
					ch=${X_S:X_POS:1}
					case $ch in
					[[:space:]] | '>') break ;;
					esac
					X_POS=$((X_POS + 1))
				done
				cname=${X_S:cstart:X_POS-cstart}
				while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} == [[:space:]] ]]; do
					X_POS=$((X_POS + 1))
				done
				if [[ ${X_S:X_POS:1} != '>' ]]; then
					X_ERR="expected '>' in closing tag </$cname>"
					return 1
				fi
				X_POS=$((X_POS + 1))
				if [[ $cname != "$name" ]]; then
					X_ERR="mismatched closing tag </$cname> for <$name>"
					return 1
				fi
				break
			elif xml_starts_with '<!--'; then
				X_POS=$((X_POS + 4))
				xml_advance_past '-->' || return 1
			elif xml_starts_with '<![CDATA['; then
				X_POS=$((X_POS + 9))
				rawval=${X_S:X_POS}
				if [[ $rawval == *']]>'* ]]; then
					local pre=${rawval%%']]>'*}
					X_POS=$((X_POS + ${#pre} + 3))
					trim_ws "$pre"
					val=$TRIM_RESULT
					if [[ -n $val ]]; then
						new_node "#text" text "$val" string "$node"
						texts+=("$val")
					fi
				else
					X_ERR="unterminated CDATA section"
					return 1
				fi
			elif xml_starts_with '<?'; then
				X_POS=$((X_POS + 2))
				xml_advance_past '?>' || return 1
			elif xml_starts_with '<!'; then
				xml_skip_decl || return 1
			else
				xml_parse_element "$node" || return 1
				has_elem=1
			fi
		else
			tstart=$X_POS
			while ((X_POS < X_LEN)) && [[ ${X_S:X_POS:1} != '<' ]]; do
				X_POS=$((X_POS + 1))
			done
			rawval=${X_S:tstart:X_POS-tstart}
			xml_decode "$rawval"
			trim_ws "$XML_DECODED"
			val=$TRIM_RESULT
			if [[ -n $val ]]; then
				new_node "#text" text "$val" string "$node"
				texts+=("$val")
			fi
		fi
	done
	
	if ((${#anames[@]} == 0 && has_elem == 0 && ${#texts[@]} > 0)); then
		local joined IFS=""
		joined="${texts[*]}"
		N_KIND[node]=xml_leaf
		N_VALUE[node]=$joined
		N_STYPE[node]=string
		N_FIRST[node]=-1
		N_LAST[node]=-1
	fi
	XML_NODE_ID=$node
	return 0
}

parse_xml() {
	X_S=$1
	X_POS=0
	X_LEN=${#X_S}
	X_ERR=""
	local ch
	while ((X_POS < X_LEN)); do
		ch=${X_S:X_POS:1}
		if [[ $ch == [[:space:]] ]]; then
			X_POS=$((X_POS + 1))
			continue
		fi
		if xml_starts_with '<?'; then
			X_POS=$((X_POS + 2))
			xml_advance_past '?>' || return 1
			continue
		fi
		if xml_starts_with '<!--'; then
			X_POs=$((X_POS + 4))
			xml_advance_past '-->' || return 1
			continue
		fi
		if xml_starts_with '<!'; then
			xml_skip_decl || return 1
			continue
		fi
		break
	done
	if ((X_POS >= X_LEN)); then
		X_ERR="no root element found"
		return 1
	fi
	if [[ ${X_S:X_POS:1} != '<' ]]; then
		X_ERR="expected root element"
		return 1
	fi
	xml_parse_element -1 || return 1
	while ((X_POS < X_LEN)); do
		ch=${X_S:X_POS:1}
		if [[ $ch == [[:space:]] ]]; then
			X_POS=$((X_POS + 1))
			continue
		fi
		if xml_starts_with '<!--'; then
			X_POS=$((X_POS + 4))
			xml_advance_past '-->' || return 1
			continue
		fi
		if xml_starts_with '<?'; then
			X_POS=$((X_POS + 2))
			xml_advance_past '?>' || return 1
			continue
		fi
		X_ERR="unexpected content after root element"
		return 1
	done
	return 0
}

Y_LINES=() Y_COUNT=0 Y_I=0 Y_INDENT=0 Y_TRIM=""
YC_RESULT="" Y_KEY="" Y_REST=""
DEC_RESULT="" DEC_OK=0
YS_VAL="" YS_TYPE=""

yaml_strip_comment() {
	local s=$1 out="" ch prev="" in_s=0 in_d=0 esc=0 i
	for ((i=0; i < ${#s}; i++)); do
		ch=${s:i:1}
		if ((in_d)); then
			out+=$ch
			if ((esc)); then
				esc=0
			elif [[ $ch == "\\" ]]; then
				esc=1
			elif [[ $ch == '"' ]]; then
				in_d=0
			fi
			prev=$ch
			continue
		fi
		if ((in_s)); then
			out+=$ch
			if [[ $ch == "'" ]]; then
				if [[ ${s:i+1:1} == "'" ]]; then
					out+="'"
					i=$((i + 1))
				else
					in_s=0
				fi
			fi
			prev=$ch
			continue
		fi
		case $ch in
		'"')
			in_d=1
			out+=$ch
			;;
		"'")
			in_s=1
			out+=$ch
			;;
		'#')
			if [[ -z $prev || $prev == [[:space:]] ]]; then
				break
			fi
			out+=$ch
			;;
		*) out+=$ch ;;
		esac
		prev=$ch
	done
	YC_RESULT=$out
}

yaml_skip_noise() {
	local l trimmed
	while ((Y_I < Y_COUNT)); do
		l=${Y_LINES[Y_I]}
		l=${l%$'\r'}
		trimmed=${l#"${l%%[![:space:]]*}"}
		if [[ -z $trimmed || $trimmed == '#'* || $trimmed == '%'* ]]; then
			Y_I=$((Y_I + 1))
			continue
		fi
		if [[ $trimmed == '---' || $trimmed == '...' || $trimmed =~ ^(---|\.\.\.)[[:space:]]*(#.*)?$ ]]; then
			Y_I=$((Y_I + 1))
			continue
		fi
		return 0
	done
	return 1
}

yaml_line_info() {
	local l=${Y_LINES[Y_I]}
	l=${l%$'\r'}
	local i=0 c raw t
	while ((i < ${#l})); do
		c=${l:i:1}
		if [[ $c == ' ' || $C == $'\t' ]]; then
			i=$((i + 1))
		else
			break
		fi
	done
	Y_INDENT=$i
	raw=${l:i}
	yaml_strip_comment "$raw"
	t=$YC_RESULT
	t="${t%"${t##*[![:space:]]}"}"
	Y_TRIM=$t
}

yaml_is_seq() {
	[[ $1 == "-" || $1 == "- "* ]]
}

yaml_split_kv() {
	local s=$1 i ch next keypart is_quoted=0
	local in_s=0 in_d=0 esc=0 depth_s=0 depth_c=0
	for ((i = 0; i < ${#s}; i++)); do
		ch=${s:i:1}
		if ((in_d)); then
			if ((esc)); then
				esc=0
			elif [[ $ch == "\\" ]]; then
				esc=1
			elif [[ $ch == '"' ]]; then
				in_d=0
			fi
			continue
		fi
		if ((in_s)); then
			if [[ $ch == "'" ]]; then
				if [[ ${s:i+1:1} == "'" ]]; then
					i=$((i + 1))
				else
					in_s=0
				fi
			fi
			continue
		fi
		case $ch in
		'"') in_d=1 ;;
		"'") in_s=1 ;;
		'[') depth_s=$((depth_s + 1)) ;;
		']') ((depth_s > 0)) && depth_s=$((depth_s - 1)) ;;
		'{') depth_c=$((depth_c + 1)) ;;
		'}') ((depth_c > 0)) && depth_c=$((depth_c - 1)) ;;
		':')
			if ((depth_s == 0 && depth_c == 0)); then
				next=${s:i+1:1}
				keypart=${s:0:i}
				trim_ws "$keypart"
				keypart=$TRIM_RESULT
				is_quoted=0
				if ((${#keypart} >= 2)); then
					if [[ ${keypart:0:1} == '"' && ${keypart: -1} == '"' ]]; then
						is_quoted=1
					fi
					if [[ ${keypart:0:1} == "'" && ${keypart: -1} == "'" ]]; then
						is_quoted=1
					fi
				fi
				if [[ -z $next || $next == [[:space:]] ]] || ((is_quoted)); then
					Y_KEY=$keypart
					trim_ws "${s:i+1}"
					Y_REST=$TRIM_RESULT
					return 0
				fi
			fi
			;;
		esac
	done
	return 1
}

decode_double_full() {
	local s=$1 old_s=$P_S old_pos=$P_POS old_len=$P_LEN old_err=$P_ERR
	P_S=$s
	P_POS=0
	P_LEN=${#P_S}
	P_ERR=""
	if scan_double_string && ((P_POS == P_LEN)); then
		DEC_RESULT=$STR_OUT
		DEC_OK=1
	else
		DEC_RESULT=$s
		DEC_OK=0
	fi
	P_S=$old_s
	P_POS=$old_pos
	P_LEN=$old_len
	P_ERR=$old_err
	return 0
}

decode_single_full() {
	local s=$1 inner
	DEC_OK=0
	DEC_RESULT=$s
	if ((${#s} >= 2)) && [[ ${s:0:1} == "'" && ${s: -1} == "'" ]]; then
		inner=${s:1:${#s}-2}
		inner=${inner//"''"/"'"}
		DEC_RESULT=$inner
		DEC_OK=1
	fi
	return 0
}

yaml_decode_key() {
	local k=$1
	trim_ws "$k"
	k=$TRIM_RESULT
	if ((${#k} >= 2)) && [[ ${k:0:1} == '"' && ${k: -1} == '"' ]]; then
		decode_double_full "$k"
		Y_KEY=$DEC_RESULT
	elif ((${#k} >= 2)) && [[ ${k:0:1} == "'" && ${k: -1} == "'" ]]; then
		decode_single_full "$k"
		Y_KEY=$DEC_RESULT
	else
		Y_KEY=$k
	fi
}

yaml_classify_plain() {
	local raw=$1 norm
	case $raw in
	'' | null | Null | NULL | '~')
		YS_VAL=null
		YS_TYPE=null
		return
		;;
	true | True | yes | Yes | YES | on | On | ON)
		YS_VAL=true
		YS_TYPE=bool
		return
		;;
	false | False | FALSE | no | No | NO | off | Off | OFF)
		YS_VAL=false
		YS_TYPE=bool
		return
		;;
	esac
	if [[ $raw =~ ^[+-]?\.(inf|Inf|INF)$ || $raw =~ ^\.(nan|NaN|NAN)$ ]]; then
		YS_VAL=$raw
		YS_TYPE=number
		return
	fi
	norm=${raw//_/}
	if [[ $norm =~ ^[+-]?0x[0-9a-fA-F]+$ || $norm =~ ^[+-]?0o[0-7]+$ || $norm =~ ^[+-]?0b[01]+$ || $norm =~ ^[+-]?(0|[1-9][0-9]*)$ ]]; then
		YS_VAL=$norm
		YS_TYPE=number
	elif [[ $norm =~ ^[+-]?(([0-9]+\.[0-9]*)|(\.[0-9]+)|([0-9]+[eE][+-]?[0-9]+)|([0-9]+\.[0-9]*[eE][+-]?[0-9]+))$  ]]; then
		YS_VAL=$norm
		YS_TYPE=number
	elif [[ $raw =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt\ ][0-9]{2}:[0-9]{2}:[0-9]{2}.*)?$ ]]; then
		YS_VAL=$raw
		YS_TYPE=datetime
	else
		YS_VAL=$raw
		YS_TYPE=string
	fi
}

yaml_make_scalar() {
	local parent=$1 label=$2 raw=$3 v c
	trim_ws "$raw"
	v=$TRIM_RESULT
	c=${v:0:1}
	if [[ $c == '"' ]]; then
		decode_double_full "$v"
		if ((!DEC_OK)); then
			P_ERR="invalid or unterminated double quoted scalar"
			return 1
		fi
		new_node "$label" scalar "$DEC_RESULT" string "$parent"
	elif [[ $c == "'" ]]; then
		decode_single_full "$v"
		if ((!DEC_OK)); then
			P_ERR="invalid or unterminated single quoted scalar"
			return 1
		fi
		new_node "$label" scalar "$DEC_RESULT" string "$parent"
	else
		yaml_classify_plain "$v"
		new_node "$label" scalar "$YS_VAL" "$YS_TYPE" "$parent"
	fi
	return 0
}

yaml_flow_skip_ws() {
	local c
	while ((P_POS < P_LEN)); do
		c=${P_S:P_POS:1}
		case $c in
		' ' | $'\t' | $'\n' | $'\r') P_POS=$((P_POS + 1)) ;;
		*) break ;;
		esac
	done
}

yaml_flow_parse_value() {
	local parent=$1 label=$2 c node idx key ch kstart start val
	yaml_flow_skip_ws
	if ((P_POS >= P_LEN)); then
		P_ERR="unexpected end of YAML flow collection"
		return 1
	fi
	c=${P_S:P_POS:1}
	case $c in
	'[')
		new_node "$label" array "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		idx=0
		while :; do
			yaml_flow_skip_ws
			if ((P_POS >= P_LEN)); then
				P_ERR="unterminated flow sequence"
				return 1
			fi
			if [[ ${P_S:P_POS:1} == ']' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			fi
			yaml_flow_parse_value "$node" "[$idx]" || return 1
			idx=$((idx + 1))
			yaml_flow_skip_ws
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == ']' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or ']' in YAML flow sequence"
				return 1
			fi
		done
		;;
	'{')
		new_node "$label" object "" "" "$parent"
		node=$NEW_ID
		P_POS=$((P_POS + 1))
		while :; do
			yaml_flow_skip_ws
			if ((P_POS >= P_LEN)); then
				P_ERR="unterminated flow mapping"
				return 1
			fi
			if [[ ${P_S:P_POS:1} == '}' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			fi
			ch=${P_S:P_POS:1}
			if [[ $ch == '"' ]]; then
				scan_double_string || return 1
				key=$STR_OUT
			elif [[ $ch == "'" ]]; then
				scan_yaml_single_string || return 1
				key=$STR_OUT
			else
				kstart=$P_POS
				while ((P_POS < P_LEN)); do
					ch=${P_S:P_POS:1}
					if [[ $ch == ':' || $ch == ',' || $ch == '}' ]]; then
						break
					fi
					P_POS=$((P_POS + 1))
				done
				trim_ws "${P_S:kstart:P_POS-kstart}"
				key=$TRIM_RESULT
			fi
			yaml_flow_skip_ws
			if [[ ${P_S:P_POS:1} != ':' ]]; then
				P_ERR="expected ':' in YAML flow mapping"
				return 1
			fi
			P_POS=$((P_POS + 1))
			yaml_flow_skip_ws
			if ((P_POS >= P_LEN)) || [[ ${P_S:P_POS:1} == ',' || ${P_S:P_POS:1} == '}' ]]; then
				new_node "$key" scalar "null" null "$node"
			else
				yaml_flow_parse_value "$node" "$key" || return 1
			fi
			yaml_flow_skip_ws
			c=${P_S:P_POS:1}
			if [[ $c == ',' ]]; then
				P_POS=$((P_POS + 1))
				continue
			elif [[ $c == '}' ]]; then
				P_POS=$((P_POS + 1))
				return 0
			else
				P_ERR="expected ',' or '}' in YAML flow mapping"
				return 1
			fi
		done
		;;
	'"')
		scan_double_string || return 1
		new_node "$label" scalar "$STR_OUT" string "$parent"
		;;
	"'")
		scan_yaml_single_string || return 1
		new_node "$label" scalar "$STR_OUT" string "$parent"
		;;
	*)
		start=$P_POS
		while ((P_POS < P_LEN)); do
			ch=${P_S:P_POS:1}
			if [[ $ch == ',' || $ch == ']' || $ch == '}' ]]; then
				break
			fi
			P_POS=$((P_POS + 1))
		done
		trim_ws "${P_S:start:P_POS-start}"
		val=$TRIM_RESULT
		if [[ -z $val ]]; then
			P_ERR="expected YAML flow value"
			return 1
		fi
		yaml_classify_plain "$val"
		new_node "$label" scalar "$YS_VAL" "$YS_TYPE" "$parent"
		;;
	esac
	return 0
}	

yaml_flow_balanced() {
	local s=$1 i ch depth=0 in_s=0 in_d=0 esc=0
	for ((i = 0; i < ${#s}; i++)); do
		ch=${s:i:1}
		if ((in_d)); then
			if ((esc)); then
				esc=0
			elif [[ $ch == "\\" ]]; then
				esc=1
			elif [[ $ch == '"' ]]; then
				in_d=0
			fi
			continue
		fi
		if ((in_s)); then
			if [[ $ch == "'" ]]; then
				if [[ ${s:i+1:1} == "'" ]]; then
					i=$((i + 1))
				else
					in_s=0
				fi
			fi
			continue
		fi
		case $ch in
		'"') in_d=1 ;;
		"'") in_s=1 ;;
		'[' | '{') depth=$((depth + 1)) ;;
		']' | '}') depth=$((depth - 1)) ;;
		esac
	done
	((depth <= 0))
}

yaml_add_inline_value() {
	local parent=$1 label=$2 raw=$3
	trim_ws "$raw"
	raw=$TRIM_RESULT
	if [[ -z $raw ]]; then
		new_node "$label" scalar "null" null "$parent"
		return 0
	fi
	local c=${raw:0:1}
	if [[ $c == '[' || $c == '{' ]]; then
		local combined=$raw l
		while ! yaml_flow_balanced "$combined" && ((Y_I < Y_COUNT)); do
			l=${Y_LINES[Y_I]}
			l=${l%$'\r'}
			yaml_strip_comment "$l"
			combined+=" ${YC_RESULT}"
			Y_I=$((Y_I + 1))
		done
		P_S=$combined
		P_POS=0
		P_LEN=${#P_S}
		P_ERR=""
		yaml_flow_parse_value "$parent" "$label" || return 1
		yaml_flow_skip_ws
		if ((P_POS < P_LEN)); then
			P_ERR="unexpected trailing content after YAML flow collection"
			return 1
		fi
		return 0
	fi
	yaml_make_scalar "$parent" "$label" "$raw"
}

yaml_parse_block_scalar() {
	local parent=$1 key=$2 indent=$3 indicator=$4
	local folded=0 chomp=clip
	[[ ${indicator:0:1} == '>' ]] && folded=1
	[[ $indicator == *-* ]] && chomp=strip
	[[ $indicator == *+* ]] && chomp=keep
	local -a blines=()
	local block_indent=-1 l i line joined count prev_nonempty
	while ((Y_I < Y_COUNT)); do
		l=${Y_LINE[Y_I]}
		l=${l%$'\r'}
		if [[ $l =~ ^[[:space:]]*$ ]]; then
			blines+=("")
			Y_I=$((Y_I + 1))
			continue
		fi
		i=0
		while [[ ${l:i:1} == ' ' ]]; do
			i=$((i + 1))
		done
		if ((i <= indent)); then
			break
		fi
		if ((block_indent < 0)); then
			block_indent=$i
		fi
		if ((i >= block_indent)); then
			blines+=("${l:block_indent}")
		else
			blines+=("${l:i}")
		fi
		Y_I=$((Y_I + 1))
	done
	count=${#blines[@]}
	if ((folded)); then
		joined=""
		prev_nonempty=0
		for ((i = 0; i < count; i++)); do
			line=${blines[i]}
			if [[ -z $line ]]; then
				joined+=$'\n'
				prev_nonempty=0
			else
				if ((prev_nonempty)); then
					joined+=" "
				fi
				joined+=$line
				prev_nonempty=1
			fi
		done
	else
		local IFS=$'\n'
		joined="${blines[*]}"
	fi
	case $chomp in
	strip)
		while [[ $joined == *$'\n' ]]; do
			joined=${joined%$'\n'}
		done
		;;
	clip)
		while [[ $joined == *$'\n' ]]; do
			joined=${joined%$'\n'}
		done
		[[ -n $joined ]] && joined+=$'\n'
		;;
	keep)
		if [[ -n $joined != *$'\n' ]]; then
			joined+=$'\n'
		fi
		;;
	esac
	new_node "$key" scalar "$joined" string "$parent"
	return 0
}

yaml_handle_mapping_entry() {
	local parent=$1 indent=$2 key=$3 rest=$4
	local ni nt child
	if [[ -z $rest ]]; then
		yaml_skip_noise
		if ((Y_I < Y_COUNT)); then
			yaml_line_info
			ni=$Y_INDENT
			nt=$Y_TRIM
			if ((ni > indent)); then
				if yaml_is_seq "$nt"; then
					new_node "$key" array "" "" "$parent"
					child=$NEW_ID
					yaml_parse_sequence "$child" "$ni"
					return $?
				else
					new_node "$key" object "" "" "$parent"
					child=$NEW_ID
					yaml_parse_mapping "$child" "$ni"
					return $?
				fi
			elif ((ni == indent)) && yaml_is_seq "$nt"; then
				new_node "$key" array "" "" "$parent"
				child=$NEW_ID
				yaml_parse_sequence "$child" "$ni"
				return $?
			fi
		fi
		new_node "$key" scalar "null" null "$parent"
		return 0
	fi
	local re_ind='^[|>][0-9+-]*$'
	if [[ $rest =~ $re_ind ]]; then
		yaml_parse_block_scalar "$parent" "$key" "$indent" "$rest"
		return $?
	fi
	yaml_add_inline_value "$parent" "$key" "$rest"
}

yaml_parse_mapping() {
	local parent=$1 indent=$2 ind trim key rest
	while :; do
		yaml_skip_noise || break
		yaml_line_info
		ind=$Y_INDENT
		trim=$Y_TRIM
		if ((ind < indent)); then
			break
		fi
		if ((ind > indent)); then
			Y_I=$((Y_I + 1))
			continue
		fi
		if [[ -z $trim ]]; then
			Y_I=$((Y_I + 1))
			continue
		fi
		if yaml_is_seq "$trim"; then
			break
		fi
		if ! yaml_split_kv "$trim"; then
			Y_I=$((Y_I + 1))
			continue
		fi
		key=$Y_KEY
		rest=$Y_REST
		Y_I=$((Y_I + 1))
		yaml_decode_key "$key"
		yaml_handle_mapping_entry "$parent" "$indent" "$Y_KEY" "$rest" || return 1
	done
	return 0
}

yaml_parse_sequence() {
	local parent=$1 indent=$2 idx=0 ind trim after sp item content_indent label
	local ni nt child first_key first_rest obj
	while :; do
		yaml_skip_noise || break
		yaml_line_info
		ind=$Y_INDENT
		trim=$Y_TRIM
		if ((ind < indent)); then
			break
		fi
		if ((ind > indent)); then
			Y_I=$((Y_I + 1))
			continue
		fi
		if [[ -z $trim ]]; then
			Y_I=$((Y_I + 1))
			continue
		fi
		if ! yaml_is_seq "$trim"; then
			break
		fi
		after=${trim:1}
		sp=0
		while [[ ${after:sp:1} == ' ' ]]; do
			sp=$((sp + 1))
		done
		item=${after:sp}
		content_indent=$((indent + 1 + sp))
		yaml_strip_comment "$item"
		item=$YC_RESULT
		trim_ws "$item"
		item=$TRIM_RESULT
		Y_I=$((Y_I + 1))
		label="[$idx]"
		idx=$((idx + 1))
		if [[ -z $item ]]; then
			yaml_skip_noise
			if ((Y_I < Y_COUNT)); then
				yaml_line_info
				ni=$Y_INDENT
				nt=$Y_TRIM
				if ((ni > indent)); then
					if yaml_is_seq "$nt"; then
						new_node "$label" array "" "" "$parent"
						child=$NEW_ID
						yaml_parse_sequence "$child" "$ni" || return 1
					else
						new_node "$label" object "" "" "$parent"
						child=$NEW_ID
						yaml_parse_mapping "$child" "$ni" || return 1
					fi
					continue
				fi
			fi
			new_node "$label" scalar "null" null "$parent"
			continue
		fi
		if yaml_split_kv "$item"; then
			first_key=$Y_KEY
			first_rest=$Y_REST
			new_node "$label" object "" "" "$parent"
			obj=$NEW_ID
			yaml_decode_key "$first_key"
			yaml_handle_mapping_entry "$obj" "$content_indent" "$Y_KEY" "$first_rest" || return 1
			yaml_parse_mapping "$obj" "$content_indent" || return 1
		else
			yaml_add_inline_value "$parent" "$label" "$item" || return 1
		fi
	done
	return 0
}	

parse_yaml() {
	mapfile -t Y_LINES <<< "$1"
	Y_COUNT=${#Y_LINES[@]}
	Y_I=0
	yaml_skip_noise
	if ((Y_I >= Y_COUNT)); then
		new_node "" empty "" "" -1
		return 0
	fi
	yaml_line_info
	local ind=$Y_INDENT trim=$Y_TRIM raw
	if yaml_is_seq "$trim"; then
		new_node "" array "" "" -1
		local root=$NEW_ID
		yaml_parse_sequence "$root" "$ind" || return 1
	elif yaml_split_kv "$trim"; then
		new_node "" onject "" "" -1
		local root=$NEW_ID
		yaml_parse_mapping "$root" "$ind" || return 1
	else
		raw=$trim
		Y_I=$((Y_I + 1))
		yaml_add_inline_value -1 "" "$raw" || return 1
	fi
	return 0
}

CURSOR_HIDDEN=0
SPEED_MILLI=1000

cleanup_cursor() {
	if ((CURSOR_HIDDEN)); then
		printf '\033[?25h'
		CURSOR_HIDDEN=0
	fi
}

visible_length() {
	local s=$1 n=0 i=0 ch
	local len=${#s}
	while ((i < len)); do
		ch=${s:i:1}
		if [[ $ch == $'\033' ]]; then
			i=$((i + 1))
			while ((i < len)); do
				ch=${s:i:1}
				i=$((i + 1))
				[[ $ch == 'm' ]] && break
			done
		else
			n=$((n + 1))
			i=$((i + 1))
		fi
	done
	VIS_LEN=$n
}

us_to_sec() {
	local us=$1
	local sec=$((us / 1000000)) frac=$((us % 1000000))
	printf -v US_SEC '$d.$06d' "$sec" "$frac"
}

parse_speed_milli() {
	local s=$1 int frac
	if [[ $s == *.* ]]; then
		int=${s%%.*}
		frac=${s#*.}
	else
		int=$s
		frac=""
	fi
	[[ -z $int ]] && int=0
	frac="${frac}000"
	frac=${frac:0:3}
	SPEED_MILLI=$((10#$int * 1000 + 10#$frac))
}

animate_line() {
	local line=$1 chunk_size=$2 frames=$3 char_us=$4 line_us=$5
	local chunk="" count=0 emitted=0 i=0 len=${#line} ch delay_us
	if ((frames <= 1)); then
		printf '%s\n' "$line"
		if ((line_us > 0)); then
			us_to_sec "$line_us"
			sleep "$US_SEC"
		fi
		return 0
	fi
	while ((i < len)); do
		ch=${line:i:1}
		if [[ $ch == $'\033' ]]; then
			chunk+=$ch
			i=$((i + 1))
			while ((i < len)); do
				ch=${line:i:1}
				chunk+=$ch
				i=$((i + 1))
				[[ $ch == 'm' ]] && break
			done
			continue
		fi
		chunk+=$ch
		count=$((count + 1))
		i=$((i + 1))
		if ((count >= chunk_size && emitted < frames - 1)); then
			printf '$s' "$chunk"
			chunk=""
			count=0
			emitted=$((emitted + 1))
			delay_us=$((char_us * chunk_size))
			if ((delay_us > 0)); then
				us_to_sec "$delay_us"
				sleep "$US_SEC"
			fi
		fi
	done
	printf '%s\n' "$chunk"
	if ((line_us > 0)); then
		us_to_sec "$line_us"
		sleep "$US_SEC"
	fi
	return -
}

print_animated() {
	local total_chars=0 vlen line frames chunk_size nlines=${#LINES[@]}
	local char_us=0 base_line line_us type_chars=1
	for line in "${LINES[@]}"; do
		visible_length "$line"
		total_chars=$((total_chars + VIS_LEN))
	done
	if ((total_chars > 0)); then
		char_us=$((9000000 / total_chars))
		((char_us > 2500)) && char_us=2500
		char_us=$((char_us * 1000 / SPEED_MILLI))
	fi
	((nlines < 1)) && nlines=1
	base_line=$((5000000 / nlines))
	((base_line > 45000)) && base_line=45000
	((base_line < 800)) && base_line=800
	line_us=$((base_line * 1000 / SPEED_MILLI))
	((total_chars > 6000)) && type_chars=0

	printf '\033[?25l'
	CURSOR_HIDDEN=1
	for line in "${LINES[@]}"; do
		visible_length "$line"
		vlen=$VIS_LEN
		if ((!type_chars || vlen == 0)); then
			frames=1
			chunk_size=$vlen
			((chunk_size < 1)) && chunk_size=1
		else
			frames=$(((vlen + 23) / 24))
			((frames < 1)) && frames=1
			((frames > 5)) && frames=5
			chunk_size=$(((vlen + frames - 1) / frames))
			((chunk_size < 1)) && chunk_size=1
		fi
		animate_line "$line" "$chunk_size" "$frames" "$char_us" "$line_us"
	done
	printf '\033[?25h'
	CURSOR_HIDDEN=0
}

print_static() {
	printf '%s\n' "${LINES[@]}"
}
























































