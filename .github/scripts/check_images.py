# Checks that the images and sprites that Reforged's scripts name exist, with the same upper and lower case.
# The game reports a missing one only when it is shown. Run it in the repo root: python .github/scripts/check_images.py
# New files count as soon as they are added to git.
#
# Known are the images in gfx/, the sprites in unpacked_brushes/ and those of the vanilla game in vanilla_names.txt.
# It always checks all scripts, since a renamed or deleted image breaks scripts that did not change.
# If a name is put together from several strings, only its start or its end is checked. Names that vanilla code
# puts together are not checked, for example the icons and sprites of armor from its VariantString.
#
# If a report is wrong, put this at the end of the line: // check-images: ignore
import pathlib
import re
import subprocess
import sys
import xml.etree.ElementTree

IGNORE = re.compile(r'//\s*check-images:\s*ignore\b')
# Strings are matched too, so that a // or /* inside them is not taken for a comment
STRING_OR_COMMENT = re.compile(r'''@"(?:[^"]|"")*"|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])'|//[^\n]*|/\*.*?\*/''', re.DOTALL)

IMAGE = re.compile(r'[\w/.-]*\.png(?!\w)', re.IGNORECASE)
# The fields with the path of an image, for example: this.m.IconDisabled = "skills/rf_command_skill_sw.png"
ICON = re.compile(r'\b(?!\w*(?:ArmamentIcon|DropIcon)\b)(?:\w*Icon(?:Disabled|Large|Empty|LargeEmpty)?|icon)\s*(?:=|<-)\s*"([^"]+)"(\s*\+)?')
# The fields and functions with the name of a sprite, for example: this.m.Overlay = "rf_command_effect"
SPRITE = re.compile(r'''
    (?: \b (?: \w*(?:Overlay|IconMini|ArmamentIcon|DropIcon|Figure|TacticalBase|Brush|BrushName|brushName) | Sprite\w* | Body | Base ) \s*(?:=|<-)
      | \b (?: setBrush | setDecal | spawnIcon | spawnDetail | spawnIconEffect | spawnProjectileEffect | spawnSpriteEffect | raiseRootsFromGround ) \s*\(
    ) \s* "([^"]+)" (\s*\+)?''', re.VERBOSE)

# Where the game looks for an image. Items leave out ui/items/.
FOLDERS = 'gfx/', 'gfx/ui/items/'


def code_lines(text):
    """Yields the number and code of each line, without comments and ignored lines"""
    ignored = {number for number, line in enumerate(text.split('\n'), 1) if IGNORE.search(line)}

    def remove_comment(match):
        token = match.group()
        return '\n' * token.count('\n') if token.startswith(('//', '/*')) else token

    for number, line in enumerate(STRING_OR_COMMENT.sub(remove_comment, text).split('\n'), 1):
        if number not in ignored:
            yield number, line


def strip_start(path):
    """Removes what can stand before the folders in gfx/, for example coui://gfx/ or a leading slash"""
    start, found, rest = path.rpartition('gfx/')
    return rest if found and (not start or start.endswith('/')) else path.lstrip('/')


def has_image(images, path):
    return any(folder + strip_start(path) in images for folder in FOLDERS)


def find_problems(text, images, sprites):
    """Yields the line number and a message for each name that is wrong, or None for each that is right"""
    for number, line in code_lines(text):
        for match in IMAGE.finditer(line):
            path = match.group()
            before = line[:match.start()]
            if before.endswith('%'):
                continue # a placeholder like %s, whose letter is not part of the path
            if '/' not in path or re.search(r'\+\s*"$', before):
                exists = any(image.endswith(path) for image in images)
                yield number, None if exists else f'no image ends with {path}'
            else:
                yield number, None if has_image(images, path) else f'the image {path} does not exist'

        for match in ICON.finditer(line):
            path, is_start = match.groups()
            if '/' not in path:
                yield number, f'the icon {path} is not a path, it has no /'
            elif is_start:
                starts = tuple(folder + strip_start(path) for folder in FOLDERS)
                exists = any(image.startswith(starts) for image in images)
                yield number, None if exists else f'no image starts with {path}'
            elif not path.lower().endswith('.png'):
                yield number, f'the icon {path} does not end in .png'

        for match in SPRITE.finditer(line):
            name, is_start = match.groups()
            if '/' in name or name.lower().endswith('.png'):
                yield number, f'{name} must be the name of a sprite, without a / or .png'
            elif is_start:
                exists = any(sprite.startswith(name) for sprite in sprites)
                yield number, None if exists else f'no sprite starts with {name}'
            else:
                yield number, None if name in sprites else f'the sprite {name} does not exist'


def read_vanilla_names():
    """The images and the sprites of the vanilla game. Only images have a / in their name."""
    lines = pathlib.Path(__file__).with_name('vanilla_names.txt').read_text(encoding='utf-8').splitlines()
    names = {line for line in lines if line and not line.startswith('#')}
    images = {name for name in names if '/' in name}
    return images, names - images


def read_sprites(metadata):
    """The names of the sprites in the text of a metadata.xml, and how many have none"""
    names = [sprite.get('id') for sprite in xml.etree.ElementTree.fromstring(metadata).iter('sprite')]
    return {name for name in names if name}, sum(not name for name in names)


def git_files(*patterns):
    # Git knows the exact case of the names, and also lists files that are not checked out
    output = subprocess.run(['git', 'ls-files', '-z', '--', *patterns], check=True, capture_output=True).stdout
    return [name for name in output.decode('utf-8').split('\0') if name]


def main():
    checked = 0
    wrong = 0

    def report(file, line, message):
        nonlocal wrong
        wrong += 1
        print(f'::error file={file},line={line}::{file}:{line}: {message}')

    images, sprites = read_vanilla_names()
    images.update(git_files('gfx'))
    for file in git_files('unpacked_brushes/*/metadata.xml'):
        names, nameless = read_sprites(pathlib.Path(file).read_bytes())
        sprites |= names
        if nameless:
            report(file, 1, f'{nameless} <sprite> without an id')

    for file in git_files('*.nut'):
        text = pathlib.Path(file).read_text(encoding='utf-8', errors='replace')
        for line, problem in find_problems(text, images, sprites):
            checked += 1
            if problem:
                report(file, line, problem)
    print(f'{checked} names of images and sprites checked, {wrong} wrong')
    if not checked:
        sys.exit('Found no names. Something is wrong with this check.')
    return 1 if wrong else 0


if __name__ == '__main__':
    sys.exit(main())
