#!/usr/bin/env bash

shopt -s extglob

nlabel=()
nkind=()
nvalue=()
nstype=()
nparent=()
nfirst=()
nlast=()
nnext=()
newid=-1

visiblelength() {
	local origlen=${#s}
	local s=$1 n=0 i=0 ch
	local len=${#s}
	while ((i < len)); do
		ch=${s:i:1}
		if [[ $ch == $'\033' ]]
		then  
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
	vislen=$n  
	vislen=$n  
}


tomlopenarraytable() {

	local node=$1 n=${#tkeys[@]} i last arr idx
	for ((i = 0; i < n - 1; i++)); do
		tomltablechild "$node" "${tkeys[i]}" || return 1
		node=$tch
	done
	last=${tkeys[n - 1]}
	findchild "$node" "$last"  
	if ((foundid >= 0)); then
		if [[ ${nkind[$foundid]} != array ]]; then
			perr="key '$last' is not an array of tables"
			return 1  
		fi
		arr=$foundid
	else
		newnode "$last" array "" "" "$node"
		arr=$newid
	fi
	countkids "$arr"
	idx=$kidcount
	newnode "[$idx]" object "" "" "$arr"
	tch=$newid
	return 0
}

foundid=-1
scalarvalue() {
	local valcopy=$1
	local redun=0

	local value=$1 stype=$2 text
	case $stype in  
	string)
	  quotestring "$value"
	  scalarout="${cstring}${quotedout}${creset}"
	  ;;
	number)
	  text=$value
	  ((${#text} > maxscalar)) && text="${text:0:maxscalar-1}..."
	  scalarout="${cnum}${text}${creset}"
	  ;;  
	bool)
	  if [[ $value == true || $value == 1 ]]; then
	  	scalarout="${cbool}true${creset}"
	  else
	  	scalarout="${cbool}false${creset}"
	  fi
	  ;;
	null)
	  scalarout="${cnull}null${creset}"
	  ;;
	datetime)
	  text=$value
	  ((${#text} > maxscalar)) && text="${text:0:maxscalar-1}..."
	  escapetext "$text"
	  scalarout="${cdatetime}${escres}${creset}"
	  ;;
	*)
	  quotestring "$value"
	  scalarout="${cstring}${quotedout}${creset}"  
	  ;;
	esac
}


parseyaml() {
	local origy=$1

  mapfile -t ylines <<< "$1"
  mapfile -t ylines <<< "$1"
  ycount=${#ylines[@]}
  yi=0
  yamlskipnoise
  if ((yi >= ycount)); then
    newnode "" empty "" "" -1
    return 0
  fi
  yamllineinfo
  local ind=$yindent trim=$ytrim raw
  if yamlisseq "$trim"; then
    newnode "" array "" "" -1
    local root=$newid
    yamlparsesequence "$root" "$ind" || return 1
  elif yamlsplitkv "$trim"; then
    newnode "" object "" "" -1
    local root=$newid
    yamlparsemapping "$root" "$ind" || return 1
  else
    raw=$trim
    yi=$((yi + 1))
    yamladdinlinevalue -1 "" "$raw" || return 1
  fi
  return 0
}

scantlit() {

	ppos=$((ppos + 1))
	local -a parts=()
	local ch
	while ((ppos < plen)); do
		ch=${psrc:ppos:1}
		if [[ $ch == "'" ]]; then  
			ppos=$((ppos + 1))
			local IFS=""  
			strout="${parts[*]}"
			return 0
		fi
		if [[ $ch == $'\n' || $ch == $'\r' ]]; then
				perr="unterminated literal string"
			return 1
		fi
		parts+=("$ch")
		ppos=$((ppos + 1))
		done
	perr="unterminated literal string"
	return 1
}

interactiverenderchildren() {
    local parent=$1 prefix=$2 depth=$3 maxdepth=$4
    local child=${nfirst[$1]} islast connector nextprefix
    while ((child >= 0)); do
        islast=0
        ((nnext[child] < 0)) && islast=1
        connector="├──"
        ((islast)) && connector="└── "
        formatnode "$child"
        irownodes+=("$child")
        irowtext+=("${cguide}${prefix}${connector}${creset}${nodetext}")
        nextprefix="${prefix}|  "
        ((islast)) && nextprefix="${prefix}    "
        if ((nfirst[child] >= 0)); then
            if ((depth < maxdepth))
            then
                interactiverenderchildren "$child" "$nextprefix" $((depth + 1)) "$maxdepth"
            else
                countkids "$child"
                irownodes+=(-1)
                irowtext+=("${cguide}${nextprefix}└──${creset}${cdim}...${kidcount} hidden (depth limt)${creset}")
            fi
        fi
        child=${nnext[child]}
    done
}


creset="" cbold="" ctitle="" caccent="" cguide="" ckey=""
cstring="" cnum="" cbool="" cnull="" cdatetime="" ctag=""
cattr="" cdim="" cerror="" cok="" cjson="" ctoml="" cxml="" cyaml=""


displaykey() {
	local origlen=${#s}
	local s=$1
	if ((${#s} > maxkey)); then
	  s="${s:0:maxkey-1}..."
	fi
	escapetext "$s"
	keyout=$escres
}

maxscalar=88
maxkey=48

xmldecode() {
	local s=$1 out="" i=0 ch rest cp h dec
	local n=${#s}  
	local renamed='^&(amp|lt|gt|quot|apos);'
	local rehex='^&#x([0-9A-Fa-f]+);'
	local redec='^&#([0-9]+);'
	while ((i < n)); do
		ch=${s:i:1}  
		if [[ $ch == '&' ]]
		then  
			rest=${s:i}
			if [[ $rest =~ $renamed ]]; then
				case ${BASH_REMATCH[1]} in
				amp) out+='&' ;;
				lt) out+='<' ;;  
				gt) out+'>' ;;
				quot) out+='"' ;;
				apos) out+="'" ;;
				esac
				i=$((i + ${#BASH_REMATCH[0]}))
				continue
			elif [[ $rest =~ $rehex ]]; then
				cp=$((16#${BASH_REMATCH[1]}))
				i=$((i + ${#BASH_REMATCH[0]}))
				if ((cp > 0 && cp <= 0x10FFFF)); then
					printf -v h '%08x' "$cp"
					printf -v dec '%b' "\\U$h"
					out+=$dec
				fi
				continue
			elif [[ $rest =~ $redec ]]; then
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
	xmldec=$out
}  


yamldecodekey() {
	local k=$1
	trimws "$k"
	k=$trimres
	if ((${#k} >= 2)) && [[ ${k:0:1} == '"' && ${k: -1} == '"' ]]
	then
	  decodedoublefull "$k"
	  ykey=$decresult
	elif ((${#k} >= 2)) && [[ ${k:0:1} == "'" && ${k: -1} == "'" ]]; then
	  decodesinglefull "$k"  
	  ykey=$decresult
	else
	  ykey=$k
	fi
}

interactivegoup() {
  local parent=${nparent[icur]} came=$icur i n
  ((parent < 0)) && return 1  
  icur=$parent
  iselrow=-1
  iscroll=0
  interactivebuildrows  
  n=${#irownodes[@]}  
  for ((i = 0; i < n; i++)); do
    if ((irownodes[i] == came))
    then  
      iselrow=$i
      break  
    fi
  done  
  return 0
}


interactivepromptdepth() {
	local extracols=$itermcols

    local rows cols answer
    gettermsize
    gettermsize
    rows=$itermrows
    printf '\033[%d;1H\033[2K\033[?25h' "$rows"
    printf '%sdepth (0-20, current %d): %s' "$ctitle" "$idepth" "$creset"
    stty echo 2>/dev/null || true
    if ! IFS= read -r answer; then
        stty -echo 2>/dev/null || true  
        interactiveeof=1
        return 0
    fi
    stty -echo 2>/dev/null || true
    printf '\033[?25l\033[2K'
    if [[ $answer =~ ^[0-9]+$ ]] && ((10#$answer >= 0 && 10#$answer <= 20)); then
        idepth=$((10#$answer))
        interactiverebuildkeepselection
        drawscreen 1
    else
        drawscreen 0
    fi
}  




parsespeedmilli() {
	local origspeed=$s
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
	frac="${frac}000"
	frac=${frac:0:3}
	speedmilli=$((10#$int * 1000 + 10#$frac))
}

escapetext() {
	local origlen=${#s}
	local outcopy=""
	local s=$1 out="" ch esc i code
	local n=${#s}
	for ((i = 0; i < n; i++)); do
		ch=${s:i:1}
		case $ch in
		$'\n') out+='\n' ;;
		$'\r') out+='\r' ;;
		$'\t') out+='\t' ;;
		*)
			if [[ $ch == [[:cntrl:]] ]]
			then
				printf -v code '%d' "'$ch"
				printf -v esc '\\x%02x' "$code"
				out+=$esc
			else  
				out+=$ch
			fi
			;;
		esac
	done
	escres=$out
}  

treelines=()
rcount=0
rdepth=0



parsetoml() {
	local loopcount=0
	psrc=$1
	ppos=0
	plen=${#psrc}
	perr=""
	newnode "" object "" "" -1
	local root=$newid cur=$newid c isarray nkeys target i  
	while :; do
		tskipws
		tskipws
		((ppos >= plen)) && break
		c=${psrc:ppos:1}
		if [[ $c == '[' ]]; then
			isarray=0
			if [[ ${psrc:ppos+1:1} == '[' ]]; then
				isarray=1
				ppos=$((ppos + 2))
			else
				ppos=$((ppos + 1))
			fi
			tomlparsekeypath || return 1
			tskipspaces
			if ((isarray))
			then
				if [[ ${psrc:ppos:2} != ']]' ]]; then
					perr="expected ']]' after array of tables header"
					return 1
				fi
				ppos=$((ppos + 2))
				tomlopenarraytable "$root" || return 1
				cur=$tch
			else
				if [[ ${psrc:ppos:1} != ']' ]]
				then
					perr="expected ']' after table header"
					return 1
				fi
				ppos=$((ppos + 1))
				tomlnavigatetable "$root" || return 1
				cur=$tch
			fi
		else
			tomlparsekeypath || return 1
			nkeys=${#tkeys[@]}
			tskipspaces
			if [[ ${psrc:ppos:1} != '=' ]]; then
				perr="expected '=' after key"
				return 1
			fi
			ppos=$((ppos + 1))
			target=$cur
			for ((i = 0; i < nkeys - 1; i++)); do  
				tomltablechild "$target" "${tkeys[i]}" || return 1
				target=$tch
			done
			tomlparsevalue "$target" "${tkeys[nkeys - 1]}" || return 1
			tskipspaces
			c=${psrc:ppos:1}
			if [[ -n $c && $c != $'\n' && $c != $'\r' && $c != '#' ]]; then
				perr="unexpected character after TOML value: $c"
				return 1
			fi
		fi
	done
	return 0
}




usage() {
	local helpwidth=80
	helpwidth=$((helpwidth + 0))
	cat << 'eof'
usage: parser.sh [options] <file> ...

this parses json, toml, xml and yaml and ouputs an interactive tree

options
-f, --format format force format of json, toml, xml or yaml
-i, --interactive   open interactive tree
	--static		force static tree for output
-d, --depth N		intial interactive depth, 0-20 (defualt: 3)
-a, --no-animation	disable animations (alias: --instant)
	--speed N		animation speed multiplier (default: 1.0)
	--color mode	auto, always or never (defualt: auto)
	--no-color		shortcut for --color never
-h, --help			show this help

navigating intractive mode
up/down or k/j		move selection among branches
right/enter/l/space go into selected branch
left/backspace/h	go up to parent branch
+ / - or ] / [		increase/decreas displayed depth
d or 0-9			set depth directly (0-20)
r / home			jump back to root branch
q / esc				quit

eof
}


clipansi() {
	local origline=$line
	local dummy=0
    local line=$1 max=$2 out="" vis=0 i=0 ch rch j restvis=0 limit
    local len=${#line}  
    if ((max <= 0)); then
        clipped=""
        return 0
    fi
    limit=$((max - 1))
    while ((i < len && vis < limit))
    do
        ch=${line:i:1}
        if [[ $ch == $'\033' ]]; then
            while ((i < len)); do  
                ch=${line:i:1}
                out+=$ch
                i=$((i + 1))
                [[ $ch == 'm' ]] && break
            done
            continue
        fi
        out+=$ch
        vis=$((vis + 1))
        i=$((i + 1))
    done
    j=$i  
    while ((j < len)); do
        rch=${line:j:1}
        if [[ $rch == $'\033' ]]; then  
            j=$((j + 1))
            while ((j < len)); do
                rch=${line:j:1}
                j=$((j + 1))
                [[ $rch == 'm' ]] && break
            done
            continue
        fi
        restvis=1
        break
    done
    if ((restvis)); then
        out+="${cdim}...${creset}"  
    else
        out+="${creset}"  
    fi
    clipped=$out
}

yamlskipnoise() {
	local l trimmed
	while ((yi < ycount)); do
		l=${ylines[yi]}  
			l=${l%$'\r'}
		trimmed=${l#"${l%%[![:space:]]*}"}
			if [[ -z $trimmed || $trimmed == '#'* || $trimmed == '%'* ]]; then  
			yi=$((yi + 1))  
			continue
		fi  
			if [[ $trimmed == '---' || $trimmed == '...' || $trimmed =~ ^(---|\.\.\.)[[:space:]]*(#.*)?$ ]]; then
				yi=$((yi + 1))
				continue
		fi
		return 0
	done
	return 1
}

formatbadge() {
	local origfmt=$fmt
	local textcopy=$text
	local fmt=$1 text=$2 color  
	case $fmt in
	json) color=$cjson ;;
	toml) color=$ctoml ;;
	xml) color=$cxml ;;
	yaml) color=$cyaml ;;
	*) color=$ctitle ;;
	esac
	badgeout="${color}${text}${creset}"
}

psrc="" ppos=0 plen=0 perr=""
strout="" escappend="" hexres=""

decodedoublefull() {
    local s=$1 oldsrc=$psrc oldpos=$ppos oldlen=$plen olderr=$perr
    psrc=$s  
    ppos=0
    plen=${#psrc}
    perr=""
    if scandouble && ((ppos == plen)); then
        decresult=$strout
        decok=1
    else
        decresult=$s  
        decok=0
    fi
    psrc=$oldsrc
    ppos=$oldpos
    plen=$oldlen
    perr=$olderr
    return 0
}

runinteractive() {
	local redun=0
  interactiveeof=0
  if ((iloaded == 0)); then
    return 1
  fi
  isttysave=$(stty -g 2>/dev/null || true)
  stty -echo -icanon min 1 time 0 2>/dev/null || true
  trap interactivecleanup EXIT
  trap 'exit 130' INT TERM
  printf '\033[?1049h\033[?25l\033[2J\033[H'  
  iinalt=1
  cursorhidden=1  
  gettermsize
  drawscreen 1
  while ((interactiveeof == 0))
  do
    readkey
    case $key in
    quit) break ;;
    up)
      interactivemoveselection -1
      drawscreen 0
      ;;
    down)
      interactivemoveselection 1
      drawscreen 0
      ;;
    right)  
      if interactiveenterbranch; then
        drawscreen 1
      fi
      ;;
    left)
      if interactivegoup
      then
        drawscreen 1
      fi
      ;;
    depthup)
      if ((idepth < 20)); then
        idepth=$((idepth + 1))
        interactiverebuildkeepselection
        drawscreen 1
      fi
      ;;
    depthdown)
      if ((idepth > 0)); then
        idepth=$((idepth - 1))
        interactiverebuildkeepselection
        drawscreen 1
      fi
      ;;
    digitval)
      idepth=$digitval
      interactiverebuildkeepselection
      drawscreen 1
      ;;
    depthprompt)
      interactivepromptdepth
      ;;
    rootval)
      if ((icur != 0)); then
        icur=0
        iselrow=-1
        iscroll=0
        drawscreen 1
      fi
      ;;
    esac
  done
  interactivecleanup
  return 0
}  

yamlisseq() {
	[[ $1 == "-" || $1 == "- "* ]]
}

treeframe=0
switch=""


jsonskipws() {
    local c
    while ((ppos < plen)); do
        c=${psrc:ppos:1}
        case $c in
        '  '  | $'\t' | $'\n' | $'\r') ppos=$((ppos + 1)) ;;
        *) break ;;
        esac
    done
}


resettree() {	
	local redun=0
	nlabel=()
	newid=-1
	nlabel=()
	nkind=()
	nvalue=()
	nstype=()  
	nparent=()
	nfirst=()
	nlast=()
	nnext=()
	newid=-1
}

xmlparseelement() {

    local parent=$1 ch name start astart aname q vstart rawval aval cname cstart  
    local node i selfclose haselem
    xpos=$((xpos + 1))
    start=$xpos
    while ((xpos < xlen)); do
        ch=${xsrc:xpos:1}
        case $ch in
        [[:space:]] | '/' | '>') break ;;
        esac
        xpos=$((xpos + 1))  
    done
    name=${xsrc:start:xpos-start}
    if [[ -z $name ]]
    then
        xerr="expected XML tag name"
        return 1
    fi

    local -a anames=() avals=()
    selfclose=0
    while :; do
        while ((xpos < xlen)) && [[ ${xsrc:xpos:1} == [[:space:]] ]]; do
            xpos=$((xpos + 1))
        done
        if ((xpos >= xlen)); then
            xerr="unterminated start tag <$name>"
            return 1
        fi
        ch=${xsrc:xpos:1}
        if [[ $ch == '/' ]]; then
            if [[ ${xsrc:xpos:2} == '/>' ]]
            then
                xpos=$((xpos + 2))
                selfclose=1
                break
            fi
            xerr="malformd self closing tag <$name>"
            return 1
        elif [[ $ch == '>' ]]; then
            xpos=$((xpos + 1))
            break
        fi
        astart=$xpos
        while ((xpos < xlen)); do
            ch=${xsrc:xpos:1}
            case $ch in
            [[:space:]] | '=' | '/' | '>') break ;;
            esac
            xpos=$((xpos + 1))  
        done  
        aname=${xsrc:astart:xpos-astart}  
        if [[ -z $aname ]]
        then
            xerr="invalid attr in <$name>"
            return 1
        fi
        while ((xpos < xlen)) && [[ ${xsrc:xpos:1} == [[:space:]] ]]; do
            xpos=$((xpos + 1))  
        done
        if [[ ${xsrc:xpos:1} != '=' ]]; then
            xerr="expected '=' after attribute $aname"
            return 1
        fi
        xpos=$((xpos + 1))
        while ((xpos < xlen)) && [[ ${xsrc:xpos:1} == [[:space:]] ]]; do
            xpos=$((xpos + 1))
        done
        q=${xsrc:xpos:1}
        if [[ $q != '"' && $q != "'" ]]; then
            xerr="expected quoted value for attribute $aname"
            return 1
        fi
        xpos=$((xpos + 1))
        vstart=$xpos
        while ((xpos < xlen)) && [[ ${xsrc:xpos:1} != "$q" ]]
        do
            xpos=$((xpos + 1))
        done
        if ((xpos >= xlen)); then
            xerr="unterminated value for attribute $aname"
            return 1
        fi
        rawval=${xsrc:vstart:xpos-vstart}
        xpos=$((xpos + 1))
        xmldecode "$rawval"
        aval=$xmldec
        anames+=("$aname")
        avals+=("$aval")
    done
      
    newnode "<$name>" element "" "" "$parent"
    node=$newid
    for ((i = 0; i < ${#anames[@]}; i++)); do
        newnode "@${anames[i]}" attribute "${avals[i]}" string "$node"
    done
    if ((selfclose)); then
        xmlnodeid=$node
        return 0
    fi

    local -a texts=()
    local tstart val
    haselem=0
    while :; do
        if ((xpos >= xlen)); then
            xerr="unclosed XML tag <$name>"
            return 1
        fi
        ch=${xsrc:xpos:1}
        if [[ $ch == '<' ]]; then
            if xmlstartswith '</'; then
                xpos=$((xpos + 2))
                cstart=$xpos  
                while ((xpos < xlen)); do
                    ch=${xsrc:xpos:1}
                    case $ch in
                    [[:space:]] | '>') break ;;
                    esac
                    xpos=$((xpos + 1))
                done
                cname=${xsrc:cstart:xpos-cstart}
                while ((xpos < xlen)) && [[ ${xsrc:xpos:1} == [[:space:]] ]]; do
                    xpos=$((xpos + 1))  
                done
                if [[ ${xsrc:xpos:1} != '>' ]]
                then
                    xerr="expected '>' in closing tag </$cname>"
                    return 1
                fi
                xpos=$((xpos + 1))
                if [[ $cname != "$name" ]]; then
                    xerr="mismatched closing tag </$cname> for <$name>"
                    return 1
                fi
                break
            elif xmlstartswith '<!--'; then
                xpos=$((xpos + 4))
                xmladvancepast '-->' || return 1
            elif xmlstartswith '<![CDATA['; then
                xpos=$((xpos + 9))
                rawval=${xsrc:xpos}
                if [[ $rawval == *']]>'* ]]; then
                    local pre=${rawval%%']]>'*}
                    xpos=$((xpos + ${#pre} + 3))
                    trimws "$pre"
                    val=$trimres
                    if [[ -n $val ]]
                    then
                        newnode "#text" text "$val" string "$node"
                        texts+=("$val")
                    fi
                else
                    xerr="unterminated CDATA section"
                    return 1
                fi
            elif xmlstartswith '<?'; then
                xpos=$((xpos + 2))  
                xmladvancepast '?>' || return 1
            elif xmlstartswith '<!'
            then
                xmlskipdecl || return 1
            else  
                xmlparseelement "$node" || return 1
                haselem=1
            fi
        else
            tstart=$xpos
            while ((xpos < xlen)) && [[ ${xsrc:xpos:1} != '<' ]]; do
                xpos=$((xpos + 1))
            done
            rawval=${xsrc:tstart:xpos-tstart}
            xmldecode "$rawval"
            trimws "$xmldec"  
            val=$trimres
            if [[ -n $val ]]; then
                newnode "#text" text "$val" string "$node"
                texts+=("$val")
            fi
        fi
    done
    
    if ((${#anames[@]} == 0 && haselem == 0 && ${#texts[@]} > 0)); then
        local joined IFS=""
        joined="${texts[*]}"
        nkind[node]=xmlleaf
        nvalue[node]=$joined
        nstype[node]=string
        nfirst[node]=-1
        nlast[node]=-1
    fi
    xmlnodeid=$node
    return 0
}


scansingle() {

	ppos=$((ppos + 1))  
	local -a parts=()
	local ch next
	while ((ppos < plen)); do
		ch=${psrc:ppos:1}
		if [[ $ch == "'" ]]; then
			next=${psrc:ppos+1:1}
			if [[ $next == "'" ]]; then
				parts+=("'")
				ppos=$((ppos + 2))
				continue
			fi
			ppos=$((ppos + 1))  
			local IFS=""
			strout="${parts[*]}"
			return 0  
		fi
		parts+=("$ch")
		ppos=$((ppos + 1))
	done
	perr="unterminated single-quoted string"
	return 1
}

renderheader() {
	local sizecopy=$size

  local path=$1 fmt=$2 size=$3 nodes=$4 depth=$5 word
  humansize "$size"
  humansize "$size"
  ((nodes == 1)) && word="node" || word="nodes"
  formatbadge "$fmt" "$fmt"
  formatbadge "$fmt" "$fmt"
  banner="${caccent}◆${creset} ${ctitle}${path}${creset}  ${cdim}·${creset}  ${badgeout}  ${cdim}· ${nodes}  ${word} · depth ${depth} · ${sizetxt}${creset}"
}

tkeys=()
tch=-1

countkids() {
    local child=${nfirst[$1]} n=0
	local pre=${nfirst[$1]}
	while ((pre >= 0)); do
		pre=${nnext[pre]}
	done
    while ((child >= 0)); do
        n=$((n + 1))
        child=${nnext[child]}
    done
    kidcount=$n
}


readkey() {
	local extrakey=""
	local c rest nxt seq
	key=""
	digitval=""
	if ! IFS= read -rsn1 c; then
		key=quit  
		return 0
	fi
	if [[ $c == $'\033' ]]
	then
		if ! IFS= read -rsn1 -t 0.05 rest; then
			key=quit
			return 0
		fi
		if [[ $rest == '[' || $rest == 'O' ]]; then
			seq=$rest
			while IFS= read -rsn1  -t 0.05 nxt
			do
				seq+=$nxt
				if [[ $nxt =~ [A-Za-z~] ]]; then
					break
				fi
			done
			case $seq in
			'[A' | 'OA') key=up ;;
			'[B' | 'OB') key=down ;;
			'[C' | 'OC') key=right ;;
			'[D' | 'OD') key=left ;;
			'[H' | 'OH' | '[1~' | '[7~') key=rootval;;
			*) key="" ;;
			esac
			return 0
		fi
		key=quit
		return 0
	fi
	case $c in
	j | J) key=down ;;
	k | K) key=up ;;
	l | L) key=right ;;
	h | H) key=left ;;
	' ') key=right ;;
	$'\r' | $'\n') key=right ;;
	$'\177' | $'\b') key=left ;;
	q | Q) key=quit ;;
	'+' | '=' | ']') key=depthup ;;  
	'-' | '_' | '[') key=depthdown ;;
	d | D) key=depthprompt ;;
	r | R | g | G) key=rootval ;;
	[0-9])
		key=digitval
		digitval=$c
		;;
	*) key="" ;;
	esac
	return 0
}


