#!/bin/bash
set -eu
cd "$(dirname "$0")"
target=1010
dev=$(mktemp -d)
trap 'rm -f "$dev/test" "$dev/status" "$dev/policy_deci_c"; rmdir "$dev"' EXIT
{
cat <<'C'
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <errno.h>
#include <assert.h>
static bool watch;
typedef uint8_t u8;
typedef uint32_t u32;
struct tb_data { int stage; u8 previous[8]; bool waiting_input, active; unsigned policy_deci_c; };
#define TB_INPUT_CHECK 10
#define tb_read(...) 0
#define tb_idle(...) 0
static u32 get_unaligned_le32(u8 *p) {return p[0]|p[1]<<8|p[2]<<16|(u32)p[3]<<24;}
C
sed -n '/^static int tb_input_check(/,/^}/p' ../kernel/gx10_breeze.c
cat <<'C'
int main(void){
 struct tb_data d={.previous={7,1,0,1,0,0xcf,3,0xfe}};
 assert(tb_input_check(&d)==-EAGAIN && d.waiting_input);
 d.waiting_input=false;
 d.previous[7]=0xff;
 assert(tb_input_check(&d)==-ESTALE && !d.waiting_input);
 memcpy(d.previous,(u8[]){17,0,0,0,0x25,0x47,0,0},8);
 assert(tb_input_check(&d)==-EAGAIN && d.waiting_input);
 d.waiting_input=false;
 memcpy(d.previous,(u8[]){18,0,0,0,0x30,0x65,0,0},8);
 assert(tb_input_check(&d)==-EAGAIN && d.waiting_input);
 d.waiting_input=false;
 d.previous[0]=0x70;
 assert(tb_input_check(&d)==-ESTALE && !d.waiting_input);
 memcpy(d.previous,(u8[]){16,0,0,0,0xfc,0xd,0,0},8);
 assert(tb_input_check(&d)==0 && !d.waiting_input);
 d.previous[4]=0x9c;
 d.previous[5]=0xe;
 assert(tb_input_check(&d)==-ESTALE);
 d.active=true; d.policy_deci_c=1010;
 assert(tb_input_check(&d)==0);
 d.previous[4]=0x9d;
 assert(tb_input_check(&d)==-ESTALE);
 /* Replay the observed GX10 frame during MAX, then a normal refresh. */
 watch=true;
 memcpy(d.previous,(u8[]){0x13,0,0,0,0xe0,0x22,0x02,0},8);
 assert(tb_input_check(&d)==-EAGAIN && d.waiting_input);
 d.waiting_input=false;
 for (int i=0;i<8;i++) {
    d.previous[i]^=0x80;
    assert(tb_input_check(&d)==-ESTALE && !d.waiting_input);
    d.previous[i]^=0x80;
 }
 memcpy(d.previous,(u8[]){0x10,0,0,0,0x9c,0x0e,0,0},8);
 assert(tb_input_check(&d)==0 && !d.waiting_input);
}
C
} | cc -Wall -Werror -x c - -o "$dev/test"
"$dev/test"
eval "$(sed -n '/^pulse_once()/,/^}/p' pulse.sh)"
sample() { return 0; }
report() { :; }
sleep() { :; }
echo() {
 if [[ $1 == 1010 ]]; then
    calls=$((calls+1))
    ((calls >= accept))
 else builtin echo "$@"; fi
}
for spec in '0 3 3 0' '0 99 41 1' '1 99 1 1'; do
 read -r attempted accept expected code <<< "$spec"
 calls=0
 echo "owner=test active=0 changed=0 sent=0 last_error=-11 waiting_input=1 attempted=$attempted stage=10 previous=0701000100cf03fe" > "$dev/status"
 rc=0
 pulse_once || rc=$?
 [[ $calls == "$expected" && $rc == "$code" ]] || exit 1
done
echo PASS
