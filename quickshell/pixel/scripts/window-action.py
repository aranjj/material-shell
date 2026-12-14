#!/usr/bin/env python3
"""Targeted titlebar actions and dock restore for Hyprland's Lua dispatchers."""
import json
import re
import subprocess
import sys

def query(command):
    return json.loads(subprocess.check_output(['hyprctl', command, '-j'], text=True))

def dispatch(expression):
    subprocess.run(['hyprctl', 'dispatch', expression], check=True, stdout=subprocess.DEVNULL)

action = sys.argv[1]
if action == 'restore-latest':
    minimized = [w for w in query('clients') if w.get('workspace', {}).get('name') == 'special:pixel-minimized']
    if not minimized:
        sys.exit(0)
    window = minimized[-1]
    address = window['address']
else:
    address = sys.argv[2] if len(sys.argv) > 2 else query('activewindow').get('address', '')
    if not re.fullmatch(r'0x[0-9a-fA-F]+', address):
        sys.exit(1)
    window = next((w for w in query('clients') if w['address'] == address), None)
if not window:
    sys.exit(0)
selector = json.dumps('address:' + address)
workspace = window['workspace']
if action == 'minimize':
    if workspace['id'] <= 0:
        sys.exit(0)
    for tag in window.get('tags', []):
        if re.fullmatch(r'pixel-minimized-from-\d+', tag):
            dispatch('hl.dsp.window.tag({tag=' + json.dumps('-' + tag) + ',window=' + selector + '})')
    dispatch('hl.dsp.window.tag({tag="+pixel-minimized-from-' + str(workspace['id']) + '",window=' + selector + '})')
    dispatch('hl.dsp.window.move({workspace="special:pixel-minimized",follow=false,window=' + selector + '})')
    dispatch('hl.dsp.focus({workspace=' + json.dumps(str(workspace['id'])) + '})')
elif action in ('activate', 'restore-latest'):
    if workspace['name'] == 'special:pixel-minimized':
        original = next((tag.rsplit('-', 1)[1] for tag in window.get('tags', []) if re.fullmatch(r'pixel-minimized-from-\d+', tag)), str(query('activeworkspace')['id']))
        for tag in window.get('tags', []):
            if re.fullmatch(r'pixel-minimized-from-\d+', tag):
                dispatch('hl.dsp.window.tag({tag=' + json.dumps('-' + tag) + ',window=' + selector + '})')
        dispatch('hl.dsp.window.move({workspace=' + json.dumps(original) + ',follow=true,window=' + selector + '})')
    dispatch('hl.dsp.focus({window=' + selector + '})')
    if window.get('floating'):
        dispatch('hl.dsp.window.alter_zorder({mode="top",window=' + selector + '})')
elif action == 'maximize':
    dispatch('hl.dsp.window.fullscreen({mode="maximized",action="toggle",window=' + selector + '})')
elif action == 'close':
    dispatch('hl.dsp.window.close({window=' + selector + '})')
elif action == 'tile':
    dispatch('hl.dsp.window.float({action="toggle",window=' + selector + '})')
