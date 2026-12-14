#!/usr/bin/env python3
import datetime, fcntl, json, os, pathlib, subprocess, sys, time
home = pathlib.Path.home()
def run(args, **kw):
    return subprocess.run(args, check=True, **kw)
def ipc(method, *args):
    subprocess.run(['quickshell', 'ipc', '-p', str(home/'.config/quickshell/shell.qml'), 'call', 'screenshot', method, *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
mode = sys.argv[1] if len(sys.argv)>1 else 'region'
delay = int(sys.argv[2]) if len(sys.argv)>2 else 0
cursor = len(sys.argv)>3 and sys.argv[3]=='true'
monitor = sys.argv[4] if len(sys.argv)>4 else ''
lock = open(pathlib.Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / 'pixel-screenshot.lock', 'w')
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit(0)
path = None
try:
    ipc("close")
    time.sleep(.35 + max(0, min(delay, 10)))
    args = ['grim'] + (['-c'] if cursor else [])
    if mode in ('region', 'window'):
        color = '#ffffff'
        try:
            color = json.loads((home/'.config/quickshell/theme/colors.json').read_text()).get('primary', color)
        except (OSError, ValueError):
            pass
        select = ['slurp', '-d', '-w', '2', '-c', color, '-b', '#00000060']
        boxes = ''
        if mode == 'window':
            monitors = json.loads(subprocess.check_output(['hyprctl','-j','monitors']))
            workspaces = {m['activeWorkspace']['id'] for m in monitors}
            workspaces.update(m.get('specialWorkspace',{}).get('id',0) for m in monitors)
            clients = json.loads(subprocess.check_output(['hyprctl','-j','clients']))
            boxes = '\n'.join(f"{c['at'][0]},{c['at'][1]} {c['size'][0]}x{c['size'][1]}" for c in clients if c.get('mapped') and not c.get('hidden') and c['workspace']['id'] in workspaces)
            if not boxes:
                raise RuntimeError('No visible windows to capture')
            select += ['-r']
        result = subprocess.run(select, input=boxes, text=True, capture_output=True)
        if result.returncode or not result.stdout.strip():
            ipc('cancelled'); sys.exit(0)
        args += ['-g', result.stdout.strip()]
    elif mode == 'monitor':
        if not monitor:
            monitor = next(m['name'] for m in json.loads(subprocess.check_output(['hyprctl','-j','monitors'])) if m.get('focused'))
        args += ['-o', monitor]
    elif mode != 'fullscreen':
        raise RuntimeError('Unknown capture mode')
    directory = home/'Pictures/Screenshots'
    directory.mkdir(parents=True, exist_ok=True)
    path = directory / ('Screenshot_' + datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f') + '.png')
    run(args + [str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    ipc('preview', str(path))
    print(path)
except Exception as error:
    if path and path.exists(): path.unlink()
    ipc('failed', str(error))
    sys.exit(1)
