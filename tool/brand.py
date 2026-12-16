"""Stage pinned owner assets for internal builds only."""
import hashlib
from pathlib import Path
import sys
import urllib.request

revision = "98d4bf81d58f9654b98beea3620e375f834a3726"
target = Path(__file__).resolve().parents[1] / "apps/lunar_books/assets"
target.mkdir(parents=True, exist_ok=True)
for name, digest in {
    "local_music_moon.png": "73df74ce1701fbb7631c198f9cc581c6a0ba3d59eb2f26db458584566bc75579",
    "lunar-cat.svg": "182044344024ffa122dddc18a50a0361186434a78504651ffa5e91ba720a7167",
}.items():
    if len(sys.argv) > 1:
        data = (Path(sys.argv[1]) / "assets" / name).read_bytes()
    else:
        with urllib.request.urlopen(f"https://raw.githubusercontent.com/Andreyfdfd/MusicLocal/{revision}/assets/{name}", timeout=45) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(name)
    (target / name).write_bytes(data)
    if name.endswith(".png"):
        res = target.parent / "android/app/src/main/res/drawable-nodpi"
        res.mkdir(parents=True, exist_ok=True)
        (res / name).write_bytes(data)