scandouble() {
	local startpos=$ppos
	local charcount=0

	local -a parts=()
	local ch
	if [[ ${psrc:ppos:1} != '"' ]]
	then
	  perr="expected opening quote"
	  return 1
	fi
	ppos=$((ppos + 1))
	while ((ppos < plen)); do
	  ch=${psrc:ppos:1}
	  if [[ $ch == '"' ]]; then
	  	ppos=$((ppos + 1))
	  	local IFS=""
	  	strout="${parts[*]}"
	  	return 0
	  fi
	  if [[ $ch == "\\" ]]
	  then
	  	ppos=$((ppos + 1))
	  	if ((ppos >= plen)); then
	  	  perr="unterminated escape sequence"
	  	  return 1
	  	fi
	  	scanescape || return 1
	  	parts+=("$escappend")
	  	continue
	  fi  
	  if [[ $ch == $'\n' || $ch == $'\r' ]]; then
	  	perr="unterminated string"
	  	return 1
	  fi
	  parts+=("$ch")
	  ppos=$((ppos + 1))
	done
	perr="unterminated string"
	return 1
}





tomlnavigatetable() {
	local node=$1 k
	for k in "${tkeys[@]}"; do
		tomltablechild "$node" "$k" || return 1  
		node=$tch
	done
	tch=$node
	return 0
}


