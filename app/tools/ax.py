#!/usr/bin/env python3
# Drive the real Sidekick app through cua-driver by accessibility name (T6 S7 test + S5–S7 captures).
# ax.py <pid> <window-title> tree | press <label> [n] | type <field-label|#n> <text> | shot <file>
import json, subprocess, sys
def call(tool, args): return json.loads(subprocess.run(["cua-driver", "call", tool, json.dumps(args)], capture_output=True, text=True, check=True).stdout or "{}")
pid, title, cmd = int(sys.argv[1]), sys.argv[2], sys.argv[3]
wins = call("list_windows", {"pid": pid})["windows"]
w = next(w for w in wins if w.get("is_on_screen") and ((w.get("title") or "") == title or (title == "*" and w["bounds"]["width"] > 400)))
def snap(shot=None):
    a = {"pid": pid, "window_id": w["window_id"]}
    if shot: a["screenshot_out_file"] = shot
    return call("get_window_state", a)
def name(e): return e.get("title") or e.get("label") or e.get("description") or ""
d = snap(sys.argv[4] if cmd == "shot" else None)
els = [e for e in d["elements"] if not e.get("role", "").startswith("AXMenu")]
if cmd in ("tree", "shot"):
    for e in els: print(e["element_index"], e["role"], repr(name(e))[:60], repr(e.get("value") or "")[:40])
elif cmd == "press":
    k = sys.argv[4]
    hits = [e for e in els if (k.startswith("#") and e["element_index"] == int(k[1:])) or name(e) == k]
    e = hits[int(sys.argv[5]) if len(sys.argv) > 5 else 0]
    print(call("click", {"pid": pid, "window_id": w["window_id"], "element_index": e["element_index"], "snapshot_id": d["snapshot_id"]}).get("effect", "ok"))
elif cmd == "type":
    k = sys.argv[4]
    e = next(e for e in els if (k.startswith("#") and e["element_index"] == int(k[1:])) or (e["role"] in ("AXTextField", "AXComboBox") and name(e) == k))
    # set_value writes AXValue but SwiftUI's binding never hears it; type_text goes through the text system like typing
    call("type_text", {"pid": pid, "window_id": w["window_id"], "element_index": e["element_index"], "snapshot_id": d["snapshot_id"], "text": sys.argv[5]})
    print("typed", e["element_index"])
