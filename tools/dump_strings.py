"""Печать читаемых строк из бинарного файла Roblox (для ручной проверки)."""

import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
limit = int(sys.argv[2]) if len(sys.argv) > 2 else 80

data = path.read_bytes()
text = data.decode("utf-8", errors="ignore")

# строки из печатных символов и кириллицы
pattern = re.compile(r"[0-9A-Za-zА-Яа-яЁё_ \-\.\,\:\;\!\?\(\)\[\]\{\}/'\"№%\+\*=<>&|]{6,}")
strings = [m.group(0).strip() for m in pattern.finditer(text)]

# отбрасываем служебный шум Roblox и мусор от бинарных данных
noise = re.compile(
    r"^(rbxasset|http|www\.|Enum\.|Instance\.|Vector3|CFrame|Color3|UDim2?|"
    r"NumberSequence|NumberRange|ColorSequence|Rect|PhysicalProperties|"
    r"[A-Z][A-Za-z]*Service$|[A-Z][A-Za-z]*Settings$|Avatar[A-Za-z]+|"
    r"MeshPart|BasePart|Terrain|Lighting|Workspace|Players|Starter[A-Za-z]+|"
    r"CorePackages|CoreGui|CoreScripts|PluginGui|RobloxPlugin)",
    re.IGNORECASE,
)

seen = set()
result = []
for s in strings:
    if len(s) < 6 or noise.match(s):
        continue
    if s in seen:
        continue
    seen.add(s)
    result.append(s)

print(f"файл: {path.name}  байт: {len(data)}  читаемых строк: {len(result)}")
print("-" * 70)
for s in result[:limit]:
    print(s)