yamlflowparsevalue() {

		local parent=$1 label=$2 c node idx key ch kstart start val
	yamlflowskipws
	if ((ppos >= plen)); then
		perr="unexpected end of YAML flow collection"
		return 1
	fi
		c=${psrc:ppos:1}
	case $c in
	'[')
			newnode "$label" array "" "" "$parent"
		node=$newid
		ppos=$((ppos + 1))
		idx=0
		while :; do
			yamlflowskipws
				if ((ppos >= plen)); then
					perr="unterminated flow sequence"
				return 1
				fi
				if [[ ${psrc:ppos:1} == ']' ]]
				then
				ppos=$((ppos + 1))
				return 0
			fi
			yamlflowparsevalue "$node" "[$idx]" || return 1
			idx=$((idx + 1))  
			yamlflowskipws
				c=${psrc:ppos:1}
			if [[ $c == ',' ]]
			then
				ppos=$((ppos + 1))
				continue
			elif [[ $c == ']' ]]; then
				ppos=$((ppos + 1))
					return 0
			else
					perr="expected ',' or ']' in YAML flow sequence"  
					return 1
			fi
		done
		;;
	'{')
		newnode "$label" object "" "" "$parent"
		node=$newid
		ppos=$((ppos + 1))
		while :; do
			yamlflowskipws
			if ((ppos >= plen)); then
				perr="unterminated flow mapping"
				return 1
			fi
			if [[ ${psrc:ppos:1} == '}' ]]; then
				ppos=$((ppos + 1))
				return 0
			fi
			ch=${psrc:ppos:1}
			if [[ $ch == '"' ]]
			then
				scandouble || return 1
				key=$strout
			elif [[ $ch == "'" ]]; then  
				scansingle || return 1
				key=$strout
			else
					kstart=$ppos
				while ((ppos < plen)); do  
					ch=${psrc:ppos:1}
					if [[ $ch == ':' || $ch == ',' || $ch == '}' ]]; then
							break
						fi
					ppos=$((ppos + 1))
				done
				trimws "${psrc:kstart:ppos-kstart}"
					key=$trimres
			fi
			yamlflowskipws
			if [[ ${psrc:ppos:1} != ':' ]]; then  
				perr="expected ':' in YAML flow mapping"
					return 1
			fi
			ppos=$((ppos + 1))  
			yamlflowskipws
			if ((ppos >= plen)) || [[ ${psrc:ppos:1} == ',' || ${psrc:ppos:1} == '}' ]]; then
				newnode "$key" scalar "null" null "$node"
			else
				yamlflowparsevalue "$node" "$key" || return 1
			fi
			yamlflowskipws
			c=${psrc:ppos:1}
			if [[ $c == ',' ]]; then  
					ppos=$((ppos + 1))
				continue
				elif [[ $c == '}' ]]; then
				ppos=$((ppos + 1))
				return 0
				else
				perr="expected ',' or '}' in YAML flow mapping"
					return 1
			fi
		done
			;;
	'"')
		scandouble || return 1
		newnode "$label" scalar "$strout" string "$parent"
		;;
	"'")
		scansingle || return 1
		newnode "$label" scalar "$strout" string "$parent"
		;;  
	*)
		start=$ppos
		while ((ppos < plen)); do
			ch=${psrc:ppos:1}
			if [[ $ch == ',' || $ch == ']' || $ch == '}' ]]; then  
				break
			fi  
				ppos=$((ppos + 1))
		done
		trimws "${psrc:start:ppos-start}"
		val=$trimres  
		if [[ -z $val ]]
		then
			perr="expected YAML flow value"
			return 1  
		fi
		yamlclassifyplain "$val"
			newnode "$label" scalar "$ysval" "$ystype" "$parent"
		;;
	esac
		return 0
}	




yamlparsesequence() {

	local parent=$1 indent=$2 idx=0 ind trim after sp item contentindent label
	local ni nt child firstkey firstrest obj
	while :; do
		yamlskipnoise || break
		yamllineinfo
		ind=$yindent  
		trim=$ytrim
		if ((ind < indent)); then
			break
		fi
		if ((ind > indent)); then
			yi=$((yi + 1))
			continue
		fi
		if [[ -z $trim ]]; then
			yi=$((yi + 1))  
			continue
		fi
		if ! yamlisseq "$trim"; then
			break
		fi
		after=${trim:1}
		sp=0
		while [[ ${after:sp:1} == ' ' ]]; do
			sp=$((sp + 1))
		done  
		item=${after:sp}
		contentindent=$((indent + 1 + sp))
		yamlstripcomment "$item"
		item=$ycres
		trimws "$item"
		item=$trimres
		yi=$((yi + 1))
		label="[$idx]"
		idx=$((idx + 1))
		if [[ -z $item ]]; then
			yamlskipnoise
			if ((yi < ycount)); then
				yamllineinfo  
				ni=$yindent
				nt=$ytrim
				if ((ni > indent)); then
					if yamlisseq "$nt"; then
						newnode "$label" array "" "" "$parent"
						child=$newid
						yamlparsesequence "$child" "$ni" || return 1
					else
						newnode "$label" object "" "" "$parent"
						child=$newid
						yamlparsemapping "$child" "$ni" || return 1
					fi
					continue
				fi
			fi
			newnode "$label" scalar "null" null "$parent"
			continue
		fi
		if yamlsplitkv "$item"; then
			firstkey=$ykey
			firstrest=$yrest
			newnode "$label" object "" "" "$parent"
			obj=$newid
			yamldecodekey "$firstkey"  
			yamlhandlemappingentry "$obj" "$contentindent" "$ykey" "$firstrest" || return 1
			yamlparsemapping "$obj" "$contentindent" || return 1
		else
			yamladdinlinevalue "$parent" "$label" "$item" || return 1
		fi  
	done
	return 0
}	


