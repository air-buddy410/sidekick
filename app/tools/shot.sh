# shot <window-id> <out.png>: crop the window out of a desktop capture. get_window_state's own image is resampled by
# half a pixel (a 1 px line lands on 2-3 px), which hides edge colour and 1x symbol detail (review T19 B-1/B-3).
# The window must be frontmost and unobscured; the menu panel (layer 101) works too.
shot() {
  local b; b=$(cua-driver call list_windows "{\"pid\":$(pid)}" | python3 -c "import json,sys
w=[w for w in json.load(sys.stdin)['windows'] if w['window_id']==$1][0]['bounds'];print(int(w['x']),int(w['y']),int(w['width']),int(w['height']))")
  read -r x y w h <<<"$b"
  local d; d=$(mktemp -t shot).png
  cua-driver call get_desktop_state "{\"screenshot_out_file\":\"$d\"}" >/dev/null
  sips -c "$h" "$w" --cropOffset "$y" "$x" "$d" --out "$2" >/dev/null; rm -f "$d"
}
