"""Software charge thresholds using the ideapad conservation_mode switch.

Conservation ON when plugged in and capacity >= STOP.
Conservation OFF when capacity <= START (so charging can resume).
Between the two, leave it as it is (hysteresis).
Stopping the service turns conservation OFF (charge to 100%).
"""
import glob
import os
import signal
import sys
import time

STOP = int(os.environ.get("CHARGE_STOP", "80"))
START = int(os.environ.get("CHARGE_START", "70"))
POLL = int(os.environ.get("POLL_SECONDS", "30"))

BAT = glob.glob("/sys/class/power_supply/BAT*")[0]
CONS = glob.glob("/sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode")[0]


def read(path: str) -> str:
    with open(path) as f:
        return f.read().strip()


def capacity() -> int:
    return int(read(f"{BAT}/capacity"))


def plugged() -> bool:
    for ps in glob.glob("/sys/class/power_supply/*"):
        try:
            if read(f"{ps}/type") == "Mains" and read(f"{ps}/online") == "1":
                return True
        except OSError:
            continue
    return False


def get() -> int:
    return int(read(CONS))


def put(v: int) -> None:
    with open(CONS, "w") as f:
        f.write(str(v))
    print(f"conservation_mode -> {v} (capacity {capacity()}%)", flush=True)


def stop(*_: object) -> None:
    sys.exit(0)


def main() -> None:
    signal.signal(signal.SIGTERM, stop)
    try:
        while True:
            cap = capacity()
            if plugged() and cap >= STOP:
                want = 1
            elif cap <= START:
                want = 0
            else:
                want = get()
            if want != get():
                put(want)
            time.sleep(POLL)
    finally:
        if get() != 0:
            put(0)


main()