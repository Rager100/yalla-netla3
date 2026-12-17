"""Export platform icons from outly.svg using Inkscape 1.2+ (run from app/)."""
from pathlib import Path
import subprocess

OUT = Path(__file__).parent / 'icons'


def export(path, pixels, *options, inset=0, radius=0):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    svg = (OUT / 'outly.svg').read_text()
    if inset:
        svg = svg.replace('<g id="mark">', f'<g transform="translate({inset} {inset}) scale({1-2*inset/1024})">')
    if radius:
        svg = svg.replace('d="M0 0H1024V1024H0Z"', f'width="1024" height="1024" rx="{radius}"').replace('<path fill="url(#blue)"', '<rect fill="url(#blue)"')
    subprocess.run(['inkscape', '--pipe', '--export-area-page',
                    f'--export-width={pixels}', f'--export-filename={target}', *options], input=svg.encode(), check=True)


if __name__ == '__main__':
    rgb = '--export-png-color-mode=RGB_8'
    export('icon-1024.png', 1024, rgb)
    export('launch.png', 360, radius=224)
    for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
        export(f'android/mipmap-{density}/ic_launcher.png', size, rgb)
    export('web/favicon.png', 32, rgb)
    for size in (192, 512):
        export(f'web/icons/Icon-{size}.png', size, rgb)
        export(f'web/icons/Icon-maskable-{size}.png', size, rgb, inset=150)
