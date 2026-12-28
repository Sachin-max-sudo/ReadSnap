"""Stage third-party resources from local inputs, with no network or sign-in."""
import argparse
import gzip
import json
import shutil
import tarfile
import zipfile
from pathlib import Path

import onnx

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('target', choices=['macOS', 'Windows', 'Android'])
parser.add_argument('--models', type=Path, default=ROOT/'vendor/models')
parser.add_argument('--espeak', type=Path, default=ROOT/'vendor/espeak-ng-data')
parser.add_argument('--runtime', type=Path)
args = parser.parse_args()
runtime = args.runtime or ROOT/'vendor'/args.target
project = ROOT/args.target
data = {'Windows': project/'Data', 'macOS': project/'Support',
        'Android': project/'app/src/main/assets'}[args.target]
voices = data/('voices' if args.target == 'Android' else 'Voices')
licenses = data/('licenses' if args.target == 'Android' else 'Licenses')
if not (args.espeak/'phontab').is_file():
    parser.error('Missing eSpeak data. See docs/BUILD.md.')
voices.mkdir(exist_ok=True, parents=True)
licenses.mkdir(exist_ok=True, parents=True)
for f in (ROOT/'speech').iterdir():
    if f.suffix in ('.txt', '.tsv'):
        shutil.copyfile(f, voices/f.name)
for f in (ROOT/'macOS/Support/Licenses').glob('*'):
    if f.name != 'Voice-sources.txt' and args.target != 'macOS':
        shutil.copyfile(f, licenses/f.name)
shutil.copytree(args.espeak, voices/'espeak-ng-data', dirs_exist_ok=True)
for name in ['rohan', 'priyamvada', 'lessac']:
    locale = 'en_US' if name == 'lessac' else 'hi_IN'
    matches = list(args.models.rglob(f'{locale}-{name}-medium.onnx'))
    if len(matches) != 1:
        parser.error(f'Expected one {name} medium model in {args.models}')
    path = matches[0]
    config = json.loads(Path(str(path)+'.json').read_text(encoding='utf-8'))
    model = onnx.load(path, load_external_data=False)
    voice = config['espeak']['voice']
    onnx.helper.set_model_props(model, dict(
        model_type='vits', comment='piper', language=voice, voice=voice,
        sample_rate=str(config['audio']['sample_rate']), n_speakers=str(config['num_speakers']),
        has_espeak='1', add_blank='1', name=name, version='1', jieba='0'))
    onnx.save(model, voices/(name+'.onnx'))
    with (voices/(name+'.txt')).open('w', encoding='utf-8', newline='\n') as out:
        for symbol, ids in config['phoneme_id_map'].items():
            if len(ids) == 1 and len(symbol) == 1:
                print(symbol, ids[0], file=out)

if args.target == 'macOS':
    (data/'Frameworks').mkdir(exist_ok=True)
    for lib in ['libonnxruntime.dylib', 'libsherpa-onnx-c-api.dylib']:
        shutil.copy(runtime/lib, data/'Frameworks'/lib)
elif args.target == 'Android':
    shutil.copy(project/'Voice-sources.txt', licenses)
    (project/'app/libs').mkdir(exist_ok=True)
    shutil.copy(runtime/'sherpa.aar', project/'app/libs')
    files = sorted(f.relative_to(voices).as_posix() for f in (voices/'espeak-ng-data').rglob('*')
                   if f.is_file() and not f.name.startswith('.'))
    (voices/'phoneme-files.txt').write_text(''.join(f+'\n' for f in files), encoding='utf-8')
else:
    native = data/'Native'
    native.mkdir(exist_ok=True)
    (data/'tessdata').mkdir(exist_ok=True)
    for pattern in ['sherpa_onnx_core-1.13.8-*win_amd64.whl', 'msvc_runtime-*win_amd64.whl', 'tesseract.5.2.0.nupkg']:
        packages = list(runtime.glob(pattern))
        if len(packages) != 1:
            parser.error(f'Expected one {pattern} in {runtime}')
        with zipfile.ZipFile(packages[0]) as archive:
            for f in archive.namelist():
                if f.endswith('.dll') and f.startswith(('x64/', 'sherpa_onnx/lib/', 'msvc_')) and 'cxx-api' not in f:
                    if f.startswith('msvc_') and not Path(f).name.startswith(('msvcp', 'vcruntime', 'concrt', 'vcomp')):
                        continue
                    (native/Path(f).name).write_bytes(archive.read(f))
    for lang in ['eng', 'hin']:
        with tarfile.open(runtime/(lang+'.tgz')) as pkg:
            payload = pkg.extractfile(f'package/4.0.0_best_int/{lang}.traineddata.gz')
            (data/'tessdata'/(lang+'.traineddata')).write_bytes(gzip.decompress(payload.read()))
print('Local resources prepared for', args.target)
