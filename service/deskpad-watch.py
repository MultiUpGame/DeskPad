# DeskPad watcher: читає геймпад паралельно з makima (без захоплення) і робить те, що makima не вміє:
#  - стіки: правий = курсор, лівий = прокрутка; поки тримаєш LT, лівий теж рухає курсор
#    (кругова мертва зона, плавна крива, без «прилипання» до осей)
#  - підказка внизу екрана, поки тримаєш Xbox або LT (плагін DeskPad)
#  - Xbox + View утримати 1 с -> ігровий режим вкл/викл
#  - синхронізує розкладку віртуальної клавіатури makima з основною (щоб не перемикало на англійську)
import glob, json, math, os, re, select, socket, subprocess, time, tomllib
from evdev import InputDevice, UInput, ecodes as e

HOME = os.path.expanduser("~")
CONF_GLOB = f"{HOME}/.config/makima/*.toml"
HINT_DELAY, GAME_HOLD, LT_ON, TICK = 0.18, 1.0, 300, 0.008

def log(*a): print(*a, flush=True)

def shell(*args):
    subprocess.Popen(["omarchy-shell", "deskpad", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def makima_active():
    return subprocess.run(["systemctl", "--user", "is-active", "-q", "makima"]).returncode == 0

class Model:
    """DeskPad's own model (~/.config/deskpad/settings.json): layer modifiers, view button, stick roles."""
    PATH = f"{HOME}/.config/deskpad/settings.json"
    def __init__(self): self.mtime, self.v = None, {}
    def get(self):
        try:
            m = os.path.getmtime(self.PATH)
            if m != self.mtime:
                self.v = json.load(open(self.PATH)); self.mtime = m
        except Exception:
            pass
        return self.v
    def layer(self, name, default):
        return (self.get().get("layers") or {}).get(name, default)
    def view(self):
        base = (self.get().get("bindings") or {}).get("base") or {}
        return next((b for b, a in base.items() if a == "cheatsheet"), "BTN_SELECT")
    def stick(self, name, default):
        return (self.get().get("sticks") or {}).get(name, default)

class Settings:
    def __init__(self): self.path, self.mtime, self.v = None, 0, {}
    def get(self):
        paths = [p for p in sorted(glob.glob(CONF_GLOB)) if "::" not in os.path.basename(p)]
        if paths:
            p = paths[0]; m = os.path.getmtime(p)
            if p != self.path or m != self.mtime:
                try: self.v = tomllib.load(open(p, "rb")).get("settings", {})
                except Exception: pass
                self.path, self.mtime = p, m
        return self.v
    def num(self, key, default):
        try: return float(self.get().get(key, default))
        except (TypeError, ValueError): return default

# ---- розкладка: віртуальні клавіатури makima йдуть за основною ----
def hypr(*args):
    return subprocess.run(["hyprctl", *args], capture_output=True, text=True).stdout

def sync_layout():
    try:
        kbs = json.loads(hypr("devices", "-j"))["keyboards"]
    except Exception:
        return
    main = next((k for k in kbs if k.get("main")), None)
    if not main: return
    idx = main.get("active_layout_index", 0)
    for k in kbs:
        if k["name"].startswith("makima") and k.get("active_layout_index") != idx:
            hypr("switchxkblayout", k["name"], str(idx))

def layout_socket():
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    rt = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.connect(f"{rt}/hypr/{sig}/.socket2.sock"); s.setblocking(False)
        return s
    except OSError:
        return None

def make_pointer():
    cap = {e.EV_REL: [e.REL_X, e.REL_Y, e.REL_WHEEL, e.REL_HWHEEL, e.REL_WHEEL_HI_RES, e.REL_HWHEEL_HI_RES],
           e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT, e.BTN_MIDDLE]}
    return UInput(cap, name="DeskPad Sticks")

def stick_vec(x, y, dz):
    """нормований вектор після кругової мертвої зони і кривої (0..1)"""
    nx, ny = x / 32768.0, y / 32768.0
    m = math.hypot(nx, ny)
    if m <= dz: return 0.0, 0.0
    m2 = min(1.0, (m - dz) / (1 - dz))
    k = (m2 ** 2.2) / m
    return nx * k, ny * k

def code_of(name):
    return getattr(e, name, None)

def is_held(name, held, axes):
    """модифікатор може бути кнопкою або курком (ABS_Z / ABS_RZ)"""
    if name in ("ABS_Z", "ABS_RZ"):
        return axes.get(code_of(name), 0) > LT_ON
    if name.startswith("BTN_DPAD_"):
        hx, hy = axes.get(e.ABS_HAT0X, 0), axes.get(e.ABS_HAT0Y, 0)
        return {"BTN_DPAD_UP": hy < 0, "BTN_DPAD_DOWN": hy > 0, "BTN_DPAD_LEFT": hx < 0, "BTN_DPAD_RIGHT": hx > 0}[name]
    return code_of(name) in held

def run(dev, ui, sock, cfg, model):
    held, axes, lt = set(), {}, False
    shown, since, combo_since, combo_done = "none", {}, None, False
    acc = {"x": 0.0, "y": 0.0, "w": 0.0, "h": 0.0}
    active, active_at, last = True, 0.0, time.monotonic()
    sync_layout()
    while True:
        fds = [dev.fd] + ([sock] if sock else [])
        r, _, _ = select.select(fds, [], [], TICK)
        if sock in r:
            try:
                data = sock.recv(65536).decode(errors="ignore")
                if "activelayout>>" in data: sync_layout()
            except BlockingIOError: pass
            except OSError: sock = None
        if dev.fd in r:
            for ev in dev.read():
                if ev.type == e.EV_KEY:
                    if ev.code == e.BTN_MODE: log("Xbox", "press" if ev.value else "release")
                    if ev.value: held.add(ev.code); since.setdefault(ev.code, time.monotonic())
                    else: held.discard(ev.code); since.pop(ev.code, None)
                elif ev.type == e.EV_ABS:
                    axes[ev.code] = ev.value
        now = time.monotonic(); dt = min(0.05, now - last); last = now
        lt_name, xbox_name, view_name = model.layer("lt", "ABS_Z"), model.layer("xbox", "BTN_MODE"), model.view()
        now_lt, now_x = is_held(lt_name, held, axes), is_held(xbox_name, held, axes)
        if now_lt and not lt: since["LT"] = now
        if not now_lt: since.pop("LT", None)
        lt = now_lt
        if now_x: since.setdefault("XBOX", now)
        else: since.pop("XBOX", None)
        if now - active_at > 1.0:
            active, active_at = makima_active(), now
        # ігровий режим
        if now_x and is_held(view_name, held, axes):
            combo_since = combo_since or now
            if not combo_done and now - combo_since >= GAME_HOLD:
                combo_done = True
                subprocess.Popen([f"{HOME}/.local/bin/gamepad-mode", "off" if active else "on"])
                active_at = 0
        else:
            combo_since, combo_done = None, False
        # підказка
        want = "none"
        if active:
            if now_x and now - since.get("XBOX", now) >= HINT_DELAY: want = "xbox"
            elif lt and now - since.get("LT", now) >= HINT_DELAY: want = "lt"
        if want != shown:
            shell("hint", want); shown = want
        if not active:
            continue
        # стіки
        rs = cfg.num("RSTICK_SENSITIVITY", 16); ls = cfg.num("LSTICK_SENSITIVITY", 8)
        rdz = cfg.num("RSTICK_DEADZONE", 15) / 128; ldz = cfg.num("LSTICK_DEADZONE", 12) / 128
        rv = stick_vec(axes.get(e.ABS_RX, 0), axes.get(e.ABS_RY, 0), rdz)
        lv = stick_vec(axes.get(e.ABS_X, 0), axes.get(e.ABS_Y, 0), ldz)
        roles = {"R": model.stick("RSTICK", "cursor"), "L": model.stick("LSTICK", "scroll")}
        if lt: roles["L"] = "cursor"                       # режим вікна: лівий стік теж курсор
        cx = cy = lx = ly = 0.0
        for side, v in (("R", rv), ("L", lv)):
            if roles[side] == "cursor": cx += v[0]; cy += v[1]
            elif roles[side] == "scroll": lx += v[0]; ly += v[1]
        speed = 32000.0 / max(1, rs)                       # px/s при повному нахилі
        acc["x"] += cx * speed * dt
        acc["y"] += cy * speed * dt
        wheel = 2400.0 / max(1, ls)                        # одиниць hi-res (120 = 1 клік) за ... с
        acc["w"] += -ly * wheel * dt * 120 / 10
        acc["h"] += lx * wheel * dt * 120 / 10
        out = False
        for k, code in (("x", e.REL_X), ("y", e.REL_Y)):
            n = int(acc[k])
            if n: ui.write(e.EV_REL, code, n); acc[k] -= n; out = True
        for k, hi, lo in (("w", e.REL_WHEEL_HI_RES, e.REL_WHEEL), ("h", e.REL_HWHEEL_HI_RES, e.REL_HWHEEL)):
            n = int(acc[k])
            if n:
                ui.write(e.EV_REL, hi, n); out = True
                acc[k + "lo"] = acc.get(k + "lo", 0) + n
                notches = int(acc[k + "lo"] / 120)
                if notches: ui.write(e.EV_REL, lo, notches); acc[k + "lo"] -= notches * 120
                acc[k] -= n
        if not (lx or ly): acc["w"] = acc["h"] = 0.0
        if out: ui.syn()

cfg = Settings()
model = Model()
ui = make_pointer()
while True:
    devs = [os.environ["DESKPAD_DEV"]] if os.environ.get("DESKPAD_DEV") else glob.glob("/dev/input/by-id/*-event-joystick")
    if not devs:
        time.sleep(2); continue
    try:
        log("pad:", devs[0])
        run(InputDevice(devs[0]), ui, layout_socket(), cfg, model)
    except OSError as err:
        log("pad lost:", err); shell("hint", "none"); time.sleep(2)
