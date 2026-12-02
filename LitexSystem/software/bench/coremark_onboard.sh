#!/bin/sh
#---------------------------------------------------------------------------
# coremark_onboard.sh : CoreMark built and run on the board itself, under
#                       Debian 13 (step 3.3, LitexSystem/docs/BRINGUP.md 59)
#
#   sh coremark_onboard.sh [dir]      (default ~/coremark)
#
# Clones EEMBC's CoreMark (or uses dir if it is there), checks out d5fad6b
# (the commit build_coremark.sh compiles on the host), builds the two
# official builds (BRINGUP 58) with the board's gcc 14.2 and the host's
# exact flags, prints their md5 and runs each:
#   coremark_o2     -O2                       measured build 46b62c2f..., 8.188
#   coremark_sflto  -O3 ... -flto             measured build 2e69b5cc..., 8.815
# The same compiler (Debian's gcc-14 14.2.0-19), the same source and flags
# make the same bytes, but the binaries are static and the C library goes in
# with them: build_debian.sh's tree (glibc 2.41-12+deb13u5) gives b7365cd4...
# and 198a2cae... (BRINGUP.md 60; reproduced on the host in that tree), the
# measured ones came from an older root fs (deb13u4). CoreMark's own code and
# data sit at the same addresses in both; only glibc's code moves. Building
# takes about 3 and 5 minutes at 50 MHz; each run 10 s or more.
#---------------------------------------------------------------------------
set -e
DIR=${1:-$HOME/coremark}
[ -d "$DIR" ] || git clone https://github.com/eembc/coremark.git "$DIR"
cd "$DIR"
git checkout -q d5fad6b
M="-march=rv64imafdc_zicsr_zifencei_zba_zbb_zbs_zicond -mabi=lp64d"
X="-fno-pie -no-pie -fno-stack-protector -static"
SF="-O3 -funroll-all-loops -finline-functions --param max-inline-insns-auto=20 -falign-functions=4 -falign-jumps=4 -falign-loops=4 -flto"
SRC="core_list_join.c core_main.c core_matrix.c core_state.c core_util.c posix/core_portme.c"
build() {   # build <name> <optimization>
    F="$M $2 $X"
    echo "== $1: gcc $F"
    t0=$(date +%s)
    gcc $F -Iposix -I. -DFLAGS_STR="\"$F\"" -DITERATIONS=0 -DPERFORMANCE_RUN=1 $SRC -lrt -o $1
    echo "   built in $(( $(date +%s) - t0 )) s"
}
build coremark_o2 "-O2"
build coremark_sflto "$SF"
echo "== md5 (build_debian.sh's tree: coremark_o2 b7365cd48fc1044e9f02e66376dded0b, coremark_sflto 198a2caef2ede2a617ec95740a641c70)"
md5sum coremark_o2 coremark_sflto
for b in coremark_o2 coremark_sflto; do
    echo "== ./$b (10 s or more)"
    ./$b
done
