"""Лёгкая проверка синтаксиса Luau: баланс блоков, скобок и строк.

Не заменяет компилятор, но ловит грубые ошибки от массовых правок:
незакрытые function/if/for/while/do, лишние end, незакрытые скобки и строки.
"""

import re
import sys
from pathlib import Path

KEYWORDS_BLOCK_OPEN = ("function", "if", "for", "while", "do")
KEYWORDS_END = "end"


def strip_comments_and_strings(src: str):
    """Возвращает (код_без_строк_и_комментариев, ошибки)."""
    out = []
    errors = []
    i = 0
    n = len(src)
    line = 1
    while i < n:
        ch = src[i]
        if ch == "\n":
            line += 1
            out.append(ch)
            i += 1
            continue
        # Комментарии
        if src.startswith("--[[", i):
            end = src.find("]]", i + 4)
            if end == -1:
                errors.append(f"строка {line}: незакрытый блочный комментарий")
                return "".join(out), errors
            line += src.count("\n", i, end)
            i = end + 2
            continue
        if src.startswith("--", i):
            end = src.find("\n", i)
            if end == -1:
                break
            i = end
            continue
        # Строки
        if ch in ('"', "'"):
            quote = ch
            i += 1
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == quote:
                    i += 1
                    break
                if src[i] == "\n":
                    errors.append(f"строка {line}: незакрытая строка")
                    break
                i += 1
            out.append(" ")
            continue
        # Длинные строки [[ ... ]]
        if src.startswith("[[", i):
            end = src.find("]]", i + 2)
            if end == -1:
                errors.append(f"строка {line}: незакрытая длинная строка")
                return "".join(out), errors
            line += src.count("\n", i, end)
            i = end + 2
            out.append(" ")
            continue
        out.append(ch)
        i += 1
    return "".join(out), errors


def check_file(path: Path):
    src = path.read_text(encoding="utf-8")
    code, errors = strip_comments_and_strings(src)

    # Скобки
    pairs = {")": "(", "]": "[", "}": "{"}
    stack = []
    for index, ch in enumerate(code):
        if ch in "([{":
            stack.append((ch, index))
        elif ch in ")]}":
            if not stack or stack[-1][0] != pairs[ch]:
                line = code.count("\n", 0, index) + 1
                errors.append(f"строка {line}: несогласованная скобка '{ch}'")
                break
            stack.pop()
    if stack:
        ch, index = stack[-1]
        line = code.count("\n", 0, index) + 1
        errors.append(f"строка {line}: незакрытая скобка '{ch}'")

    # Блоки.
    # for/while открывают блок вместе со своим do, поэтому 'do' после for/while
    # не считается отдельным открытием (даже если он на другой строке).
    depth = 0
    pending_loop_do = 0
    token_re = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*)\b")
    for match in token_re.finditer(code):
        word = match.group(1)
        if word in ("for", "while"):
            depth += 1
            pending_loop_do += 1
        elif word == "do":
            if pending_loop_do > 0:
                pending_loop_do -= 1
            else:
                depth += 1
        elif word == "function" or word == "if":
            depth += 1
        elif word == "end":
            depth -= 1
            if depth < 0:
                line = code.count("\n", 0, match.start()) + 1
                errors.append(f"строка {line}: лишний 'end'")
                depth = 0

    if depth != 0:
        errors.append(f"дисбаланс блоков: {depth} незакрытых (function/if/for/while)")

    # Код после верхнеуровневого return — типичный след неудачной вставки.
    # Два подряд идущих верхнеуровневых return (как "return X\nreturn X") — дефект.
    depth = 0
    pending_loop_do = 0
    top_returns = []
    for match in token_re.finditer(code):
        word = match.group(1)
        if word in ("for", "while"):
            depth += 1
            pending_loop_do += 1
        elif word == "do":
            if pending_loop_do > 0:
                pending_loop_do -= 1
            else:
                depth += 1
        elif word in ("function", "if"):
            depth += 1
        elif word == "end":
            depth = max(0, depth - 1)
        elif word == "return" and depth == 0:
            top_returns.append(code.count("\n", 0, match.start()) + 1)

    if len(top_returns) > 1:
        errors.append(
            "несколько верхнеуровневых return (строки "
            + ", ".join(str(x) for x in top_returns)
            + ") — вероятен дубль"
        )

    return errors


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "src")
    files = sorted(root.rglob("*.luau"))
    total = 0
    for path in files:
        errors = check_file(path)
        if errors:
            total += len(errors)
            print(f"\n{path}")
            for err in errors:
                print(f"  - {err}")
    print(f"\nПроверено файлов: {len(files)}, проблем: {total}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