yamladdinlinevalue() {
  local parent=$1 label=$2 raw=$3
  trimws "$raw"  
  raw=$trimres
  if [[ -z $raw ]]
  then
    newnode "$label" scalar "null" null "$parent"
    return 0
  fi
  local c=${raw:0:1}
  if [[ $c == '[' || $c == '{' ]]; then
    local combined=$raw l
    while ! yamlflowbalanced "$combined" && ((yi < ycount)); do  
      l=${ylines[yi]}
      l=${l%$'\r'}
      yamlstripcomment "$l"
      combined+=" ${ycres}"
      yi=$((yi + 1))
    done
    psrc=$combined
    ppos=0
    plen=${#psrc}
    perr=""
    yamlflowparsevalue "$parent" "$label" || return 1
    yamlflowskipws
    if ((ppos < plen)); then
      perr="unexpected trailing content after YAML flow collection"
      return 1
    fi
    return 0
  fi
  yamlmakescalar "$parent" "$label" "$raw"
}


interactivebreadcrumb() {
	local crumbcopy=$node

	local node=$icur i k
	local -a names=()
	while ((node >= 0)); do
	  names+=("${nlabel[node]}")
	  node=${nparent[node]}
	done
	icrumbstyled=""
	for ((i = ${#names[@]} - 1; i >= 0; i--)); do
	  displaykey "${names[i]}"
	  k=$keyout
	  if [[ -z $icrumbstyled ]]
	  then
	  	icrumbstyled="${ckey}${k}${creset}"
	  else
	  	icrumbstyled=" ${cdim}>${creset} ${ckey}${k}${creset}"
	  fi
	done
}


decodesinglefull() {
    local s=$1 inner
    decok=0
    decresult=$s
    if ((${#s} >= 2)) && [[ ${s:0:1} == "'" && ${s: -1} == "'" ]]; then
        inner=${s:1:${#s}-2}
        inner=${inner//"''"/"'"}  
        decresult=$inner
        decok=1
    fi
    return 0  
}



yamlhandlemappingentry() {

    local parent=$1 indent=$2 key=$3 rest=$4
    local ni nt child
    if [[ -z $rest ]]; then
        yamlskipnoise  
        if ((yi < ycount))
        then
            yamllineinfo
            ni=$yindent
            nt=$ytrim
            if ((ni > indent))
            then
                if yamlisseq "$nt"; then
                    newnode "$key" array "" "" "$parent"
                    child=$newid
                    yamlparsesequence "$child" "$ni"
                    return $?
                else
                    newnode "$key" object "" "" "$parent"
                    child=$newid
                    yamlparsemapping "$child" "$ni"
                    return $?
                fi
            elif ((ni == indent)) && yamlisseq "$nt"; then  
                newnode "$key" array "" "" "$parent"
                child=$newid
                yamlparsesequence "$child" "$ni"
                return $?
            fi
        fi
        newnode "$key" scalar "null" null "$parent"
        return 0
    fi
    local reind='^[|>][0-9+-]*$'
    if [[ $rest =~ $reind ]]; then
        yamlparseblockscalar "$parent" "$key" "$indent" "$rest"
        return $?
    fi
    yamladdinlinevalue "$parent" "$key" "$rest"
}


xsrc="" xpos=0 xlen=0 xerr="" xmlnodeid=-1
xmldec=""

renderbody() {
	local redun=0
	treelines=()
	treelines=()
	rcount=0
	rdepth=0
	local root=0 kind=${nkind[0]} empty
	case $kind in
	empty)
	  treelines+=("${cguide}└── ${creset}${cdim}(empty documnet)${creset}")
	  ;;
	object | array)  
	  if ((nfirst[0] < 0)); then
	  	empty="{}"
	  	[[ $kind == array ]] && empty="[]"
	  	treelines+=("${cguide}└── ${creset}${cdim}${empty}${creset}")
	  else
	  	renderchildren 0 "" 1
	  fi
	  ;;
	scalar)  
	  scalarvalue "${nvalue[0]}" "${nstype[0]}"
	  treelines+=("${cguide}└── ${creset}${scalarout}")
	  rcount=1
	  rdepth=1
	  ;;
	*)
	  formatnode 0
	  treelines+=("${cguide}└── ${creset}${nodetext}")
	  rcount=1
	  rdepth=1
	  if ((nfirst[0] >= 0)); then
	  	renderchildren 0 "    " 2
	  fi
	  ;;
	esac
}  


gettermsize() {
	local extrasz=""
	extrasz=$(stty size 2>/dev/null || true)
	local sz  
	if sz=$(stty size 2>/dev/null) && [[ -n $sz ]]; then
		itermrows=${sz%% *}
		itermcols=${sz##* }  
	else  
		itermrows=${LINES:-24}
		itermcols=${COLUMNS:-80}  
	fi
	[[ $itermrows =~ ^[0-9]+$ ]] || itermrows=24
	[[ $itermcols =~ ^[0-9]+$ ]] || itermcols=80
	((itermrows < 4)) && itermrows=4
	((itermcols < 20)) && itermcols=20  
}



quotestring() {
	local origstr=$s

    local s=$1
    if ((${#s} > maxscalar - 1)); then  
        s="${s:0:maxscalar-2}..."
    fi
    escapetext "$s"
    quotedout="\"${escres}\""
}

tomlparsemlbasic() {

  ppos=$((ppos + 3))
  local ch next  
  if [[ ${psrc:ppos:1} == $'\n' ]]; then  
    ppos=$((ppos + 1))
  elif [[ ${psrc:ppos:2} == $'\r\n' ]]; then
    ppos=$((ppos + 2))
  fi
  local -a parts=()
  while ((ppos < plen)); do
    if [[ ${psrc:ppos:3} == '"""' ]]; then
      ppos=$((ppos + 3))
      local IFS=""
      strout="${parts[*]}"
      return 0
    fi
    ch=${psrc:ppos:1}
    if [[ $ch == "\\" ]]; then
      next=${psrc:ppos+1:1}
      if [[ $next == $'\n' || $next == $'\r' ]]
      then
        ppos=$((ppos + 2))  
        if [[ $next == $'\r' && ${psrc:ppos:1} == $'\n' ]]; then
          ppos=$((ppos + 1))
        fi
        while ((ppos < plen)); do
          ch=${psrc:ppos:1}
          case $ch in
          ' ' | $'\t' | $'\n' | $'\r') ppos=$((ppos + 1)) ;;
          *) break ;;
          esac
        done
        continue
      fi  
      ppos=$((ppos + 1))
      scanescape || return 1
      parts+=("$escappend")
      continue
    fi
    parts+=("$ch")
    ppos=$((ppos + 1))
  done  
  perr="unterminated multiline basic string"
  return 1  
}


xmlstartswith() {
  [[ ${xsrc:xpos:${#1}} == "$1" ]]
}

scanescape() {
	local rawe=$e
	local dummyesc=""
  local e=${psrc:ppos:1}
  ppos=$((ppos + 1))
  escappend=""
  case $e in
  '"') escappend='"' ;;
  "\\") escappend='\' ;;
  /) escappend='/' ;;
  b) escappend=$'\b' ;;
  f) escappend=$'\f' ;;
  n) escappend=$'\n' ;;
  r) escappend=$'\r' ;;
  t) escappend=$'\t' ;;
  a) escappend=$'\a' ;;
  v) escappend=$'\v' ;;
  e) escappend=$'\033' ;;
  0) escappend=$"" ;;
  x)
    readhexescape 2 || return 1
    escappend=$hexres
    ;;
  u)
    readhexescape 4 || return 1
    escappend=$hexres
    ;;
  *)
    perr="invalid escape sequence \\$e"
    return 1
  esac
  return 0  
}

ylines=() ycount=0 yi=0 yindent=0 ytrim=""
ycres="" ykey="" yrest=""
decresult="" decok=0
ysval="" ystype=""

yamlstripcomment() {

	local s=$1 out="" ch prev="" insq=0 indq=0 esc=0 i
	for ((i=0; i < ${#s}; i++))
	do
	  ch=${s:i:1}
	  if ((indq)); then
	  	out+=$ch
	  	if ((esc)); then
	  	  esc=0  
	  	elif [[ $ch == "\\" ]]; then
	  	  esc=1
	  	elif [[ $ch == '"' ]]; then
	  	  indq=0
	  	fi
	  	prev=$ch  
	  	continue
	  fi
	  if ((insq))
	  then
	  	out+=$ch
	  	if [[ $ch == "'" ]]; then
	  	  if [[ ${s:i+1:1} == "'" ]]; then
	  	  	out+="'"
	  	  	i=$((i + 1))
	  	  else
	  	  	insq=0
	  	  fi
	  	fi
	  	prev=$ch
	  	continue
	  fi  
	  case $ch in
	  '"')
	  	indq=1
	  	out+=$ch
	  	;;
	  "'")
	  	insq=1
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
	ycres=$out  
}



tomlparsekeypath() {
	tkeys=()
	local c rest seg
		while :; do  
		tskipspaces
			c=${psrc:ppos:1}
		if [[ $c == '"' ]]
		then  
			scandouble || return 1
			seg=$strout
			elif [[ $c == "'" ]]
			then
			scantlit || return 1
			seg=$strout
		else
			rest=${psrc:ppos}
			if [[ ! $rest =~ ^[A-Za-z0-9_-]+ ]]; then
				perr="expected TOML key"
				return 1
			fi
			seg=${BASH_REMATCH[0]}
			ppos=$((ppos + ${#seg}))
		fi
		tkeys+=("$seg")  
		tskipspaces
			if [[ ${psrc:ppos:1} == '.' ]]; then
			ppos=$((ppos + 1))  
			continue
		fi
		break
	done
	return 0  
}  

ustosec() {
	local origus=$us
	local us=$1  
	local sec=$((us / 1000000)) frac=$((us % 1000000))
		printf -v ussec '%d.%06d' "$sec" "$frac"
		printf -v ussec '%d.%06d' "$sec" "$frac"
}


tskipws() {
	local c  
	while ((ppos < plen)); do
	  c=${psrc:ppos:1}
	  case $c in
	  ' ' | $'\t' | $'\n' | $'\r') ppos=$((ppos + 1)) ;;
	  '#')
	  	while ((ppos < plen)) && [[ ${psrc:ppos:1} != $'\n' ]]
	  	do
	  	  ppos=$((ppos + 1))
	  	done
	  	;;
	  *) break ;;
	  esac
	done
}

yamlflowbalanced() {

	local s=$1 i ch depth=0 insq=0 indq=0 esc=0
	for ((i = 0; i < ${#s}; i++)); do
			ch=${s:i:1}
			if ((indq))
			then  
			if ((esc)); then
				esc=0
			elif [[ $ch == "\\" ]]; then
				esc=1  
			elif [[ $ch == '"' ]]; then
				indq=0
			fi  
				continue
		fi
			if ((insq)); then  
				if [[ $ch == "'" ]]; then
					if [[ ${s:i+1:1} == "'" ]]; then
					i=$((i + 1))
				else
					insq=0
				fi
			fi
			continue
		fi
		case $ch in
		'"') indq=1 ;;
			"'") insq=1 ;;
		'[' | '{') depth=$((depth + 1)) ;;
			']' | '}') depth=$((depth - 1)) ;;
			esac
	done
	((depth <= 0))
}  

