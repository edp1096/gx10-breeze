"""Read-only observation of one GX10 max test."""
from pathlib import Path
import time
import sys

STATUS = Path('/sys/devices/faux/gx10_breeze/status')


def pair(value):
    a, b = value.split(',')
    return int(a), int(b)


def evaluate(rows):
    full = streak = 0
    returned = released = lower = False
    for index, (elapsed, temp, s) in enumerate(rows):
        valid = all(s[k] == '0' for k in ('tach_error', 'duty_error', 'native_error',
                                          'owner_error', 'restore_error'))
        rpm, base = pair(s['rpm']), pair(s['baseline_rpm'])
        duty = pair(s['duty_percent'])
        if valid and s['active'] == '1' and s['policy_deci_c'] == '1010' and (
                duty == (100, 100) and all(r > b for r, b in zip(rpm, base))):
            streak += 1
            full = max(full, streak)
        else:
            streak = 0
        released = (valid and elapsed >= 10 and s['active'] == s['changed'] == '0'
                    and s['policy_deci_c'] == '0' and s['native'] == '65535,65535'
                    and s['frame'] == '1000000000000000')
        if released:
            frame = bytes.fromhex(s['input'])
            if s['input_error'] == '0' and frame[:4] == bytes.fromhex('10000000'):
                actual = (int.from_bytes(frame[4:], 'little') - 2730) / 10
                returned |= abs(actual - temp) <= 5 and actual < 90
            lower = all(v < max(pair(row[2]["duty_percent"])[j] for row in rows[:index+1]) for j,v in enumerate(duty))
    return dict(both_full=full >= 3, release=released, sensor_frame=returned,
                duty_reduced=lower and released)


def main():
    duration = int(sys.argv[1])
    rows = []
    reported = False
    start = time.monotonic()
    for i in range(duration + 36):
        time.sleep(max(0, start + i - time.monotonic()))
        s = dict(x.split('=', 1) for x in STATUS.read_text().split() if '=' in x)
        temp = max(int(p.read_text()) for p in Path('/sys/class/thermal').glob('thermal_zone*/temp')) / 1000
        t = time.monotonic() - start
        rows.append((t, temp, s))
        print(f"{t:4.1f}s {temp:4.1f}C PWM={s['duty_percent']} RPM={s['rpm']} "
              f"active={s['active']} sent={s['sent']} skipped={s['skipped']} input={s['input']}", flush=True)
        if (not 0 < temp < 90 or s['owner_error'] != '0' or s['native_error'] != '0'
                or s['native'] != '65535,65535' or s['restore_error'] != '0'
                or (t > duration + 2 and (s['active'] != '0' or s['changed'] != '0'))):
            raise SystemExit('Stop: temperature, ownership or restore check failed')
        if s['last_error'] != '0' and not reported:
            reported = True
            print('Refresh stopped:', *(f'{k}={s[k]}' for k in (
                'last_error', 'failed_stage', 'previous', 'readback_conflicts',
                'native_conflicts', 'conflict_frame', 'restore_error')))
        if t >= duration + 5 and s['active'] == '0' and all(
                evaluate(rows)[k] for k in ('release', 'sensor_frame', 'duty_reduced')):
            break
    plateau = [pair(r['rpm']) for t,_,r in rows if duration-5 <= t < duration
               and r['active']=='1' and r['duty_percent']=='100,100' and r['tach_error']=='0']
    if len(plateau) >= 4:
        print('Final full-duty samples, RPM min/max:', [(min(x), max(x)) for x in zip(*plateau)])
    print('Peak PWM/RPM per fan:', [
        (max(pair(r['duty_percent'])[j] for _,_,r in rows),
         max(pair(r['rpm'])[j] for _,_,r in rows)) for j in (0,1)])
    print('RESULT', ' '.join(f"{k}={'PASS' if v else 'UNCONFIRMED'}" for k,v in evaluate(rows).items()))


if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        raise SystemExit("Observation interrupted")
