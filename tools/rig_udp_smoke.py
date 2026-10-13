"""Emulate the S3 at neutral for a Godot UDP integration check (no physical motor).
Run only when the real control box is disconnected from the game.
"""
import argparse
import socket
import struct
import time

INPUT = struct.Struct('<HHIiHHHBHHHB2B')
FEEDBACK = struct.Struct('<HhHHBBBBBBH')
assert INPUT.size == 28 and FEEDBACK.size == 16

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--duration', type=float, default=15.0)
    args = parser.parse_args()
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(('0.0.0.0', 0))
    sock.setblocking(False)
    start = time.monotonic()
    received = 0
    last_print = 0.0
    print('Enter a driving scene in Godot. UDP input 28 bytes -> feedback 16 bytes.')
    while time.monotonic() - start < args.duration:
        elapsed = time.monotonic() - start
        stamp = int(elapsed * 1000) & 0xffffffff
        # Ignition ON, starter pulse at 1s; no throttle, brake held, neutral.
        buttons = 1 | (2 if 1.0 <= elapsed < 1.3 else 0)
        sock.sendto(INPUT.pack(0x5349, 2, stamp, 0, 0, 4095, 4095,
                               0, buttons, 2048, 2048, 0, 0, 0), (args.host, 9999))
        try:
            while True:
                data, source = sock.recvfrom(2048)
                if len(data) != FEEDBACK.size:
                    continue
                magic, force, speed10, rpm, gear, water, fuel, flags, hz, rumble, seq = FEEDBACK.unpack(data)
                if magic != 0x4642:
                    continue
                received += 1
                if elapsed - last_print >= 1.0:
                    last_print = elapsed
                    print(f'{source} speed={speed10/10:.1f} rpm={rpm} gear={gear} '
                          f'fuel={fuel}% force={force} flags=0x{flags:02x} seq={seq}')
        except BlockingIOError:
            pass
        time.sleep(0.01)
    sock.close()
    print(f'Valid feedback packets: {received}')
    return 0 if received else 1

if __name__ == '__main__':
    raise SystemExit(main())
