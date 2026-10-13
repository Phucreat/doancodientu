"""Receive-only S3 input audit; never sends feedback or enables a motor."""
import argparse, json, socket, struct, time
from pathlib import Path
p = argparse.ArgumentParser()
p.add_argument('--seconds', type=float, default=10)
p.add_argument('--output', default='reports/controls_collision_0_3_3/live_packets.json')
a = p.parse_args()
report = {'status': 'no_packets', 'received': 0, 'valid_v2': 0, 'samples': [], 'sent_packets': 0}
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
try:
    s.bind(('0.0.0.0', 9999))
    s.settimeout(.25)
    end = time.monotonic() + a.seconds
    while time.monotonic() < end:
        try: data, peer = s.recvfrom(2048)
        except socket.timeout: continue
        report['received'] += 1
        if len(data) not in (27, 28): continue
        magic, version, stamp, encoder, gas, brake, clutch, gear, buttons, x, y, joy = struct.unpack('<HHIiHHHBHHHB', data[:26])
        valid = magic == 0x5349 and version == 2 and max(gas, brake, clutch, x, y) <= 4095 and gear <= 6 and buttons <= 1023 and joy <= 1
        if not valid: continue
        report['valid_v2'] += 1
        if len(report['samples']) < 120:
            report['samples'].append(dict(peer=list(peer), timestamp=stamp, encoder=encoder, throttle=gas, brake=brake, clutch=clutch, gear=gear, buttons=buttons, joystick=[x,y,joy], gear_fault=bool(data[26]&1)))
    if report['valid_v2']: report['status'] = 'received_valid_v2'
except OSError as e:
    report['status'] = 'socket_unavailable'
    report['error'] = str(e)
finally:
    s.close()
path = Path(a.output)
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({k:v for k,v in report.items() if k != 'samples'}, ensure_ascii=False))