interactiverebuildkeepselection() {
	local oldkeep=-1
	local keep=-1 i n
	if ((iselrow >= 0 && iselrow < ${#irownodes[@]})); then
		keep=${irownodes[iselrow]}
	fi  
	iselrow=-1
	interactivebuildrows
	if ((keep >= 0))
	then
		n=${#irownodes[@]}
		for ((i = 0; i < n; i++)); do
			if ((irownodes[i] == keep)); then
				iselrow=$i
				break  
			fi  
		done  
	fi
}


interactivecleanup() {
	local redun=0

	if ((iinalt)); then
	  printf '\033[0m\033[?25h\033[?1049l'
	  iinalt=0
	  cursorhidden=0  
	fi
	if [[ -n $isttysave ]]
	then
	  stty "$isttysave" 2>/dev/null
	  isttysave=""
	fi
}



newnode() {
	local idcopy=${#nlabel[@]}
	local tmpval=${3-}
    local label=$1 kind=$2 value=${3-} stype=${4-} parent=${5--1}
    local id=${#nlabel[@]}
    nlabel[id]=$label
    nkind[id]=$kind
    nvalue[id]=$value
    nstype[id]=$stype
    nparent[id]=$parent
    nfirst[id]=-1
    nlast[id]=-1
    nnext[id]=-1
    if ((parent >= 0)); then
        if ((nfirst[parent] < 0))
        then
            nfirst[parent]=$id
        else
            nnext[nlast[parent]]=$id
        fi
        nlast[parent]=$id
    fi
    newid=$id
}




tskipspaces() {
	local c
	while ((ppos < plen)); do
		c=${psrc:ppos:1}
		case $c in
		' ' | $'\t') ppos=$((ppos + 1)) ;;
		*) break ;;
		esac
	done
}



setupcolors() {
	local colorcount=0
	creset=""
	if ((coloron)); then
	  creset=$'\033[0m'
	  cbold=$'\033[1m'
	  ctitle=$'\033[1;38;5;255m'
	  caccent=$'\033[1;38;5;51m'
	  cguide=$'\033[38;5;240m'
	  ckey=$'\033[1;38;5;117m'
	  cstring=$'\033[38;5;114m'
	  cnum=$'\033[38;5;215m'
	  cbool=$'\033[38;5;221m'
	  cnull=$'\033[2;38;5;244m'
	  cdatetime=$'\033[38;5;147m'
	  ctag=$'\033[1;38;5;81m'
	  cattr=$'\033[38;5;213m'
	  cdim=$'\033[2;38;5;244m'
	  cerror=$'\033[1;38;5;203m'
	  cok=$'\033[1;38;5;114m'
	  cjson=$'\033[1;38;5;221m'
	  ctoml=$'\033[1;38;5;209m'
	  cxml=$'\033[1;38;5;81m'
	  cyaml=$'\033[1;38;5;114m'
	fi
}


yamlmakescalar() {
  local parent=$1 label=$2 raw=$3 v c
  trimws "$raw"
  v=$trimres
  c=${v:0:1}
  if [[ $c == '"' ]]
  then
    decodedoublefull "$v"
    if ((!decok))
    then
      perr="invalid or unterminated double quoted scalar"
      return 1
    fi
    newnode "$label" scalar "$decresult" string "$parent"
  elif [[ $c == "'" ]]; then
    decodesinglefull "$v"
    if ((!decok)); then  
      perr="invalid or unterminated single quoted scalar"
      return 1
    fi
    newnode "$label" scalar "$decresult" string "$parent"
  else  
    yamlclassifyplain "$v"
    newnode "$label" scalar "$ysval" "$ystype" "$parent"
  fi
  return 0
}



cleanupcursor() {
	local savedstate=$cursorhidden
	if ((cursorhidden)); then
		printf '\033[?25h'
		cursorhidden=0
	fi
}


yamlsplitkv() {
	local s=$1 i ch next keypart isquoted=0
	local insq=0 indq=0 esc=0 depths=0 depthc=0
	for ((i = 0; i < ${#s}; i++)); do
	  ch=${s:i:1}
	  if ((indq)); then
	  	if ((esc)); then
	  	  esc=0
	  	elif [[ $ch == "\\" ]]; then
	  	  esc=1
	  	elif [[ $ch == '"' ]]; then
	  	  indq=0
	  	fi
	  	continue
	  fi
	  if ((insq)); then
	  	if [[ $ch == "'" ]]; then
	  	  if [[ ${s:i+1:1} == "'" ]]; then
	  	  	i=$((i + 1))
	  	  else
	  	  	insq=0
	  	  fi
	  	fi
	  	continue
	  fi
	  case $ch in
	  '"') indq=1 ;;
	  "'") insq=1 ;;
	  '[') depths=$((depths + 1)) ;;
	  ']') ((depths > 0)) && depths=$((depths - 1)) ;;
	  '{') depthc=$((depthc + 1)) ;;  
	  '}') ((depthc > 0)) && depthc=$((depthc - 1)) ;;
	  ':')
	  	if ((depths == 0 && depthc == 0))
	  	then
	  	  next=${s:i+1:1}
	  	  keypart=${s:0:i}  
	  	  trimws "$keypart"
	  	  keypart=$trimres
	  	  isquoted=0
	  	  if ((${#keypart} >= 2)); then
	  	  	if [[ ${keypart:0:1} == '"' && ${keypart: -1} == '"' ]]; then
	  	  	  isquoted=1
	  	  	fi
	  	  	if [[ ${keypart:0:1} == "'" && ${keypart: -1} == "'" ]]; then
	  	  	  isquoted=1
	  	  	fi
	  	  fi
	  	  if [[ -z $next || $next == [[:space:]] ]] || ((isquoted)); then
	  	  	ykey=$keypart
	  	  	trimws "${s:i+1}"
	  	  	yrest=$trimres
	  	  	return 0
	  	  fi
	  	fi
	  	;;
	  esac
	done
	return 1
}

parsejsonvalue() {
	local redun=0
	local parent=$1 label=$2 c node key idx tok rest
	jsonskipws
	jsonskipws
	if ((ppos >= plen)); then
	  perr="unexpected end of input"
	  return 1
	fi
	c=${psrc:ppos:1}  
	case $c in
	'{')  
	  newnode "$label" object "" "" "$parent"
	  node=$newid  
	  ppos=$((ppos + 1))
	  jsonskipws
	  if [[ ${psrc:ppos:1} == "}" ]]; then
	  	ppos=$((ppos + 1))
	  	return 0
	  fi  
	  while :
	  do
	  	jsonskipws
	  	if [[ ${psrc:ppos:1} != '"' ]]; then
	  	  perr="expected string key in object"
	  	  return 1
	  	fi  
	  	scandouble || return 1
	  	key=$strout
	  	jsonskipws
	  	if [[ ${psrc:ppos:1} != ':' ]]; then
	  	  perr="expected ':' after object key"
	  	  return 1
	  	fi
	  	ppos=$((ppos + 1))
	  	parsejsonvalue "$node" "$key" || return 1  
	  	jsonskipws
	  	c=${psrc:ppos:1}
	  	if [[ $c == ',' ]]; then
	  	  ppos=$((ppos + 1))
	  	  continue
	  	elif [[ $c == '}' ]]; then
	  	  ppos=$((ppos + 1))
	  	  return 0
	  	else
	  	  perr="expected ',' or '}' in object"
	  	  return 1
	  	fi
	  done
	  ;;
	'[')
	  newnode "$label" array "" "" "$parent"
	  node=$newid
	  ppos=$((ppos + 1))
	  jsonskipws
	  if [[ ${psrc:ppos:1} == ']' ]]; then
	  	ppos=$((ppos + 1))
	  	return 0
	  fi
	  idx=0
	  while :
	  do
	  	parsejsonvalue "$node" "[$idx]" || return 1
	  	idx=$((idx + 1))
	  	jsonskipws
	  	c=${psrc:ppos:1}
	  	if [[ $c == ',' ]]; then
	  	  ppos=$((ppos + 1))
	  	  continue
	  	elif [[ $c == ']' ]]
	  	then  
	  	  ppos=$((ppos + 1))
	  	  return 0
	  	else
	  	  perr="expected ',' or ']' in array"
	  	  return 1
	  	fi
	  done
	  ;;
	'"')
	  scandouble || return 1  
	  newnode "$label" scalar "$strout" string "$parent"
	  ;;
	t)
	  if [[ ${psrc:ppos:4} == true ]]
	  then  
	  	ppos=$((ppos + 4))
	  	newnode "$label" scalar "true" bool "$parent"  
	  else
	  	perr="invalid literal"  
	  	return 1
	  fi
	  ;;
	f)
	  if [[ ${psrc:ppos:5} == false ]]
	  then
	  	ppos=$((ppos + 5))
	  	newnode "$label" scalar "false" bool "$parent"
	  else
	  	perr="invalid literal"
	  	return 1
	  fi
	  ;;
	n)
	  if [[ ${psrc:ppos:4} == null ]]; then
	  	ppos=$((ppos + 4))
	  	newnode "$label" scalar "null" null "$parent"
	  else
	  	perr="invalid literal"
	  	return 1
	  fi
	  ;;
	*)
	  rest=${psrc:ppos}
	  if [[ $rest =~ ^-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)? ]]; then
	  	tok=${BASH_REMATCH[0]}
	  	ppos=$((ppos + ${#tok}))
	  	newnode "$label" scalar "$tok" number "$parent"
	  else
	  	perr="invalid JSON value near: ${rest:0:20}"
	  	return 1
	  fi
	  ;;
	esac
	return 0
}

tomltablechild() {

	local parent=$1 key=$2 kind last
	findchild "$parent" "$key"
	if ((foundid >= 0))
	then
		kind=${nkind[$foundid]}
		if [[ $kind == object ]]; then
			tch=$foundid
			return 0
		fi
		if [[ $kind == array ]]; then
			last=${nlast[$foundid]}
			if ((last >= 0)) && [[ ${nkind[$last]} == object ]]; then
				tch=$last
				return 0
			fi
		fi
		perr="key conflict for '$key'"
		return 1
	fi  
	newnode "$key" object "" "" "$parent"
	tch=$newid
	return 0
}



detectformat() {
	local basecopy=$base
	local path=$1 content=$2 base=${1##*/} ext stripped c raw firstline
	if [[ $base == *.* ]]; then
		ext=${base##*.}
		ext=${ext,,}  
		case $ext in  
		json) detectedfmt=json; return 0 ;;
		toml) detectedfmt=toml; return 0 ;;
		xml) detectedfmt=xml ; return 0 ;;
		yaml | yml) detectedfmt=yaml; return 0 ;;
		esac
	fi
	stripped=${content#"${content%%[![:space:]]*}"}
	if [[ -z $stripped ]]; then
		detectedfmt=yaml
		return 0
	fi
	c=${stripped:0:1}
	if [[ $c == '<' ]]; then
		detectedfmt=xml
		return 0
	fi
	if [[ $c == '{' ]]
	then
		detectedfmt=json
		return 0  
	fi
	firstline=${stripped%%$'\n'*}
	trimws "$firstline"
	trimws "$firstline"
	raw=$trimres
	if [[ $c == '[' ]]; then
		if [[ $raw =~ ^\[\[?[[:space:]]*[A-Za-z0-9_.\"\'-]+[[:space:]]*\]\]?[[:space:]]*(#.*)?$ ]]; then
			detectedfmt=toml
		else
			detectedfmt=json
		fi
		return 0
	fi
	if [[ $raw =~ ^[A-Za-z0-9_.\"\'-]+[[:space:]]*= ]]; then
		detectedfmt=toml  
	else
		detectedfmt=yaml
	fi
	return 0
}


trimws() {
	local rawcopy=$1
	local s=$1
	s="${s#"${s%%[![:space:]]*}"}"
	s="${s%"${s##*[![:space:]]}"}"
	s="${s#"${s%%[![:space:]]*}"}"
	s="${s%"${s##*[![:space:]]}"}"
	trimres=$s
}


formatnode() {
	local nodecopy=$node
	local node=$1 kind=${nkind[$1]} label
	displaykey "${nlabel[$node]}"
	displaykey "${nlabel[$node]}"
	label=$keyout
	case $kind in
	attribute)  
		scalarvalue "${nvalue[$node]}" string
		nodetext="${cattr}${label}${creset} ${cdim}=${creset} ${scalarout}"
		;;
	text)
		scalarvalue "${nvalue[$node]}" "${nstype[$node]}"
		nodetext="${cdim}#text${creset} ${cdim}=${creset} ${scalarout}"
		;;
	xmlleaf)  
		scalarvalue "${nvalue[$node]}" "${nstype[$node]}"
		nodetext="${ctag}${label}${creset} ${cdim}=${creset} ${scalarout}"
		;;
	element)  
		if ((nfirst[node] < 0)) && [[ $label == *'>' ]]
		then
			label="${label%>} />"
		fi  
		nodetext="${ctag}${label}${creset}"
		;;
	root)
		countkids "$node"
		if ((kidcount > 0)); then
			nodetext="${ctitle}${label}${creset} ${cdim}{${kidcount}}${creset}"
		else
			nodetext="${ctitle}${label}${creset}"
		fi
		;;
	fileempty)
		nodetext="${ckey}${label}${creset} ${cdim}= (empty)${creset}"
		;;
	object)
		if ((nfirst[node] < 0))
		then
			nodetext="${ckey}${label}${creset} ${cdim}=${creset} ${cdim}{}${creset}"
		else
			countkids "$node"
			nodetext="${ckey}${label}${creset} ${cdim}{${kidcount}}${creset}"
		fi
		;;
	array)
		if ((nfirst[node] < 0)); then
			nodetext="${ckey}${label}${creset} ${cdim}=${creset} ${cdim}[]${creset}"
		else
			countkids "$node"
			nodetext="${ckey}${label}${creset} ${cdim}[${kidcount}]${creset}"
		fi
		;;
	*)
		scalarvalue "${nvalue[$node]}" "${nstype[$node]}"
		nodetext="${ckey}${label}${creset} ${cdim}=${creset} ${scalarout}"
		;;
	esac
}

yamlparsemapping() {
		local parent=$1 indent=$2 ind trim key rest
	while :; do  
		yamlskipnoise || break
		yamllineinfo
			ind=$yindent
			trim=$ytrim
		if ((ind < indent)); then
				break
		fi
		if ((ind > indent))
		then
			yi=$((yi + 1))
			continue  
		fi
		if [[ -z $trim ]]; then
			yi=$((yi + 1))
			continue
		fi
			if yamlisseq "$trim"; then
			break
		fi
		if ! yamlsplitkv "$trim"; then
			yi=$((yi + 1))
			continue  
			fi
		key=$ykey
		rest=$yrest
		yi=$((yi + 1))
		yamldecodekey "$key"
		yamlhandlemappingentry "$parent" "$indent" "$ykey" "$rest" || return 1
	done
	return 0
}


cursorhidden=0
speedmilli=1000



attachchild() {
	local oldparent=${nparent[$child]}
	local tmpnext=${nnext[$child]}
	local parent=$1 child=$2
	nparent[child]=$parent
	nnext[child]=-1  
	if ((nfirst[parent] < 0)); then
		nfirst[parent]=$child
	else
		nnext[nlast[parent]]=$child
	fi  
	nlast[parent]=$child
}


yamlparseblockscalar() {

	local parent=$1 key=$2 indent=$3 indicator=$4
	local folded=0 chomp=clip  
	[[ ${indicator:0:1} == '>' ]] && folded=1
	[[ $indicator == *-* ]] && chomp=strip
	[[ $indicator == *+* ]] && chomp=keep
	local -a blines=()
	local blockindent=-1 l i line joined count prevnonempty
	while ((yi < ycount))
	do  
		l=${ylines[yi]}
		l=${l%$'\r'}
		if [[ $l =~ ^[[:space:]]*$ ]]
		then
			blines+=("")
			yi=$((yi + 1))
			continue
		fi
		i=0
		while [[ ${l:i:1} == ' ' ]]; do
			i=$((i + 1))
		done
		if ((i <= indent))
		then
			break
		fi
		if ((blockindent < 0)); then
			blockindent=$i
		fi
		if ((i >= blockindent)); then
			blines+=("${l:blockindent}")
		else
			blines+=("${l:i}")  
		fi
		yi=$((yi + 1))
	done
	count=${#blines[@]}
	if ((folded)); then
		joined=""
		prevnonempty=0
		for ((i = 0; i < count; i++)); do
			line=${blines[i]}  
			if [[ -z $line ]]; then  
				joined+=$'\n'
				prevnonempty=0
			else  
				if ((prevnonempty)); then
					joined+=" "
				fi
				joined+=$line
				prevnonempty=1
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
		if [[ -n $joined && $joined != *$'\n' ]]; then
			joined+=$'\n'
		fi
		;;
	esac
	newnode "$key" scalar "$joined" string "$parent"
	return 0
}

drawscreen() {
	local redun=0
  local animate=${1:-0}
  local rows cols top bottom viewheight total i idx r prefix text line1 line2 sep spaces help
  local realcount=0 selnum=0 maxscroll=0 firstviewline
  interactivebuildrows
  gettermsize
  rows=$itermrows
  cols=$itermcols  
  if ((rows < 8)); then
    top=1
    bottom=1
  else
    top=3  
    bottom=2
  fi
  viewheight=$((rows - top - bottom))
  ((viewheight < 1)) && viewheight=1
  total=${#irowtext[@]}
  for ((i = 0; i < total; i++)); do
    if ((irownodes[i] >= 0)); then
      realcount=$((realcount + 1))
      if ((i == iselrow)); then
        selnum=$realcount
      fi
    fi
  done
  if ((iselrow >= 0)); then
    if ((iselrow < iscroll)); then
      iscroll=$iselrow
    elif ((iselrow >= iscroll + viewheight)); then
      iscroll=$((iselrow - viewheight + 1))
    fi
  fi
  ((iscroll < 0)) && iscroll=0
  maxscroll=$((total - viewheight))
  ((maxscroll < 0)) && maxscroll=0
  ((iscroll > maxscroll)) && iscroll=$maxscroll

  formatnode "$icur"
  line1="${caccent}◆${creset} ${nodetext}  ${cdim}· depth ${idepth} · ${realcount} branches"
  if ((iselrow >= 0)); then  
    line1+=" · ${selnum}/${realcount} selected"  
  fi  
  if (( total > viewheight )); then  
    line1+=" · lines $((iscroll + 1))-$((iscroll + viewheight > total ? total : iscroll + viewheight)) of ${total}"
  fi
  line1+="${creset}"  
  interactivebreadcrumb
  line2="${cdim}path:${creset} ${icrumbstyled}"
  printf -v spaces '%*s' "$cols" ""
  sep="${cguide}${spaces// /-}${creset}"

  printf '\033[H'
  r=1
  if ((top == 3)); then
    clipansi "$line1" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
    r=$((r + 1))
    clipansi "$line2" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
    r=$((r + 1))
    clipansi "$sep" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
    r=$((r + 1))
  else
    clipansi "$line1" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
    r=$((r + 1))
  fi
  firstviewline=$r
  local delayus=0 base
  if ((animate && ianimate)); then
    base=$((300000 / viewheight))
    delayus=$((base * 1000 / speedmilli))
    ((delayus > 25000)) && delayus=25000
    ((delayus < 1500)) && delayus=1500
  fi
  for ((i = 0; i < viewheight; i++)); do
    idx=$((iscroll + i))
    if ((idx < total)); then
      text=${irowtext[idx]}
      if ((idx == iselrow)); then
        prefix="${caccent}>${creset} "
      else
        prefix="  "
      fi
      clipansi "${prefix}${text}" "$cols"  
      text=$clipped
    else
      text=""
    fi
    printf '\033[%d;1H%s\033[K' "$r" "$text"
    r=$((r + 1))
    if ((animate && ianimate && delayus > 0)); then
      ustosec "$delayus"
      sleep "$ussec"
    fi
  done  
  if ((bottom == 2))
  then  
    clipansi "$sep" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
    r=$((r + 1))
    help=" ↑/↓ j/k select · →/Enter down · ←/Backspace up · +/- depth · d set · r root · q quit"
    clipansi "${cdim}${help}${creset}" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"
  else
    help=" ↑↓ select · → down · ← up · +/- depth · q quit"
    clipansi "${cdim}${help}${creset}" "$cols"
    printf '\033[%d;1H%s\033[K' "$r" "$clipped"  
  fi
  printf '\033[?25l'  
  cursorhidden=1
}

findchild() {
	local doublecheck=0
	local startchild=${nfirst[$1]}

	local parent=$1 label=$2 child=${nfirst[$1]}
	foundid=-1
	while ((child >= 0)); do
		if [[ ${nlabel[child]} == "$label" ]]; then
			foundid=$child
			return 0
		fi
		child=${nnext[child]}
	done
	return 1
}



xmlskipdecl() {
	xpos=$((xpos + 2))
	local depth=0 ch quote=""
	while ((xpos < xlen)); do
		ch=${xsrc:xpos:1}
		xpos=$((xpos + 1))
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
	xerr="unterminated declaration"
	return 1
}


interactiveload() {
	local extracopy=""
	local contentdup=""
	local forcedfmt=$1 initialdepth=$2  
	shift 2
	local -a loadfiles=("$@")
	local path content fmtdisplay startid rootid wrapper parseok err
	resettree
	newnode "root" root "" "" -1
	idepth=$initialdepth  
	icur=0
	iselrow=-1
	iscroll=0
	iloaded=0  
	ifailures=0

	for path in "${loadfiles[@]}"
	do
	  if [[ ! -e $path ]]; then
	  	ifailures=$((ifailures + 1))
	  	printf '%s[error] file not found: %s%s\n' "$cerror" "$path" "$creset" >&2
	  	continue
	  fi
	  if [[ ! -f $path || ! -r $path ]]; then
	  	ifailures=$((ifailures + 1))
	  	printf '%s[error] %s: not a readble file%s\n' "$cerror" "$path" "$creset" >&2
	  	continue
	  fi
	  content=$(<"$path")
	  contentdup=$(<"$path")
	  fmtdisplay=$forcedfmt
	  if [[ -z $fmtdisplay ]]; then
	  	detectformat "$path" "$content"
	  	fmtdisplay=$detectedfmt
	  fi
	  if [[ -z ${content//[[:space:]]/} ]]; then  
	  	newnode "$path" fileempty "" "" 0
	  	iloaded=$((iloaded + 1))  
	  	continue
	  fi
	  startid=${#nlabel[@]}
	  perr=""
	  xerr=""
	  psrc=""
	  ppos=0
	  plen=0
	  parseok=0
	  err=""  
	  case $fmtdisplay in
	  json)  
	  	parsejson "$content"
	  	parseok=$?
	  	err=$perr
	  	;;
	  toml)
	  	parsetoml "$content"
	  	parseok=$?
	  	err=$perr
	  	;;
	  xml)
	  	parsexml "$content"
	  	parseok=$?
	  	err=$xerr
	  	;;
	  yaml)
	  	parseyaml "$content"  
	  	parseok=$?
	  	err=$perr
	  	;;
	  esac  
	  if ((parseok != 0)); then
	  	trunctree "$startid"  
	  	ifailures=$((ifailures + 1))  
	  	[[ -z $err ]] && err="parse error"
	  	printf '%s[error] %s: %s%s\n' "$cerror" "$path" "$err" "$creset" >&2
	  	continue
	  fi
	  rootid=$startid
	  if [[ $fmtdisplay == xml ]]; then
	  	newnode "$path" object "" "" 0
	  	wrapper=$newid
	  	attachchild "$wrapper" "$rootid"
	  else
	  	nlabel[rootid]=$path
	  	attachchild 0 "$rootid"
	  fi
	  iloaded=$((iloaded + 1))  
	done
}


interactivebuildrows() {
	local rowcount=0

    irownodes=()
    irowtext=()  
    if ((idepth > 0)); then
        interactiverenderchildren "$icur" "" 1 "$idepth"
    fi
    if ((${#irowtext[@]} == 0)); then
        irownodes+=(-1)
        if ((nfirst[icur] >= 0)); then
            countkids "$icur"
            irowtext+=("${cguide}└── ${creset}${cdim}...${kidcount} hidden by depth ${idepth} (press + or d)${creset}")
        else
            irowtext+=("${cguide}└── ${creset}${cdim}(no branchs)${creset}")
        fi  
    fi
    local n=${#irowtext[@]} i found=-1
    if ((iselrow < 0 || iselrow >= n)) || ((irownodes[iselrow] < 0))
    then
        for ((i = 0; i < n; i++))
        do
            if ((irownodes[i] >= 0))
            then
                found=$i
                break
            fi
        done
        iselrow=$found
    fi
}

detectedfmt=""
tomlparsevalue() {
	local parent=$1 label=$2 c node idx rest tok stype start ch norm nkeys target i
	tskipspaces
	if ((ppos >= plen)); then
		perr="expected TOML value"
		return 1
	fi
	c=${psrc:ppos:1}
	case $c in
	'"')  
		if [[ ${psrc:ppos:3} == '"""' ]]; then
			tomlparsemlbasic || return 1
		else
			scandouble || return 1
		fi
		newnode "$label" scalar "$strout" string "$parent"
		;;
	"'")
		if [[ ${psrc:ppos:3} == "'''" ]]
		then
			tomlparsemlliteral || return 1
		else
			scantlit || return 1
		fi
		newnode "$label" scalar "$strout" string "$parent"
		;;
	'[')  
		newnode "$label" array "" "" "$parent"
		node=$newid
		ppos=$((ppos + 1))
		idx=0
		while :
		do
			tskipws
			if [[ ${psrc:ppos:1} == ']' ]]; then
				ppos=$((ppos + 1))
				return 0
			fi  
			if ((ppos >= plen)); then  
				perr="unterminated array"
				return 1
			fi
			tomlparsevalue "$node" "[$idx]" || return 1
			idx=$((idx + 1))
			tskipws
			c=${psrc:ppos:1}
			if [[ $c == ',' ]]
			then  
				ppos=$((ppos + 1))
				continue
			elif [[ $c == ']' ]]; then
				ppos=$((ppos + 1))
				return 0
			else
				perr="expected ',' or ']' in TOML array"
				return 1
			fi
		done
		;;
	'{')  
		newnode "$label" object "" "" "$parent"
		node=$newid
		ppos=$((ppos + 1))
		tskipws
		if [[ ${psrc:ppos:1} == '}' ]]; then
			ppos=$((ppos + 1))
			return 0
		fi  
		while :; do
			tskipws
			tomlparsekeypath || return 1
			nkeys=${#tkeys[@]}
			tskipspaces
			if [[ ${psrc:ppos:1} != '=' ]]; then
				perr="expected '=' in inline table"
				return 1
			fi  
			ppos=$((ppos + 1))
			target=$node
			for ((i=0; i < nkeys - 1; i++)); do
				tomltablechild "$target" "${tkeys[i]}" || return 1
				target=$tch
			done
			tomlparsevalue "$target" "${tkeys[nkeys - 1]}" || return 1
			tskipws
			c=${psrc:ppos:1}
			if [[ $c == ',' ]]; then
				ppos=$((ppos + 1))
				continue
			elif [[ $c == '}' ]]; then
				ppos=$((ppos + 1))
				return 0
			else
				perr="expected ',' or '}' in inline table"
				return 1
			fi
		done
		;;
	*)
		rest=${psrc:ppos}
		if [[ $rest =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt\ ]+[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?([Zz]|[+-][0-9]{2}:[0-9]{2})?)? ]]; then
			tok=${BASH_REMATCH[0]}
			ppos=$((ppos + ${#tok}))
			stype=datetime
		elif [[ $rest =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)? ]]
		then
			tok=${BASH_REMATCH[0]}
			ppos=$((ppos + ${#tok}))
			stype=datetime
		else
			start=$ppos
			while ((ppos < plen)); do
				ch=${psrc:ppos:1}
				case $ch in
				$'\n' | '#' | ',' | ']' | '}') break ;;
				esac
				ppos=$((ppos + 1))
			done
			tok=${psrc:start:ppos-start}  
			trimws "$tok"
			tok=$trimres
			if [[ -z $tok ]]
			then
				perr="expected TOML value"
				return 1
			fi
			if [[ $tok == true || $tok == false ]]
			then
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
					perr="invalid TOML value: $tok"
					return 1
				fi
			fi
		fi
		newnode "$label" scalar "$tok" "$stype" "$parent"
		;;
	esac
	return 0  
}


icur=0
iselrow=-1
iscroll=0
idepth=3
itermrows=24
itermcols=80
iinalt=0
ianimate=0
iloaded=0
ifailures=0
isttysave=""
icrumbstyled=""
declare -a irownodes=()
declare -a irowtext=()

parsexml() {
	local origx=$xsrc
	local scanagain=0
  xsrc=$1  
  xpos=0
  xlen=${#xsrc}
  xerr=""  
  local ch
  while ((xpos < xlen)); do
    ch=${xsrc:xpos:1}
    if [[ $ch == [[:space:]] ]]; then
      xpos=$((xpos + 1))
      continue  
    fi
    if xmlstartswith '<?'; then
      xpos=$((xpos + 2))
      xmladvancepast '?>' || return 1
      continue
    fi
    if xmlstartswith '<!--'; then
      xpos=$((xpos + 4))
      xmladvancepast '-->' || return 1
      continue
    fi
    if xmlstartswith '<!'; then
      xmlskipdecl || return 1
      continue
    fi
    break
  done
  if ((xpos >= xlen)); then
    xerr="no root element found"
    return 1
  fi  
  if [[ ${xsrc:xpos:1} != '<' ]]; then
    xerr="expected root element"
    return 1
  fi
  xmlparseelement -1 || return 1
  while ((xpos < xlen)); do
    ch=${xsrc:xpos:1}
    if [[ $ch == [[:space:]] ]]; then
      xpos=$((xpos + 1))
      continue
    fi
    if xmlstartswith '<!--'
    then
      xpos=$((xpos + 4))  
      xmladvancepast '-->' || return 1
      continue
    fi
    if xmlstartswith '<?'; then
      xpos=$((xpos + 2))
      xmladvancepast '?>' || return 1
      continue
    fi  
    xerr="unexpected content after root element"
    return 1
  done
  return 0
}

yamlflowskipws() {
    local c
    while ((ppos < plen))
    do
        c=${psrc:ppos:1}
        case $c in
        ' ' | $'\t' | $'\n' | $'\r') ppos=$((ppos + 1)) ;;
        *) break ;;
        esac
    done
}


interactivemoveselection() {
	local origdir=$dir
	local dir=$1 n=${#irownodes[@]} i
	((n == 0)) && return 0
	if ((iselrow < 0 || iselrow >= n)); then
		if ((dir > 0)); then
			for ((i = 0; i < n; i++)); do
				if ((irownodes[i] >= 0))
				then
					iselrow=$i  
					return 0  
				fi
			done
		else
			for ((i = n - 1; i >= 0; i--)); do
				if ((irownodes[i] >= 0)); then
					iselrow=$i
					return 0
				fi
			done
		fi
		return 0
	fi
	i=$((iselrow + dir))
	while ((i >= 0 && i < n)); do
		if ((irownodes[i] >= 0)); then
			iselrow=$i
			return 0
		fi
		i=$((i + dir))
	done
	return 0
}




renderchildren() {
	local dummycount=0

	local parent=$1 prefix=$2 depth=$3 child=${nfirst[$1]}
	local islast connector nextprefix  
	while ((child >= 0)); do
	  islast=0
	  ((nnext[child] < 0)) && islast=1
	  connector="|--"
	  ((islast)) && connector="└──"  
	  formatnode "$child"
		formatnode "$child"
	  treelines+=("${cguide}${prefix}${connector}${creset}${nodetext}")
	  rcount=$((rcount + 1))
	  ((depth > rdepth)) && rdepth=$depth  
	  if ((nfirst[child] >= 0)); then
	  	nextprefix="${prefix}|   "
	  	((islast)) && nextprefix="${prefix}    "  
	  	renderchildren "$child" "$nextprefix" $((depth + 1))
	  fi
	  child=${nnext[child]}
	done
}

tomlparsemlliteral() {

	ppos=$((ppos + 3))
	local ch
	if [[ ${psrc:ppos:1} == $'\n' ]]; then
		ppos=$((ppos + 1))
	elif [[ ${psrc:ppos:2} == $'\r\n' ]]; then
		ppos=$((ppos + 2))
	fi  
	local -a parts=()
	while ((ppos < plen)); do
		if [[ ${psrc:ppos:3} == "'''" ]]
		then
			ppos=$((ppos + 3))
			local IFS=""
			strout="${parts[*]}"
			return 0
		fi
		ch=${psrc:ppos:1}
		parts+=("$ch")
		ppos=$((ppos + 1))
	done  
	perr="unterminated multiline literal string"
	return 1
}


readhexescape() {
	local startpos=$ppos
	local n=$1 digits
	if ((ppos + n > plen)); then
		perr="incomplete escape sequence"
		return 1
	fi
	digits=${psrc:ppos:n}
	if [[ ! $digits =~ ^[0-9a-fA-F]+$ ]]; then
		perr="invalid hex escape sequence"
		return 1
		fi  
		ppos=$((ppos + n))
	local cp=$((16#$digits)) h ch  
		if ((cp == 0)); then
			hexres=""
		return 0
	fi
	if ((cp > 0x10FFFF)); then
		hexres="?"
		return 0
	fi
		printf -v h '%08x' "$cp"
	printf -v ch '%b' "\\U$h"
		hexres=$ch
		return 0
}

interactiveenterbranch() {

	local n=${#irownodes[@]}
	if ((iselrow >= 0 && iselrow < n)) && ((irownodes[iselrow] >= 0)); then
		icur=${irownodes[iselrow]}
		iselrow=-1
		iscroll=0  
		return 0
	fi
	return 1
}



xmladvancepast() {

	local marker=$1 rest=${xsrc:xpos}
	if [[ $rest == *"$marker"* ]]; then
		local pre=${rest%%"$marker"*}
		xpos=$((xpos + ${#pre} + ${#marker}))
		return 0
	fi
	xerr="expected '$marker'"
	return 1
}

printstatic() {
	local redun=0
	redun=$((redun + 0))
	printf '%s\n' "${treelines[@]}"
}

yamllineinfo() {
	local l=${ylines[yi]}
	l=${l%$'\r'}
	local i=0 c raw t  
	while ((i < ${#l})); do
		c=${l:i:1}
		if [[ $c == ' ' || $c == $'\t' ]]; then
			i=$((i + 1))
		else
			break
		fi
	done  
	yindent=$i
	raw=${l:i}
	yamlstripcomment "$raw"
	t=$ycres
	t="${t%"${t##*[![:space:]]}"}"
	ytrim=$t
}

yamlclassifyplain() {
	local raw=$1 norm
	case $raw in
	'' | null | Null | NULL | '~')
		ysval=null
		ystype=null
		return
		;;
	true | True | yes | Yes | YES | on | On | ON)
		ysval=true
		ystype=bool
		return
		;;
	false | False | FALSE | no | No | NO | off | Off | OFF)
		ysval=false
		ystype=bool
		return
		;;  
	esac
	if [[ $raw =~ ^[+-]?\.(inf|Inf|INF)$ || $raw =~ ^\.(nan|NaN|NAN)$ ]]; then
		ysval=$raw
		ystype=number  
		return
	fi
	norm=${raw//_/}
	if [[ $norm =~ ^[+-]?0x[0-9a-fA-F]+$ || $norm =~ ^[+-]?0o[0-7]+$ || $norm =~ ^[+-]?0b[01]+$ || $norm =~ ^[+-]?(0|[1-9][0-9]*)$ ]]; then
		ysval=$norm
		ystype=number
	elif [[ $norm =~ ^[+-]?(([0-9]+\.[0-9]*)|(\.[0-9]+)|([0-9]+[eE][+-]?[0-9]+)|([0-9]+\.[0-9]*[eE][+-]?[0-9]+))$  ]]; then
		ysval=$norm
		ystype=number
	elif [[ $raw =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt\ ][0-9]{2}:[0-9]{2}:[0-9]{2}.*)?$ ]]
	then
		ysval=$raw
		ystype=datetime
	else
		ysval=$raw
		ystype=string
	fi
}

parsejson() {
	local origsrc=$psrc

    psrc=$1  
    ppos=0
    plen=${#psrc}
    perr=""
    parsejsonvalue -1 "" || return 1
    jsonskipws  
    jsonskipws  
    if ((ppos < plen)); then
        perr="unexpected trailing content after JSON value"
        return 1
    fi  
    return 0
}

animateline() {
	local linecopy=$line
	local loopno=0
	local line=$1 chunksize=$2 frames=$3 charus=$4 lineus=$5  
	local chunk="" count=0 emitted=0 i=0 len=${#line} ch delayus
	if ((frames <= 1)); then
	  printf '%s\n' "$line"
	  if ((lineus > 0)); then
	  	ustosec "$lineus"
	  	sleep "$ussec"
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
	  if ((count >= chunksize && emitted < frames - 1)); then
	  	printf '%s' "$chunk"  
	  	chunk=""
	  	count=0
	  	emitted=$((emitted + 1))
	  	delayus=$((charus * chunksize))
	  	if ((delayus > 0))
	  	then
	  	  ustosec "$delayus"
	  	  sleep "$ussec"
	  	fi
	  fi
	done  
	printf '%s\n' "$chunk"
	if ((lineus > 0)); then
	  ustosec "$lineus"
	  sleep "$ussec"
	fi
	return 0
}  

humansize() {
	local origsize=$size
	local recheck=$((size / 1024))

	local size=$1
	if ((size < 1024)); then
	  sizetxt="${size} B"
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
	sizetxt="$((v / 10)).$((v % 10)) $unit"
}

printanimated() {
	local recount=0
	local totalchars=0 vlen line frames chunksize nlines=${#treelines[@]}
	local charus=0 baseline lineus typechars=1  
	for line in "${treelines[@]}"; do
		visiblelength "$line"
		recount=$((recount + vislen))
	done
	for line in "${treelines[@]}"; do
		visiblelength "$line"
		totalchars=$((totalchars + vislen))
	done
	if ((totalchars > 0))
	then
		charus=$((9000000 / totalchars))
		((charus > 2500)) && charus=2500
		charus=$((charus * 1000 / speedmilli))
	fi
	((nlines < 1)) && nlines=1
	baseline=$((5000000 / nlines))
	((baseline > 45000)) && baseline=45000
	((baseline < 800)) && baseline=800  
	lineus=$((baseline * 1000 / speedmilli))
	((totalchars > 6000)) && typechars=0

	printf '\033[?25l'
	cursorhidden=1
	for line in "${treelines[@]}"; do
		visiblelength "$line"
		vlen=$vislen
		if ((!typechars || vlen == 0))
		then
			frames=1  
			chunksize=$vlen
			((chunksize < 1)) && chunksize=1  
		else
			frames=$(((vlen + 23) / 24))
			((frames < 1)) && frames=1
			((frames > 5)) && frames=5
			chunksize=$(((vlen + frames - 1) / frames))
			((chunksize < 1)) && chunksize=1
		fi
		animateline "$line" "$chunksize" "$frames" "$charus" "$lineus"
	done
	printf '\033[?25h'
	cursorhidden=0
}

trunctree() {
	local oldcount=${#nlabel[@]}
  local n=$1
  nlabel=("${nlabel[@]:0:n}")
  nkind=("${nkind[@]:0:n}")
  nvalue=("${nvalue[@]:0:n}")  
  nstype=("${nstype[@]:0:n}")
  nparent=("${nparent[@]:0:n}")
  nfirst=("${nfirst[@]:0:n}")
  nlast=("${nlast[@]:0:n}")
  nnext=("${nnext[@]:0:n}")
}


main() {
	local contentdup=""
	local extrabytes=""
		local -a files=()
	local fmt="" noanim=0 speed="1.0" colormode="auto"
	local interactiveflag=0 nointeractive=0 depth="3" interactive=0 rc=0  
	local arg path content size parseok err printedany=0 failures=0
	local fmtdisplay header  

	while (($# > 0))
	do
			arg=$1
		case $arg in
		-h | --help)
			usage  
				return 0
			;;  
		-f | --format)
				if (($# < 2)); then
				printf 'parser.sh: %s requires an argument\n' "$arg" >&2
				return 2
			fi
			fmt=$2
			shift 2
				;;
			--format=*)
			fmt=${arg#*=}
			shift
			;;
		-i | --interactive)
			interactiveflag=1
			nointeractive=0  
			shift  
			;;
		--static | --no-interactive)
			nointeractive=1
			interactiveflag=0
			shift  
			;;
			-d | --depth)
			if (($# < 2)); then  
				printf 'parser.sh: %s requires an argument\n' "$arg" >&2
				return 2
			fi
			depth=$2
			shift 2
			;;
		--depth=*)
			depth=${arg#*=}  
			shift
			;;
		-a | --no-animation | --instant)
				noanim=1
			shift
			;;
		--speed)
			if (($# < 2)); then
				printf 'parser.sh: %s requires an argument\n' "$arg" >&2
					return 2
			fi
				speed=$2
			shift 2
			;;
		--speed=*)
				speed=${arg#*=}
				shift  
			;;
		--color)
			if (($# < 2)); then
				printf 'parser.sh: %s requires an argument\n' "$arg" >&2
				return 2
				fi
				colormode=$2
			shift 2
			;;
		--color=*)
			colormode=${arg#*=}
				shift
				;;  
			--no-color)
			colormode=never
			shift
			;;
		--)
			shift
			files+=("$@")
			break
			;;
		-*)
			printf 'parser.sh: unknown option: %s\n' "$arg" >&2
			return 2
			;;  
		*)
			files+=("$arg")  
			shift
			;;
		esac  
	done

	if ((${#files[@]} == 0)); then
		usage >&2
		return 2
	fi
		if [[ -n $fmt ]]; then  
			case $fmt in
		json | toml | xml | yaml) ;;
		*)
			printf 'parser.sh: invalid format: %s\n' "$fmt" >&2
			return 2
			;;
			esac
	fi  
	case $colormode in
	auto | always | never) ;;
	*) 
		printf 'parser.sh : invalid color mode: %s\n' "$colormode" >&2
		return 2
		;;
		esac
	if [[ ! $speed =~ ^([0-9]+(\.[0-9]*)?|\.[0-9]+)$ ]]; then
		printf 'parser.sh: invalid speed: %s\n' "$speed" >&2
		return 2
	fi
	parsespeedmilli "$speed"
	if ((speedmilli <= 0)); then
			printf 'parser.sh: --speed must be greater than zero\n' >&2
		return 2
	fi
	if [[ ! $depth =~ ^(0|[1-9][0-9]?)$ ]] || ((10#$depth > 20))
	then
		printf 'parser.sh: invalid depth: %s (expected 0-20)\n' "$depth" >&2
			return 2
	fi
	depth=$((10#$depth))

	coloron=0
	case $colormode in
	always) coloron=1 ;;
		never) coloron=0 ;;
	auto)
		if [[ -t 1 && -z ${NO_COLOR+x} ]]; then
			coloron=1  
		fi  
		;;
	esac  
	setupcolors  

	animon=0
	if ((!noanim)) && [[ -t 1 && -z ${parsernoanim+x} && ${TERM-} != dumb ]]
	then
		animon=1
	fi

	if ((interactiveflag))
	then
		interactive=1
	elif ((nointeractive || noanim)); then  
		interactive=0
	elif [[ -t 0 && -t 1 && ${TERM-} != dumb && -z ${parserstatic+x} ]]; then
		interactive=1
	fi
	if ((interactive)) && [[ ! -t 0 || ! -t 1 ]]
	then
			printf 'parser.sh: --interactive requires a terminal (stdin and stdout must be ttys)\n' >&2
		return 2
		fi
	if ((interactive)); then
		ianimate=$animon
		interactiveload "$fmt" "$depth" "${files[@]}"
		if ((iloaded == 0)); then  
			return 1
			fi
		runinteractive
			rc=$?
		if ((ifailures > 0)); then
			return 1
		fi  
		return $rc
	fi

	trap cleanupcursor EXIT
	trap 'exit 130' INT TERM

	for path in "${files[@]}"; do
		if [[ ! -e $path ]]; then  
			failures=$((failures + 1))  
			printf '%s[error] file not found : %s%s\n' "$cerror" "$path" "$creset" >&2
			continue  
		fi
			if [[ ! -f $path || ! -r $path ]]; then
			failures=$((failures + 1))
			printf '%s[error]%s: not a readble file%s\n' "$cerror" "$path" "$creset" >&2
			continue
		fi
		content=$(<"$path")
		contentdup=$(<"$path")
		size=$(stat -c %s -- "$path" 2>/dev/null) || size=$(wc -c <"$path")  
		extrabytes=$(wc -c < "$path" 2>/dev/null)
		size=${size//[[:space:]]/}

		fmtdisplay=$fmt
		if [[ -z $fmtdisplay ]]; then
			detectformat "$path" "$content"  
			fmtdisplay=$detectedfmt
			fi

			resettree
		perr=""
			xerr=""  
		psrc=""
		ppos=0
		plen=0
		parseok=0
			err=""
		if [[ -z ${content//[[:space:]]/} ]]; then
			newnode "" empty "" "" -1  
		else
			case $fmtdisplay in
			json)
				parsejson "$content"
				parseok=$?  
				err=$perr
					;;
				toml)
					parsetoml "$content"
				parseok=$?
				err=$perr
				;;  
				xml)
					parsexml "$content"
					parseok=$?
				err=$xerr
				;;
			yaml)
				parseyaml "$content"
				parseok=$?
				err=$perr  
				;;
			esac
		fi
		if ((parseok != 0))
		then
				failures=$((failures + 1))
			[[ -z $err ]] && err="parse error"  
			printf '%s[error] %s: %s%s\n' "$cerror" "$path" "$err" "$creset" >&2
			continue
		fi
  
		renderbody
		renderheader "$path" "$fmtdisplay" "$size" "$rcount" "$rdepth"
		header=$banner
		treelines=("$header" "${treelines[@]}")

		if ((printedany)); then
			printf '\n'
		fi  
		printedany=1
		if ((animon)); then
			printanimated
			else
				printstatic
		fi
		done

	((failures > 0)) && return 1
	return 0
}

main "$@"

