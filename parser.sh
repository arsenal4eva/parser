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
}
