extends RefCounted
## One featured building per campaign stage (30 in all). Each is a 2x2 venue that opens a little after the stage starts.
## rule: "plain" (no road restriction) | "avenue" (trucks/crowds need an Avenue) | "road" (quiet zone: plain roads only)
##       | "garage" (locked until the garage it asks for stands within 5 cells) | "served" (opens after N cars were served)
## mult: pay multiplier | pat: patience multiplier | gap: calls this many times slower | burst: requests per call | vip: all VIP
## style: roof/silhouette; extra: decoration on the lot; sign: icon on the facade.

const COUNT := 30

const DEFS := {
	1: {"en": "Bakery", "ar": "مخبز", "rule": "plain", "mult": 1.5, "pat": 1.1, "gap": 1.6, "burst": 1, "style": "awning", "wall": Color(0.96, 0.86, 0.66), "roof": Color(0.8, 0.45, 0.3), "trim": Color(0.9, 0.35, 0.3), "sign": "coin", "extra": "flowers"},
	2: {"en": "Café", "ar": "مقهى", "rule": "plain", "mult": 1.5, "pat": 1.0, "gap": 1.6, "burst": 1, "style": "awning", "wall": Color(0.85, 0.8, 0.9), "roof": Color(0.45, 0.4, 0.6), "trim": Color(0.3, 0.7, 0.6), "sign": "clock", "extra": "tables"},
	3: {"en": "Florist", "ar": "محل زهور", "rule": "plain", "mult": 1.6, "pat": 1.25, "gap": 1.6, "burst": 1, "style": "gable", "wall": Color(0.95, 0.9, 0.95), "roof": Color(0.55, 0.7, 0.4), "trim": Color(0.9, 0.45, 0.65), "sign": "party", "extra": "flowers"},
	4: {"en": "Post Office", "ar": "مكتب البريد", "rule": "plain", "mult": 1.6, "pat": 0.9, "gap": 1.5, "burst": 1, "style": "flat", "wall": Color(0.88, 0.88, 0.92), "roof": Color(0.7, 0.2, 0.2), "trim": Color(0.8, 0.15, 0.15), "sign": "flag", "extra": "none"},
	5: {"en": "Boat Rental", "ar": "تأجير القوارب", "rule": "served", "mult": 1.8, "pat": 1.1, "gap": 1.6, "burst": 1, "style": "gable", "wall": Color(0.9, 0.95, 1.0), "roof": Color(0.25, 0.5, 0.75), "trim": Color(0.2, 0.55, 0.85), "sign": "bridge", "extra": "boat"},
	6: {"en": "Market Hall", "ar": "قاعة السوق", "rule": "plain", "mult": 1.4, "pat": 1.0, "gap": 2.0, "burst": 2, "style": "sawtooth", "wall": Color(0.92, 0.82, 0.62), "roof": Color(0.7, 0.5, 0.3), "trim": Color(0.9, 0.6, 0.2), "sign": "coin", "extra": "stalls"},
	7: {"en": "School", "ar": "مدرسة", "rule": "plain", "mult": 1.5, "pat": 1.0, "gap": 2.4, "burst": 3, "style": "tower", "wall": Color(0.9, 0.62, 0.45), "roof": Color(0.45, 0.3, 0.3), "trim": Color(1.0, 0.8, 0.2), "sign": "clock", "extra": "trees"},
	8: {"en": "Lighthouse Café", "ar": "مقهى المنارة", "rule": "served", "mult": 1.9, "pat": 1.0, "gap": 1.6, "burst": 1, "style": "tower", "wall": Color(0.95, 0.95, 0.97), "roof": Color(0.8, 0.2, 0.2), "trim": Color(0.8, 0.2, 0.2), "sign": "fog", "extra": "none"},
	9: {"en": "Library", "ar": "مكتبة", "rule": "road", "mult": 1.3, "pat": 1.9, "gap": 1.6, "burst": 1, "style": "dome", "wall": Color(0.82, 0.78, 0.7), "roof": Color(0.4, 0.55, 0.5), "trim": Color(0.6, 0.45, 0.25), "sign": "help", "extra": "trees"},
	10: {"en": "Car Showroom", "ar": "معرض سيارات", "rule": "garage", "mult": 2.0, "pat": 1.0, "gap": 1.8, "burst": 1, "style": "flat", "wall": Color(0.78, 0.86, 0.92), "roof": Color(0.3, 0.35, 0.45), "trim": Color(0.25, 0.65, 0.95), "sign": "car", "extra": "cars"},
	11: {"en": "Ferry Terminal", "ar": "محطة العبّارات", "rule": "avenue", "mult": 2.2, "pat": 1.0, "gap": 1.8, "burst": 1, "style": "sawtooth", "wall": Color(0.75, 0.82, 0.88), "roof": Color(0.3, 0.45, 0.6), "trim": Color(1.0, 0.75, 0.15), "sign": "bridge", "extra": "boat"},
	12: {"en": "Fire Station", "ar": "مركز الإطفاء", "rule": "garage", "mult": 2.6, "pat": 0.6, "gap": 1.9, "burst": 1, "style": "tower", "wall": Color(0.85, 0.3, 0.25), "roof": Color(0.35, 0.35, 0.4), "trim": Color(1.0, 0.85, 0.3), "sign": "bolt", "extra": "cars"},
	13: {"en": "Town Hall", "ar": "دار البلدية", "rule": "plain", "mult": 1.0, "pat": 1.0, "gap": 2.0, "burst": 1, "vip": true, "style": "dome", "wall": Color(0.93, 0.9, 0.82), "roof": Color(0.3, 0.5, 0.6), "trim": Color(0.85, 0.7, 0.25), "sign": "flag", "extra": "mast"},
	14: {"en": "Museum", "ar": "متحف", "rule": "served", "mult": 2.0, "pat": 1.2, "gap": 2.2, "burst": 2, "style": "dome", "wall": Color(0.9, 0.86, 0.8), "roof": Color(0.55, 0.45, 0.4), "trim": Color(0.7, 0.3, 0.35), "sign": "star", "extra": "trees"},
	15: {"en": "Night Club", "ar": "نادٍ ليلي", "rule": "plain", "mult": 1.8, "pat": 0.8, "gap": 2.4, "burst": 3, "style": "flat", "wall": Color(0.2, 0.18, 0.3), "roof": Color(0.15, 0.13, 0.22), "trim": Color(0.95, 0.3, 0.8), "sign": "moon", "extra": "lights"},
	16: {"en": "Power Plant", "ar": "محطة كهرباء", "rule": "avenue", "mult": 2.4, "pat": 1.0, "gap": 1.8, "burst": 1, "style": "sawtooth", "wall": Color(0.7, 0.72, 0.76), "roof": Color(0.5, 0.52, 0.58), "trim": Color(1.0, 0.85, 0.2), "sign": "bolt", "extra": "tank"},
	17: {"en": "Theatre", "ar": "مسرح", "rule": "garage", "mult": 2.0, "pat": 1.0, "gap": 2.4, "burst": 3, "style": "dome", "wall": Color(0.7, 0.25, 0.3), "roof": Color(0.4, 0.15, 0.2), "trim": Color(1.0, 0.8, 0.3), "sign": "party", "extra": "lights"},
	18: {"en": "Grand Hotel", "ar": "فندق كبير", "rule": "avenue", "mult": 1.0, "pat": 1.0, "gap": 2.0, "burst": 1, "vip": true, "style": "tower", "wall": Color(0.92, 0.88, 0.78), "roof": Color(0.5, 0.25, 0.25), "trim": Color(0.85, 0.65, 0.2), "sign": "vip", "extra": "flowers"},
	19: {"en": "Truck Stop", "ar": "استراحة الشاحنات", "rule": "avenue", "mult": 2.0, "pat": 1.0, "gap": 1.7, "burst": 1, "style": "flat", "wall": Color(0.88, 0.7, 0.45), "roof": Color(0.6, 0.35, 0.2), "trim": Color(0.9, 0.25, 0.2), "sign": "car", "extra": "pumps"},
	20: {"en": "Luxury Car Spa", "ar": "سبا السيارات", "rule": "plain", "mult": 2.0, "pat": 0.8, "gap": 1.8, "burst": 1, "style": "awning", "wall": Color(0.8, 0.92, 0.95), "roof": Color(0.25, 0.6, 0.7), "trim": Color(0.2, 0.8, 0.85), "sign": "rain", "extra": "pool"},
	21: {"en": "Fairground", "ar": "مدينة ملاهي", "rule": "served", "mult": 1.6, "pat": 1.0, "gap": 2.8, "burst": 4, "style": "awning", "wall": Color(0.98, 0.9, 0.5), "roof": Color(0.9, 0.3, 0.4), "trim": Color(0.3, 0.6, 0.95), "sign": "party", "extra": "ferris"},
	22: {"en": "Oasis Resort", "ar": "منتجع الواحة", "rule": "road", "mult": 1.0, "pat": 1.0, "gap": 2.0, "burst": 1, "vip": true, "style": "dome", "wall": Color(0.96, 0.88, 0.7), "roof": Color(0.2, 0.6, 0.65), "trim": Color(0.2, 0.7, 0.6), "sign": "star", "extra": "pool"},
	23: {"en": "Toll Station", "ar": "محطة الرسوم", "rule": "avenue", "mult": 1.8, "pat": 1.0, "gap": 1.2, "burst": 1, "style": "flat", "wall": Color(0.85, 0.85, 0.88), "roof": Color(0.35, 0.4, 0.5), "trim": Color(1.0, 0.7, 0.1), "sign": "signal", "extra": "none"},
	24: {"en": "Racetrack", "ar": "حلبة سباق", "rule": "garage", "mult": 2.4, "pat": 1.0, "gap": 2.4, "burst": 3, "style": "sawtooth", "wall": Color(0.85, 0.85, 0.88), "roof": Color(0.25, 0.28, 0.35), "trim": Color(0.9, 0.2, 0.2), "sign": "flag", "extra": "track"},
	25: {"en": "Ski Lodge", "ar": "نزل التزلج", "rule": "plain", "mult": 2.2, "pat": 0.8, "gap": 1.8, "burst": 1, "style": "gable", "wall": Color(0.62, 0.42, 0.28), "roof": Color(0.9, 0.93, 0.98), "trim": Color(0.85, 0.25, 0.2), "sign": "house", "extra": "trees"},
	26: {"en": "Ice Rink", "ar": "حلبة تزلج", "rule": "road", "mult": 1.8, "pat": 1.0, "gap": 2.4, "burst": 3, "style": "dome", "wall": Color(0.78, 0.88, 0.97), "roof": Color(0.6, 0.78, 0.95), "trim": Color(0.3, 0.55, 0.9), "sign": "star", "extra": "rink"},
	27: {"en": "Radio Tower", "ar": "برج الإذاعة", "rule": "served", "mult": 2.5, "pat": 1.0, "gap": 1.9, "burst": 1, "style": "tower", "wall": Color(0.82, 0.84, 0.9), "roof": Color(0.4, 0.42, 0.5), "trim": Color(0.95, 0.25, 0.25), "sign": "bolt", "extra": "mast"},
	28: {"en": "Winter Market", "ar": "سوق الشتاء", "rule": "garage", "mult": 1.8, "pat": 1.0, "gap": 2.4, "burst": 3, "style": "sawtooth", "wall": Color(0.85, 0.7, 0.5), "roof": Color(0.95, 0.96, 1.0), "trim": Color(0.8, 0.2, 0.25), "sign": "coin", "extra": "stalls"},
	29: {"en": "Weather Station", "ar": "محطة الأرصاد", "rule": "avenue", "mult": 2.6, "pat": 0.7, "gap": 1.8, "burst": 1, "style": "tower", "wall": Color(0.88, 0.9, 0.95), "roof": Color(0.3, 0.45, 0.65), "trim": Color(0.3, 0.7, 0.95), "sign": "cloud", "extra": "mast"},
	30: {"en": "Grand Station", "ar": "المحطة الكبرى", "rule": "avenue", "mult": 1.0, "pat": 0.9, "gap": 2.0, "burst": 2, "vip": true, "style": "dome", "wall": Color(0.9, 0.86, 0.78), "roof": Color(0.25, 0.4, 0.55), "trim": Color(0.9, 0.7, 0.2), "sign": "clock", "extra": "lights"},
}


static func def(id: int) -> Dictionary:
	return DEFS[clampi(id, 1, COUNT)]


static func name_of(id: int, ar: bool) -> String:
	return str(def(id)["ar" if ar else "en"])
