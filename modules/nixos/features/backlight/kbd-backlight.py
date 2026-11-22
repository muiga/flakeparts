"""Keyboard backlight: idle timeout + day/night level, respecting manual changes."""

import asyncio
import datetime
import glob
import os
import time

import evdev  # pyright: ignore[reportMissingImports]
from evdev import ecodes as e  # pyright: ignore[reportMissingImports]

IDLE_SECONDS = int(os.environ.get("IDLE_SECONDS", "30"))
DAY_START = int(os.environ.get("DAY_START_HOUR", "7"))
NIGHT_START = int(os.environ.get("NIGHT_START_HOUR", "19"))

LED = glob.glob("/sys/class/leds/*kbd_backlight*")[0]
with open(f"{LED}/max_brightness") as f:
    MAX = int(f.read())
LEVEL = {"day": MAX, "night": max(1, round(MAX / 2))}


def get() -> int:
    with open(f"{LED}/brightness") as f:
        return int(f.read())


def put(v: int) -> None:
    with open(f"{LED}/brightness", "w") as f:
        f.write(str(v))
    st["expected"] = v


def period() -> str:
    h = datetime.datetime.now().hour
    return "day" if DAY_START <= h < NIGHT_START else "night"


st = {
    "last": time.monotonic(),
    "idle_off": False,  # True only when WE turned it off
    "saved": 0,
    "expected": get(),
    "period": period(),
    "prev": get(),  # brightness at the previous tick (pre-suspend level)
    "offset": time.clock_gettime(time.CLOCK_BOOTTIME) - time.monotonic(),
}


def on_activity() -> None:
    st["last"] = time.monotonic()
    if st["idle_off"]:
        st["idle_off"] = False
        if get() == 0:  # still off -> restore; if nonzero, user changed it
            put(st["saved"])


def wake() -> None:
    """Resume from suspend or lid opened: bring back the previous level."""
    st["last"] = time.monotonic()
    if st["idle_off"]:
        on_activity()  # restores the saved level if still off
    elif get() == 0 and st["prev"] > 0:  # it was on before; manual off stays off
        put(st["prev"])


def tick() -> None:
    # CLOCK_BOOTTIME counts suspend time, monotonic doesn't: a jump means we slept.
    offset = time.clock_gettime(time.CLOCK_BOOTTIME) - time.monotonic()
    if offset - st["offset"] > 2:
        wake()
    st["offset"] = offset
    cur = get()
    p = period()
    if st["idle_off"]:
        if cur != 0:  # user changed it while idle (e.g. Fn key)
            st["idle_off"] = False
            st["expected"] = cur
        elif p != st["period"]:
            st["saved"] = LEVEL[p]
    else:
        if cur != st["expected"]:  # manual change: leave it alone
            st["expected"] = cur
        if p != st["period"] and cur != 0:  # period flip; manual "off" stays off
            put(LEVEL[p])
            cur = LEVEL[p]
        if cur > 0 and time.monotonic() - st["last"] >= IDLE_SECONDS:
            st["saved"] = cur
            st["idle_off"] = True
            put(0)
    st["period"] = p
    st["prev"] = get()


def wanted(d: evdev.InputDevice) -> bool:
    c = d.capabilities()
    keys = c.get(e.EV_KEY, [])
    return (
        e.KEY_A in keys
        or e.BTN_LEFT in keys
        or e.BTN_TOUCH in keys
        or e.EV_REL in c
        or e.SW_LID in c.get(e.EV_SW, [])
    )


async def watch(dev: evdev.InputDevice) -> None:
    try:
        async for ev in dev.async_read_loop():
            if ev.type in (e.EV_KEY, e.EV_REL, e.EV_ABS):
                on_activity()
            elif ev.type == e.EV_SW and ev.code == e.SW_LID and ev.value == 0:
                wake()  # lid opened
    except OSError:
        pass  # unplugged


async def main() -> None:
    tasks: dict[str, asyncio.Task] = {}
    if get() > 0:
        put(LEVEL[st["period"]])
    while True:
        for path in evdev.list_devices():
            t = tasks.get(path)
            if t is None or t.done():
                try:
                    d = evdev.InputDevice(path)
                    if wanted(d):
                        tasks[path] = asyncio.create_task(watch(d))
                except OSError:
                    pass
        for _ in range(10):
            tick()
            await asyncio.sleep(1)


asyncio.run(main())
