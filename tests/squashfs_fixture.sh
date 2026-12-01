#!/bin/bash
# Makes the reference image tests/conftest.py holds (SQUASHFS_REFERENCE, base85 of zlib), inside a root-mapped namespace with a tmpfs:
#   unshare --user --map-root-user --mount tests/squashfs_fixture.sh <empty dir> tests/fixture.sqfs
# A tree with every shape the stock image lacks,
# then the image of it with the host's mksquashfs (the reference writer).
set -eu
T=$1
mount -t tmpfs none "$T" || true
mkdir -p "$T/src/dir" "$T/src/wide" "$T/src/emptydir"
cd "$T/src"
printf 'tiny\n' > tiny.txt
: > empty
head -c 4096 /dev/urandom > random.bin
python3 - <<'PY'
import os
open("big.txt", "wb").write(b"the quick brown fox jumps over the lazy dog\n" * 7000)   # 315000 bytes: 3 blocks
open("exact.txt", "wb").write(b"x" * 131072)                                            # exactly one block
PY
ln -s tiny.txt link
ln tiny.txt hard
mkfifo fifo
for i in $(seq -w 300); do printf '%s\n' "$i" > "dir/f$i"; done              # 301 entries: two headers
for i in $(seq -w 400); do printf '%s\n' "$i" > "wide/name-of-a-file-that-is-long-$i"; done   # over 8192 bytes: an index
printf 'label\n' > labelled
setfattr -n user.a -v one tiny.txt
setfattr -n user.a -v one labelled
setfattr -n security.selinux -v 'u:object_r:system_file:s0' tiny.txt
setfattr -n security.selinux -v 'u:object_r:rootfs:s0' big.txt
setfattr -n user.big -v "$(head -c 200 /dev/zero | tr '\0' b)" random.bin   # out of line
setfattr -n user.a -v one random.bin                                          # a duplicate value
setfattr -n security.selinux -v 'u:object_r:system_file:s0' dir
mksquashfs "$T/src" "$2" -comp zstd -Xcompression-level 19 -b 131072 -no-progress -no-recovery -noappend -all-root -mkfs-time 1 >/dev/null
