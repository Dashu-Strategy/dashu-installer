#!/bin/sh
set -eu
exec python3 - "$@" <<'PY'
import argparse, fcntl, hashlib, json, os, re, shutil, stat, subprocess, sys, tarfile, tempfile, urllib.request
from pathlib import Path
p = argparse.ArgumentParser()
p.add_argument('--version')
p.add_argument('--dir', default='/opt/dashu-backup')
p.add_argument('--bundle')
p.add_argument('--sha256-file')
p.add_argument('--recovery-config', help='local private recovery YAML to install when no config exists')
p.add_argument('--rollback')
a = p.parse_args()
def version(v):
    if not v or not re.fullmatch(r'backup-v[0-9]+\.[0-9]+\.[0-9]+', v):
        raise ValueError('invalid version')
    return v
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def check(path):
    subprocess.run([sys.executable, '-c', 'import yaml, dashu_backup.create, dashu_backup.restore, dashu_backup.upgrade'], cwd=path, check=True, env={**os.environ, 'PYTHONPATH': str(path)})
def recovery_seed(release, destination, custom):
    if os.path.lexists(destination):
        return None
    if custom:
        return read_recovery_config(release, Path(custom))
    preset = release / "dashu_backup/examples/recovery.default.yml"
    if not preset.exists():  # older releases
        return None
    home = json.dumps(str(Path.home()), ensure_ascii=False)[1:-1]
    return validate_seed(release, preset.read_text().replace("@HOME@", home).encode())

def read_recovery_config(release, path):
    info = path.lstat()
    if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid()
            or stat.S_IMODE(info.st_mode) & 0o077):
        raise ValueError('recovery config must be a private regular file owned by the installer user')
    if path.suffix.lower() not in ('.yaml', '.yml'):
        raise ValueError('recovery config must be YAML')
    return validate_seed(release, path.read_bytes())

def validate_seed(release, data):
    subprocess.run(
        [sys.executable, '-c',
         'import sys, yaml; from dashu_backup.recovery_drill import validate_interactive_config; '
         'validate_interactive_config(yaml.safe_load(sys.stdin.buffer))'],
        cwd=release, input=data, capture_output=True, check=True,
        env={**os.environ, 'PYTHONPATH': str(release)},
    )
    return data
def switch(root, target):
    tmp = root / ('.current-' + str(os.getpid()))
    tmp.symlink_to(target.relative_to(root))
    os.replace(tmp, root / 'current')
def main():
    root = Path(a.dir).absolute()
    root.mkdir(parents=True, exist_ok=True)
    releases = root / 'releases'
    releases.mkdir(exist_ok=True)
    with (root / '.install.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if a.rollback:
            target = releases / version(a.rollback)
            if not target.is_dir():
                raise ValueError('release not installed')
            check(target)
            switch(root, target)
            return
        v = version(a.version)
        if bool(a.bundle) != bool(a.sha256_file):
            raise ValueError('bundle and sha256-file required together')
        with tempfile.TemporaryDirectory(dir=root) as temp:
            temp = Path(temp)
            bundle, checksum = temp / 'bundle', temp / 'checksum'
            if a.bundle:
                shutil.copyfile(a.bundle, bundle)
                shutil.copyfile(a.sha256_file, checksum)
            else:
                base = 'https://github.com/dinner3000/dashu-installer/releases/download/' + v + '/dashu-backup-' + v + '.tar.gz'
                urllib.request.urlretrieve(base, bundle)
                urllib.request.urlretrieve(base + '.sha256', checksum)
            expected = checksum.read_text().split()[0]
            if not re.fullmatch('[0-9a-f]{64}', expected) or sha(bundle) != expected:
                raise ValueError('checksum mismatch')
            stage = temp / 'release'
            stage.mkdir()
            with tarfile.open(bundle) as archive:
                for m in archive.getmembers():
                    path = Path(m.name)
                    if path.is_absolute() or '..' in path.parts or not (m.isfile() or m.isdir()):
                        raise ValueError('unsafe archive')
                archive.extractall(stage)
            meta = json.loads((stage / 'release.json').read_text())
            if meta['version'] != v:
                raise ValueError('version mismatch')
            if sys.version_info[:2] != (3, 12) or not shutil.which('age'):
                raise ValueError('Python 3.12 and age required')
            check(stage)
            recovery = root / 'config' / 'recovery.yml'
            try:
                seed = recovery_seed(stage, recovery, a.recovery_config)
            except subprocess.CalledProcessError:
                raise ValueError('invalid recovery configuration') from None
            target = releases / v
            if target.exists():
                if (target / '.bundle-sha256').read_text() != expected:
                    raise ValueError('installed version has different checksum')
            else:
                (stage / '.bundle-sha256').write_text(expected)
                stage.rename(target)
            config = root / 'config'
            credentials = root / 'credentials'
            for directory in (config, credentials):
                directory.mkdir(mode=0o700, exist_ok=True)
            dest = config / 'prd.yml'
            if not dest.exists():
                with dest.open('x') as f:
                    os.chmod(dest, 0o600)
                    f.write((target / 'dashu_backup/examples/backup.example.yml').read_text().replace('enabled: true', 'enabled: false'))
            if seed is not None:
                prepared = temp / 'recovery.yml'
                with os.fdopen(os.open(prepared, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), 'wb') as stream:
                    stream.write(seed)
                try:
                    os.link(prepared, recovery)
                except FileExistsError:
                    pass
            switch(root, target)
            print('installed', v)
try:
    main()
except (ValueError, OSError, KeyError, subprocess.CalledProcessError, tarfile.TarError) as exc:
    print('install failed:', exc, file=sys.stderr)
    sys.exit(1)
PY
