#!/bin/sh
set -eu
exec python3 - "$@" <<'PY'
import argparse, fcntl, hashlib, json, os, re, shutil, subprocess, sys, tarfile, tempfile, urllib.request
from pathlib import Path
p = argparse.ArgumentParser()
p.add_argument('--version')
p.add_argument('--dir', default='/opt/dashu-backup')
p.add_argument('--bundle')
p.add_argument('--sha256-file')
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
                base = 'https://github.com/Dashu-Strategy/dashu-installer/releases/download/' + v + '/dashu-backup-' + v + '.tar.gz'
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
            switch(root, target)
            print('installed', v)
try:
    main()
except (ValueError, OSError, KeyError, subprocess.CalledProcessError, tarfile.TarError) as exc:
    print('install failed:', exc, file=sys.stderr)
    sys.exit(1)
PY
