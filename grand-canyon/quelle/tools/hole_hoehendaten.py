"""Holt 4 x 4 km um Phantom Ranch (USGS 3DEP, gemeinfrei) und schreibt data/hoehe.bin."""
import io, math, urllib.parse, urllib.request
from array import array
from PIL import Image

LAT, LON, N, HALB = 36.1000, -112.0950, 501, 2000.0
dlat = HALB / 111_320
dlon = HALB / (111_320 * math.cos(math.radians(LAT)))
q = urllib.parse.urlencode({
    "bbox": f"{LON-dlon},{LAT-dlat},{LON+dlon},{LAT+dlat}", "bboxSR": 4326, "imageSR": 4326,
    "size": f"{N},{N}", "format": "tiff", "pixelType": "F32",
    "interpolation": "RSP_BilinearInterpolation", "f": "image"})
url = "https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage?" + q
daten = urllib.request.urlopen(url, timeout=120).read()
bild = Image.open(io.BytesIO(daten))
assert bild.size == (N, N), bild.size
werte = array("f", bild.getdata())
assert 300 < min(werte) and max(werte) < 3000, (min(werte), max(werte))
open("data/hoehe.bin", "wb").write(werte.tobytes())
print("ok", min(werte), max(werte))
