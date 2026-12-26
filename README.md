# Parser

A bash script to parse TOML, YAML, XML, JSON

Outputs in a navigable tree form\
This is all in a single bash file to prevent unecessarily complicated file trees that i cannot keep track of

![demo with toml](toml.png)
demo with toml


### Requirements
Bash, wget and a terminal interface

## HOW TO RUN

Made in bash, requires bash to run\
This has 4 separate file types that can be parsed\

Run:\
`curl -fsSL https://raw.githubusercontent.com/arsenal4eva/parser/main/install.sh | bash`\
After it is installed, use\
`bash/parser.sh /path/to/<file you want to parse>.toml or yaml or xml or json`

There are a few flags to run it with\
usage: parser.sh [options] <file> ...\
options\
-f, --format format force format of json, toml, xml or yaml\
-i, --interactive   open intractive tree\
	--static		force static tree for output\
-d, --depth N		intial interactive depth, 0-20 (defualt: 3)\
-a, --no-animation	disable animations (alias: --instant)\
	--speed N		animation speed multiplier (default: 1.0)\
	--color mode	auto, always or never (defualt: auto)\
	--no-color		shortcut for --color never\
-h, --help			show this help\

YAML note: yes, no, on and off are treated as booleans (YAML 1.1 style), unlike the YAML 1.2 core schema where they are strings.\




future plans to improve are to have different color themes, different formats other than a tree

## AI USAGE DECLARATION

i used ai on this for generating test files and debug logs (/debug dir was not pushed for this reason)
chatgpt was used to help find bugs
