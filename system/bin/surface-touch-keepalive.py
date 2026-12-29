#!/usr/bin/env python3
"""
Minimal idle uinput touchscreen placeholder for Surface Pro 7.
Prevents Mutter from temporarily dropping WL_SEAT_CAPABILITY_TOUCH during
the ~100ms window when iptsd restarts across suspend/resume cycles, which
otherwise breaks touch input in running Chromium/Brave and Electron apps.
Emits zero input events and sleeps idle at 0% CPU.
"""
import signal
import sys
from evdev import UInput, AbsInfo, ecodes as e

CAPABILITIES = {
    e.EV_KEY: [e.BTN_TOUCH],
    e.EV_ABS: [
        (e.ABS_X, AbsInfo(0, 0, 9600, 0, 0, 37)),
        (e.ABS_Y, AbsInfo(0, 0, 7200, 0, 0, 42)),
        (e.ABS_MT_SLOT, AbsInfo(0, 0, 9, 0, 0, 0)),
        (e.ABS_MT_POSITION_X, AbsInfo(0, 0, 9600, 0, 0, 37)),
        (e.ABS_MT_POSITION_Y, AbsInfo(0, 0, 7200, 0, 0, 42)),
        (e.ABS_MT_TRACKING_ID, AbsInfo(0, 0, 65535, 0, 0, 0)),
    ],
}

def main():
    ui = UInput(
        CAPABILITIES,
        name="Surface Touch Keepalive",
        bustype=e.BUS_VIRTUAL,
        input_props=[e.INPUT_PROP_DIRECT],
    )
    def handle_stop(_sig, _frame):
        ui.close()
        sys.exit(0)
    signal.signal(signal.SIGTERM, handle_stop)
    signal.signal(signal.SIGINT, handle_stop)
    signal.pause()

if __name__ == "__main__":
    main()
