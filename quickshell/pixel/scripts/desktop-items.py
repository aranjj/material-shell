#!/usr/bin/env python3
"""Desktop contents and non-destructive shortcut operations for the shell."""
import configparser
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

DESKTOP = Path.home() / 'Desktop'
STATE = Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state'))) / 'pixel-shell/desktop-items.json'

def hidden():
    try:
        return set(json.loads(STATE.read_text()).get('hidden', []))
    except (OSError, ValueError, TypeError):
        return set()

def save_hidden(items):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    temp = STATE.with_suffix('.tmp')
    temp.write_text(json.dumps({'hidden': sorted(items)}))
    temp.replace(STATE)

def entry(path):
    result = dict(path=str(path), name=path.name, icon='folder' if path.is_dir() else 'text-x-generic', kind='folder' if path.is_dir() else 'file')
    if path.suffix.lower() == '.desktop' and path.is_file():
        cfg = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            cfg.read(path, encoding='utf-8')
            section = cfg['Desktop Entry']
            result.update(name=section.get('Name', path.stem), icon=section.get('Icon', 'application-x-executable'), kind='app')
        except (configparser.Error, KeyError, UnicodeError):
            pass
    return result

def destination(name, source):
    target = DESKTOP / name
    if target.exists() or target.is_symlink():
        if target.resolve() == source.resolve():
            return target
        stem, suffix = Path(name).stem, Path(name).suffix
        for n in range(2, 10000):
            target = DESKTOP / f'{stem} ({n}){suffix}'
            if not target.exists() and not target.is_symlink():
                return target
        raise ValueError('No available shortcut name')
    return target

def pin_app(app_id):
    roots = [Path(os.environ.get('XDG_DATA_HOME', str(Path.home() / '.local/share')))]
    roots += [Path(p) for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p]
    roots += [Path.home() / '.local/share/flatpak/exports/share', Path('/var/lib/flatpak/exports/share')]
    wanted = app_id if app_id.endswith('.desktop') else app_id + '.desktop'
    for base in roots:
        apps = base / 'applications'
        if not apps.is_dir():
            continue
        for source in apps.rglob('*.desktop'):
            if str(source.relative_to(apps)).replace('/', '-') != wanted:
                continue
            target = DESKTOP / wanted
            if target.exists() or target.is_symlink():
                # Never replace a desktop item, even one with a matching app ID.
                if target.is_file() and target.read_bytes() == source.read_bytes():
                    return target
                target = destination(wanted, source)
            shutil.copyfile(source, target)
            target.chmod(target.stat().st_mode | 0o100)
            return target
    raise ValueError('Application launcher not found')

def main():
    DESKTOP.mkdir(parents=True, exist_ok=True)
    action = sys.argv[1] if len(sys.argv) > 1 else 'scan'
    if action == 'scan':
        excluded = hidden()
        return {'entries': [entry(p) for p in sorted(DESKTOP.iterdir(), key=lambda p: p.name.casefold()) if not p.name.startswith('.') and str(p) not in excluded]}
    if action == 'pin-app':
        path = pin_app(sys.argv[2])
        save_hidden(hidden() - {str(path)})
        return {'message': 'Pinned to Desktop'}
    if action == 'pin-folder':
        source = Path(sys.argv[2]).expanduser().resolve(strict=True)
        if not source.is_dir():
            raise ValueError('Choose a folder')
        path = source if source.parent == DESKTOP else destination(source.name, source)
        if path != source and not path.exists():
            path.symlink_to(source, target_is_directory=True)
        save_hidden(hidden() - {str(path)})
        return {'message': 'Folder pinned to Desktop'}
    if action == 'restore':
        save_hidden(set())
        return {'message': 'Desktop items restored'}
    path = Path(sys.argv[2])
    if path.parent != DESKTOP:
        raise ValueError('Item is outside Desktop')
    if action == 'hide':
        save_hidden(hidden() | {str(path)})
        return {'message': 'Hidden from the shell. Your file is still in Desktop.'}
    if action == 'trash':
        if not path.exists() and not path.is_symlink():
            raise ValueError('Item not found')
        r = subprocess.run(['gio', 'trash', str(path)], capture_output=True, text=True)
        if r.returncode != 0:
            raise ValueError((r.stderr or r.stdout or 'Could not move to Trash').strip())
        save_hidden(hidden() - {str(path)})
        return {'message': 'Moved to Trash'}
    if action == 'rename':
        new_name = (sys.argv[3] if len(sys.argv) > 3 else '').strip()
        if not new_name or '/' in new_name or new_name in ('.', '..'):
            raise ValueError('Invalid name')
        if path.suffix.lower() == '.desktop' and path.is_file():
            lines = path.read_text(encoding='utf-8').splitlines()
            out, replaced = [], False
            for ln in lines:
                if ln.startswith('Name=') and not replaced:
                    out.append('Name=' + new_name)
                    replaced = True
                else:
                    out.append(ln)
            if not replaced:
                out.append('Name=' + new_name)
            path.write_text('\n'.join(out) + '\n', encoding='utf-8')
            return {'message': 'Renamed'}
        target = DESKTOP / new_name
        if target.exists() or target.is_symlink():
            raise ValueError('An item with that name already exists')
        path.rename(target)
        h = hidden()
        if str(path) in h:
            save_hidden((h - {str(path)}) | {str(target)})
        return {'message': 'Renamed'}
    if action == 'open':
        if path.suffix.lower() == '.desktop':
            subprocess.Popen(['gio', 'launch', str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            subprocess.Popen(['xdg-open', str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {}
    raise ValueError('Unknown desktop action')

try:
    print(json.dumps(main()))
except Exception as error:
    print(json.dumps({'error': str(error)}))
    sys.exit(1)
