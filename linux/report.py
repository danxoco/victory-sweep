#!/usr/bin/env python3
"""victory-sweep: turn a sweep folder into a table.

usage: report.py RESULTS_FOLDER [VICTORY_FOLDER]

Reads RESULTS_FOLDER/runs.tsv (one line per run: number, rt|nort, label,
settings, log file, exit code), each run's bench_stats.txt and its game log,
and writes results.md (ready to paste on Reddit or GitHub) and results.csv.
"""
import csv, os, platform, re, statistics, subprocess, sys

ANSI = re.compile(r'\x1b\[[0-9;]*m')
IN_WORLD_DRAWS = 2000   # fewer draw calls than this = menu or loading screen


def sh(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=10).stdout.strip()
    except Exception:
        return ''


def parse_log(path):
    """What the game itself logged: the settings it really used and 5 s frame-rate samples."""
    r = {}
    fps, gen = [], []
    if not path or not os.path.isfile(path):
        return r
    for line in open(path, errors='replace'):
        if 'radv is not' in line:
            continue
        line = ANSI.sub('', line)
        if 'stats: frame ' in line:
            d = dict(re.findall(r'(\w+)=([\d.]+)', line))
            if float(d.get('draws', 0)) >= IN_WORLD_DRAWS:
                fps.append(float(d.get('fps', 0)))
        elif 'stats: fg_direct' in line:
            m = re.search(r'gen=([\d.]+)', line)
            if m:
                gen.append(float(m.group(1)))
        elif 'fsr_4k: Selected' in line:
            m = re.search(r'preset="(\w+)".*expected_render=\[(\d+), (\d+)\] output=\[(\d+), (\d+)\]', line)
            if m:
                r['fsr'] = m.group(1)
                r['render'] = f'{m.group(2)}x{m.group(3)}'
                r['output'] = f'{m.group(4)}x{m.group(5)}'
        elif 'host D3D12 adapter' in line:
            m = re.search(r'adapter="([^"]+)".*vram_mb=(\d+)', line)
            if m:
                r['gpu'] = m.group(1)
                r['gpu_vram_gb'] = round(int(m.group(2)) / 1024)
        elif 'generator for the upscaled frames' in line:
            m = re.search(r'provider="([\d.]+)"', line)
            r['framegen'] = 'FSR ' + m.group(1)[:3] if m else 'on'
        elif 'frame generation (ML): active' in line:
            r['framegen'] = 'ML'
    if fps:
        s = sorted(fps)
        r['world_avg'] = round(statistics.mean(s), 1)
        r['world_low5'] = round(s[min(len(s) - 1, int(len(s) * .05))], 1)
        r['at_30'] = round(100 * sum(x >= 29 for x in s) / len(s))
        r['under_20'] = round(100 * sum(x < 20 for x in s) / len(s))
    g = [x for x in gen if x > 0]
    if g and r.get('framegen'):
        r['generated'] = round(statistics.mean(g), 1)
    return r


def parse_stats(path):
    d = {}
    if os.path.isfile(path):
        for line in open(path):
            k, _, v = line.strip().partition('=')
            if k:
                d[k] = v
    return d


def system(root, rows):
    cpu = ''
    try:
        for line in open('/proc/cpuinfo'):
            if line.startswith('model name'):
                cpu = line.split(':', 1)[1].strip()
                break
    except OSError:
        pass
    ram = ''
    try:
        kb = int(re.search(r'MemTotal:\s+(\d+)', open('/proc/meminfo').read()).group(1))
        ram = f'{round(kb / 1048576)} GB'
    except Exception:
        pass
    distro = ''
    try:
        distro = re.search(r'^PRETTY_NAME="?([^"\n]+)', open('/etc/os-release').read(), re.M).group(1)
    except Exception:
        pass
    gpu = next((r['gpu'] for r in rows if r.get('gpu')), '') or sh(
        r"lspci | sed -nE 's/.*(VGA compatible controller|3D controller): //p' | head -1")
    vram = next((r['gpu_vram_gb'] for r in rows if r.get('gpu_vram_gb')), '')
    build = sh(f"git -C '{root}' log -1 --format='%h (%cs)'") if root else ''
    return [
        ('CPU', cpu or platform.processor()),
        ('GPU', f'{gpu}, {vram} GB' if vram else gpu),
        ('RAM', ram),
        ('OS', f'{distro}, kernel {platform.release()}'.strip(', ')),
        ('VIctory-xmem', build or 'unknown'),
    ]


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    res = sys.argv[1].rstrip('/')
    root = sys.argv[2] if len(sys.argv) > 2 else ''
    rows = []
    for line in open(os.path.join(res, 'runs.tsv')):
        f = line.rstrip('\n').split('\t')
        if len(f) < 6:
            continue
        n, bench, label, settings, log, code = f[:6]
        r = dict(n=n, rt='on' if bench == 'rt' else 'off', label=label, settings=settings, exit=code)
        r.update(parse_stats(os.path.join(res, n, 'bench_stats.txt')))
        r.update(parse_log(log))
        r['framegen'] = r.get('framegen', 'off')
        rows.append(r)

    def score(r):
        try:
            return (float(r['average']), float(r.get('low_1pct', 0)))
        except (KeyError, ValueError):
            return (-1, -1)
    done = [r for r in rows if score(r)[0] > 0]
    best = max(done, key=score, default=None)

    cols = ['n', 'label', 'rt', 'fsr', 'render', 'output', 'framegen', 'average', 'low_1pct', 'lowest', 'highest',
            'world_avg', 'world_low5', 'at_30', 'under_20', 'generated', 'vram_gb', 'ram_gb', 'seconds', 'frames',
            'exit', 'settings']
    with open(os.path.join(res, 'results.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, cols, extrasaction='ignore')
        w.writeheader()
        w.writerows(rows)

    out = ['## victory-sweep results', '']
    for k, v in system(root, rows):
        if v:
            out.append(f'- **{k}:** {v}')
    out += ['', '| # | Settings | RT | Render -> output | Frame gen | Avg FPS | 1% low | VRAM |',
            '|---|---|---|---|---|---|---|---|']
    for r in rows:
        size = f"{r['render']} -> {r['output']} ({r['fsr']})" if r.get('render') else '-'
        if score(r)[0] > 0:
            avg = f"**{r['average']}**" if r is best else r['average']
            line = f"| {r['n']} | {r['label']} | {r['rt']} | {size} | {r['framegen']} | {avg} | {r.get('low_1pct', '-')} | {r.get('vram_gb', '-')} GB |"
        else:
            line = f"| {r['n']} | {r['label']} | {r['rt']} | {size} | {r['framegen']} | did not finish | - | - |"
        out.append(line)
    out.append('')
    if best:
        out.append(f"**Best on this PC: #{best['n']} {best['label']}** - {best['average']} FPS average, "
                   f"{best.get('low_1pct', '?')} FPS 1% low.")
        if best.get('settings'):
            out += ['', 'To keep it, put these lines in `run.conf`:', '', '```']
            out += [kv for kv in best['settings'].split()
                    if not kv.startswith(('VICTORY_BENCH', 'VICTORY_BVH_BUILDER='))]
            out.append('VICTORY_BVH_BUILDER=' + ('1' if best['rt'] == 'on' else '0'))
            out += ['```']
    out += ['', 'Avg FPS and 1% low are the game\'s own benchmark figures (first 60 s left out). '
            'Measured with [victory-sweep](https://github.com/danxoco/victory-sweep).', '']
    text = '\n'.join(out)
    open(os.path.join(res, 'results.md'), 'w').write(text)
    print(text)


main()
