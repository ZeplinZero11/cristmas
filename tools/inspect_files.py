"""Проверка: относится ли файл к проекту «Златозимье / Snowglobe Sweets».

Ищет в бинарных файлах Roblox (.rbxl/.rbxm/.rbxmx) читаемые строки и сверяет
их с маркерами проекта: имена модулей, сервисов, персонажей, регалий и т.д.
Печатает отчёт: какие маркеры найдены, какие имена объектов есть внутри.
"""

import re
import sys
from pathlib import Path

# Уникальные для нашего проекта имена. Служебные имена Roblox
# (ReplicatedStorage, TeleportService, Progression, Winter) сюда НЕ входят:
# они встречаются в любом плейсе и дают ложные срабатывания.
MARKERS = [
    "ServerWorld", "Bootstrap", "MapLoader", "MapKit", "MapStructures",
    "LobbyMap", "OldSnowfallMap", "StubMap",
    "ProductConfig", "ResourceConfig", "EquipmentConfig", "StaffConfig",
    "CustomerConfig", "WorldConfig", "RegionConfig", "EventConfig",
    "ProductionService", "SupplyService", "CraftHandler", "RegionHandler",
    "ProfileSchema", "RegionAccess", "WorldRemotes", "ChristmasEmpire",
    "GoldenWinter",
    # brand / characters  (в бинарнике UTF-8 кириллица тоже видна)
    "ЗЛАТОЗИМ", "Златозим", "Гвоздь", "Метелица", "Сольвейг", "Виолетта",
    "Снегопад", "Карамельн", "Пряничн", "Сахарн", "Ледян",
    "Sakharia", "Lollipop", "Caramel", "Chocolate", "Bakery",
]

# Имена объектов из наших карт (Map/...), по которым легко опознать плейс.
CONTENT_MARKERS = [
    "TravelStation", "PortalField", "ProductionCorner", "StorageCorner",
    "QuestBoard", "ExpansionArea", "DecorationArea", "TutorialArea",
    "DepartureBoard", "WorldMapBoard", "HolidayClock", "InfoCounter",
    "NPCPoint", "CustomerPoint", "SnowDrift", "SledTrack", "Awning",
    "PackingTable", "RawCrate", "Scaffold", "StubSign",
]


def read_text(path: Path) -> str:
    data = path.read_bytes()
    # латиница/ASCII + кириллица в utf-8
    return data.decode("utf-8", errors="ignore")


def analyse(path: Path):
    text = read_text(path)
    found = [m for m in MARKERS if m in text]
    content = [m for m in CONTENT_MARKERS if m in text]

    # имена скриптов, которые реально лежат внутри
    scripts = sorted({
        m.group(1)
        for m in re.finditer(r"\b([A-Z][A-Za-z]{4,}(?:Service|Handler|Config|Map|Kit|Schema|Remotes|Bootstrap))\b", text)
    })
    return found, content, scripts, len(text)


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    names = sys.argv[2:] if len(sys.argv) > 2 else [
        "NEW.rbxl", "Start1.rbxl", "тест спавна.rbxl", "ТУЦ.rbxl",
        "Cristmas1.rbxl", "Roickbot.rbxmx",
    ]

    for name in names:
        path = root / name
        if not path.exists():
            print(f"{name}: файл не найден")
            continue
        found, content, scripts, size = analyse(path)
        verdict = "НАШ" if (found or content) else "чужой"
        print(f"\n=== {name} ({size} симв.) → {verdict} ===")
        print(f"  маркеры проекта : {', '.join(found) if found else '—'}")
        print(f"  объекты карт    : {', '.join(content) if content else '—'}")
        print(f"  похожие скрипты : {', '.join(scripts[:10]) if scripts else '—'}")


if __name__ == "__main__":
    main()
