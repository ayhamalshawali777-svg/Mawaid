"""Sets how the surface pictures are imported: compressed for the graphics card, with mipmaps."""
import glob, re, os
for f in glob.glob(os.path.join(os.path.dirname(__file__), "../../assets/3d/tex/*.import")):
    s = open(f).read(); nrm = "_n.webp" in f
    for k, v in {"compress/mode": "2", "compress/high_quality": "true" if nrm else "false", "mipmaps/generate": "true", "compress/normal_map": "1" if nrm else "2", "detect_3d/compress_to": "0", "roughness/mode": "1" if not nrm else "1", "process/fix_alpha_border": "true"}.items():
        s = re.sub(rf"^{re.escape(k)}=.*$", f"{k}={v}", s, flags=re.M)
    open(f, "w").write(s)
