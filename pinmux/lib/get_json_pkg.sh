#!/bin/bash

# Copy the pin data of one SoC (*.json) out of TI's SysConfig installer into the
# current directory.
#
# All SysConfig versions are available here:
# https://www.ti.com/tool/download/SYSCONFIG/
#
# The license does not allow us to redistribute the *.json files, never commit them.
#
# usage: get_json_pkg.sh <json_dir> <json_file>
# example: get_json_pkg.sh AM62x AM62x.json

if [ $# -ne 2 ] ; then
	echo "usage: $0 <json_dir> <json_file>"
	exit 1
fi

json_dir="$1"
json_file="$2"

###Offline: https://www.ti.com/tool/download/SYSCONFIG/1.22.0.3893
#dl_file="https://dr-download.ti.com/software-development/ide-configuration-compiler-or-debugger/MD-nsUM6f7Vvb/1.22.0.3893/sysconfig-1.22.0_3893-setup.run"
#wfile="sysconfig-1.22.0_3893-setup.run"

###Offline: https://www.ti.com/tool/download/SYSCONFIG/1.23.2.4156
dl_file="https://dr-download.ti.com/software-development/ide-configuration-compiler-or-debugger/MD-nsUM6f7Vvb/1.23.2.4156/sysconfig-1.23.2_4156-setup.run"
wfile="sysconfig-1.23.2_4156-setup.run"

if [ -d ./tmp/ ] ; then
	rm -rf ./tmp/ || true
fi
wget -c ${dl_file}
chmod +x ${wfile}
mkdir tmp
./${wfile} --unattendedmodeui none --mode unattended --prefix ./tmp
tree ./tmp/dist/deviceData/ | grep AM62
#exit 2
cp -v ./tmp/dist/deviceData/${json_dir}/${json_file} ./
tree -d ./tmp/dist/deviceData/ | grep -v templates
rm -rf ./tmp/ || true
rm -rf ${wfile} || true
