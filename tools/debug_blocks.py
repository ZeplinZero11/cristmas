"""Отладка дисбаланса блоков в конкретном файле Luau."""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import check_luau as checker

path = Path(sys.argv[1])
src = path.read_text(encoding="utf-8")
code, errors = checker.strip_comments_and_strings(src)
print("ошибки строк:", errors)

depth = 0
line = 1
token_re = re.compile(r"\b(function|if|for|while|do|end)\b")
for match in token_re.finditer(code):
    word = match.group(1)
    line = code.count("\n", 0, match.start()) + 1
    if word == "do":
        before = code[max(0, match.start() - 200):match.start()]
        if re.search(r"\b(for|while)\b[^\n]*$", before):
            continue
    if word == "end":
        depth -= 1
        if depth < 0:
            print(f"лишний end на строке {line}")
            depth = 0
    else:
        depth += 1
    if depth == 0:
        print(f"depth=0 после '{word}' на строке {line}")

print("итоговая глубина:", depth)
