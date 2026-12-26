# Writes vanilla_names.txt, which check_images.py uses to know the images and sprites of the vanilla game.
# It contains only names, no files of the game. Run it on Windows after a game update, with BBBuilder in the PATH:
#   python .github/scripts/list_vanilla_names.py
# or with the path of the BBBuilder folder as argument. The game's data folder is taken from BBBuilder's settings.
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree
import zipfile

TARGET = pathlib.Path(__file__).with_name('vanilla_names.txt')
HEADER = '# Names of the images and sprites in the vanilla game, written by list_vanilla_names.py. Names with a / are images.\n'


def find_builder():
    if len(sys.argv) > 1:
        return pathlib.Path(sys.argv[1])
    program = shutil.which('BBBuilder')
    if not program:
        sys.exit('BBBuilder is not in the PATH. Give the path of its folder as argument.')
    return pathlib.Path(program).parent


def list_sprites(bbrusher, brush, target):
    # The brush files are binary. bbrusher unpacks them into images and a metadata.xml with the names.
    result = subprocess.run([bbrusher, 'unpack', brush, target], capture_output=True, text=True, stdin=subprocess.DEVNULL)
    metadata = target / 'metadata.xml'
    if result.returncode or not metadata.exists():
        sys.exit(f'bbrusher could not unpack {brush.name}:\n{result.stdout}{result.stderr}')
    return {sprite.get('id') for sprite in xml.etree.ElementTree.parse(metadata).iter('sprite') if sprite.get('id')}


def main():
    tools = find_builder() / 'tools'
    data = pathlib.Path(json.loads((tools / 'config.json').read_text(encoding='utf-8-sig'))['GamePath'])
    archives = sorted(data.glob('data_*.dat')) # the game's own files; mods are .zip files
    if not archives:
        sys.exit(f'Found no data_*.dat in {data}.')

    images = set()
    sprites = set()
    with tempfile.TemporaryDirectory() as folder:
        folder = pathlib.Path(folder)
        # An archive can replace files of the ones before it, so everything is extracted first
        for archive in archives:
            print(f'Reading {archive.name}')
            with zipfile.ZipFile(archive) as content:
                names = content.namelist()
                images.update(name for name in names if name.startswith('gfx/') and name.endswith('.png'))
                sheets = [name for name in names if name.startswith('gfx/') and name.count('/') == 1 and name.endswith('.png')]
                content.extractall(folder, [name for name in names if name.endswith('.brush')] + sheets)
        brushes = sorted(folder.glob('brushes/*.brush'))
        for brush in brushes:
            print(f'Unpacking {brush.name}')
            sprites |= list_sprites(tools / 'bbrusher.exe', brush, folder / 'unpacked' / brush.stem)

    if not images or not sprites:
        sys.exit('Found no images or no sprites. The list was not changed.')
    text = HEADER + ''.join(f'{name}\n' for name in sorted(images) + sorted(sprites))
    with open(TARGET, 'w', encoding='utf-8', newline='\n') as file:
        file.write(text)
    print(f'{TARGET.name}: {len(images)} images and {len(sprites)} sprites from {len(brushes)} brushes')


if __name__ == '__main__':
    main()
