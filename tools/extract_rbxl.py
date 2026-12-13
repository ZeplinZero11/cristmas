"""Извлечение текста из .rbxl/.rbxm: поиск всех сжатых LZ4-блоков.

Roblox сжимает чанки LZ4 (block format). Скрипт находит сигнатуры LZ4
по всему файлу и пробует распаковать каждый блок с разными размерами,
собирая читаемый UTF-8. Этого достаточно, чтобы увидеть исходники
скриптов и имена объектов.
"""

import re
import sys
from pathlib import Path


def lz4_block(src: bytes, out_size: int) -> bytes:
    dst = bytearray()
    i, n = 0, len(src)
    while i < n and len(dst) < out_size:
        token = src[i]
        i += 1
        lit = token >> 4
        if lit == 15:
            while i < n:
                b = src[i]
                i += 1
                lit += b
                if b != 255:
                    break
        if i + lit > n:
            break
        dst += src[i:i + lit]
        i += lit
        if i + 1 >= n:
            break
        offset = src[i] | (src[i + 1] << 8)
        i += 2
        if offset == 0:
            break
        match = token & 0x0F
        if match == 15:
            while i < n:
                b = src[i]
                i += 1
                match += b
                if b != 255:
                    break
        match += 4
        start = len(dst) - offset
        if start < 0:
            break
        for k in range(match):
            dst.append(dst[start + k])
    return bytes(dst)


def extract_all(path: Path) -> str:
    data = path.read_bytes()
    chunks = []
    # основная стратегия: известные чанки Roblox
    for m in re.finditer(rb"(INST|PROP|PRNT|META|SSTR|END\0)", data):
        pos = m.end()
        if pos + 8 > len(data):
            continue
        comp = int.from_bytes(data[pos:pos + 4], "little")
        raw = int.from_bytes(data[pos + 4:pos + 8], "little")
        if comp <= 0 or pos + 8 + comp > len(data) or raw <= 0 or raw > 32_000_000:
            continue
        body = data[pos + 8:pos + 8 + comp]
        out = lz4_block(body, raw)
        if len(out) > 16:
            chunks.append(out)
    text = b"\n".join(chunks).decode("utf-8", errors="ignore")
    return text


MARKERS = [
    "GoldenWinter", "ServerWorld", "MapKit", "MapLoader", "LobbyMap",
    "OldSnowfall", "ProductConfig", "CraftHandler", "ProductionService",
    "SupplyService", "RegionAccess", "ProfileSchema", "Sakharia",
    "Златозим", "ЗЛАТОЗИМ", "Гвоздь", "Метелица",
]

if __name__ == "__main__":
    for name in sys.argv[1:]:
        path = Path(name)
        if not path.exists():
            print(f"{name}: нет файла")
            continue
        text = extract_all(path)
        found = [k for k in MARKERS if k in text]
        lua = re.findall(r"local\s+\w+\s*=|function\s+\w+\s*\(|print\(", text)
        print(f"=== {name} ===")
        print(f"  извлечено символов: {len(text)}, признаков Luau: {len(lua)}")
        print(f"  маркеры проекта: {', '.join(found) if found else '—'}")
        sample = re.sub(r"\s+", " ", text[:300])
        if sample:
            print(f"  начало: {sample}")
