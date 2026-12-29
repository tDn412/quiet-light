"""Builds the editions of Quiet Light from src/.

    python tools/build.py [lite] [standard] [ultra] [rt] [super] [--dir OUT]   (all without a name)

Writes dist/<id>-<version>.hshader, the same bytes for the same sources. With --dir it writes plain folders to OUT
instead, for looking at what an edition really contains.

Sources hold lines for some editions only:

    //#if ultra rt        in .wgsl; `#if ultra rt` in pack.toml
    ...
    //#else
    ...
    //#end

They are cut here and not switched by a constant, because Horizon does costly work (copying the picture, remeshing the
world) for a name that merely stands in a pack's text, even in a comment. Comments are cut for the same reason.
"""
import hashlib, os, re, sys, tomllib, zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'src')
EDITIONS = ('lite', 'standard', 'ultra', 'rt', 'super')
MARK = re.compile(r'^\s*(?://)?#(if|else|end)\b\s*(.*)$')


def cut(text, edition, name):
    out, stack = [], []
    for n, line in enumerate(text.splitlines(), 1):
        m = MARK.match(line)
        if m:
            word, rest = m.group(1), m.group(2).split()
            if word == 'if':
                if not rest or set(rest) - set(EDITIONS):
                    sys.exit(f'{name}:{n}: unknown edition in "{line.strip()}"')
                # Super Ultra is RT and more: what is marked for `rt` is its too.
                stack.append(edition in rest or edition == 'super' and 'rt' in rest)
            elif not stack:
                sys.exit(f'{name}:{n}: {word} without if')
            elif word == 'else':
                stack[-1] = not stack[-1]
            else:
                stack.pop()
        elif all(stack):
            out.append(line)
    if stack:
        sys.exit(f'{name}: if without end')
    return '\n'.join(out) + '\n'


def strip_comments(text):
    text = re.sub(r'(^|\s)//.*$', '', text, flags=re.M)
    return re.sub(r'\n{3,}', '\n\n', text).lstrip('\n')


def files_of(manifest):
    """Every file the manifest names, as (kind, path)."""
    found = set()
    def walk(v):
        if isinstance(v, dict):
            for k, x in v.items():
                if k == 'file':
                    found.add(x)
                elif k in ('files', 'shared'):
                    found.update(x)
                else:
                    walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
    walk(manifest)
    return sorted(found)


def edition_files(edition):
    text = cut(open(os.path.join(SRC, 'pack.toml')).read(), edition, 'pack.toml')
    manifest = tomllib.loads(text)
    out = {'horizon-shaders.toml': text.encode()}
    for f in files_of(manifest):
        path = os.path.join(SRC, f)
        if f.endswith('.wgsl'):
            out[f] = strip_comments(cut(open(path).read(), edition, f)).encode()
        else:
            out[f] = open(path, 'rb').read()
    for f in ('README.md', 'LICENSE', 'icon.png'):
        out[f] = open(os.path.join(ROOT, f), 'rb').read()
    return manifest, out


def main():
    args = sys.argv[1:]
    folder = None
    if '--dir' in args:
        i = args.index('--dir')
        folder = args[i + 1]
        del args[i:i + 2]
    for edition in args or EDITIONS:
        if edition not in EDITIONS:
            sys.exit(f'no edition "{edition}": {", ".join(EDITIONS)}')
        manifest, files = edition_files(edition)
        if folder:
            for f, data in files.items():
                p = os.path.join(folder, edition, f)
                os.makedirs(os.path.dirname(p), exist_ok=True)
                open(p, 'wb').write(data)
            print(os.path.join(folder, edition))
            continue
        os.makedirs(os.path.join(ROOT, 'dist'), exist_ok=True)
        out = os.path.normpath(os.path.join(ROOT, 'dist', f'{manifest["id"]}-{manifest["version"]}.hshader'))
        with zipfile.ZipFile(out + '.part', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for f in sorted(files):
                info = zipfile.ZipInfo(f, (2026, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = 0o644 << 16
                z.writestr(info, files[f])
        os.replace(out + '.part', out)
        print(hashlib.sha256(open(out, 'rb').read()).hexdigest(), os.path.relpath(out))


if __name__ == '__main__':
    main()
