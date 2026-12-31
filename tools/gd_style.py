#!/usr/bin/env python3
"""GDScript 서식을 맞추고 검사한다. 규칙은 docs/coding-convention.md.

  python3 tools/gd_style.py            # 어긴 곳을 보여 준다 (있으면 종료 코드 1)
  python3 tools/gd_style.py --fix      # 서식을 고친다
  python3 tools/gd_style.py 파일…      # 고른 파일만

고칠 때는 공백·줄바꿈·`;`·끝 쉼표·줄을 나누려고 두른 괄호 말고는 한 글자도 바뀌지 않았는지 확인하고,
다르면 그 파일을 쓰지 않는다. 뜻이 바뀌는 고침(이름, 타입)은 하지 않고 검사만 한다.
"""
import os
import re
import subprocess
import sys
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP = ("addons/", "docs/", "assets/BurstParticles2D", "assets/pixel/bg/")  # 남의 코드, 옛 기록, 자동 생성
MAX = 100
TAB = 4
PAIRS = {"(": ")", "[": "]", "{": "}"}
BLOCK = re.compile(r"(if|elif|else|for|while|match|func|static func|class|get|set)\b")
FUNC = re.compile(r"(static )?func \w")
DECL = re.compile(r"(signal|enum|const|static var|var|@export|@onready|@warning_ignore)\b")
ORDER = {"signal": 0, "enum": 1, "const": 2, "static var": 3, "@export": 4, "var": 5, "@onready": 6}


def scan(text):
    """글자마다 종류를 매긴다: c 코드, s 문자열, # 주석."""
    kind = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == "#":
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
            kind.append("#" * (end - i))
            i = end
        elif ch in "\"'":
            quote = ch * 3 if text.startswith(ch * 3, i) else ch
            raw = i > 0 and text[i - 1] == "r" and not (i > 1 and (text[i - 2].isalnum() or text[i - 2] == "_"))
            j = i + len(quote)
            while j < len(text) and not text.startswith(quote, j):
                j += 2 if text[j] == "\\" and not raw else 1
            j = min(len(text), j + len(quote))
            kind.append("s" * (j - i))
            i = j
        else:
            kind.append("c")
            i += 1
    return "".join(kind)


class Line:
    """실제 줄 하나. depth 는 줄 첫머리의 괄호 깊이, frozen 은 여러 줄 문자열 안이라 손대지 않는 줄."""

    def __init__(self, text, kind, depth=0, frozen=False, cont=False, inside=False):
        self.text, self.kind, self.depth, self.frozen, self.cont = text, kind, depth, frozen, cont
        self.inside = inside  # 괄호 안이고 람다 몸통이 아니다. 여기서는 어디서 줄을 바꿔도 된다

    @property
    def indent(self):
        return len(self.text) - len(self.text.lstrip("\t"))

    @property
    def body(self):
        return self.text.strip()


def split_lines(text):
    kind = scan(text)
    lines = []
    depth = pos = 0
    cont = False
    in_lambda = 0  # 여러 줄 람다가 시작된 괄호 깊이
    for raw in text.split("\n"):
        k = kind[pos:pos + len(raw)]
        before = kind[pos - 1] == "s" if pos else False
        after = pos + len(raw) < len(kind) and kind[pos + len(raw)] == "s"
        lines.append(Line(raw, k, depth, before or after, cont, depth > 0 and not in_lambda))
        for ch, t in zip(raw, k):
            if t == "c":
                depth += (ch in "([{") - (ch in ")]}")
        code = "".join(c for c, t in zip(raw, k) if t != "#").rstrip()
        cont = code.endswith("\\") and not after
        if depth < in_lambda or depth == 0:
            in_lambda = 0
        if depth and not in_lambda and code.endswith(":") and has_lambda(code):
            in_lambda = depth
        pos += len(raw) + 1
    return lines


def parts(line):
    """(들여쓰기, 코드, 주석)."""
    cut = line.kind.find("#")
    code = line.text if cut < 0 else line.text[:cut]
    note = "" if cut < 0 else line.text[cut:].rstrip()
    lead = re.match(r"\s*", code).group()
    return lead, code[len(lead):].rstrip(), note


def tops(code, chars):
    """괄호와 문자열 밖에 있는 글자의 자리."""
    kind = scan(code)
    depth = 0
    for i, (ch, t) in enumerate(zip(code, kind)):
        if t != "c":
            continue
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif depth == 0 and ch in chars:
            yield i


def has_lambda(code):
    kind = scan(code)
    return any(kind[m.start()] == "c" for m in re.finditer(r"\bfunc\s*\(", code))


def header_colon(code):
    for i in tops(code, ":"):
        if code[i + 1:i + 2] != "=":
            if re.match(r"for \w+\s*$", code[:i]):  # for x: 타입 in …
                continue
            return i
    return -1


def one_statement(lines):
    """`;` 와 `if x: y` 를 한 줄에 한 문장으로 편다."""
    out = []
    arms = []  # match 갈래의 들여쓰기
    for line in lines:
        if line.frozen or line.depth or line.cont or not line.body:
            out.append(line)
            continue
        lead, code, note = parts(line)
        level = len(lead)
        if code:
            while arms and level < arms[-1]:
                arms.pop()
        is_arm = bool(arms) and arms[-1] == level and code != ""
        queue = [(lead, code, is_arm)]
        made = []
        while queue:
            lead_, code_, arm = queue.pop(0)
            if (arm or BLOCK.match(code_)) and code_:
                at = header_colon(code_)
                rest = code_[at + 1:].strip() if at >= 0 else ""
                if re.match(r"(get|set)\b", code_) and not re.match(r"(get\s*:|set\s*\()", code_):
                    rest = ""
                if rest:
                    made.append((lead_, code_[:at + 1]))
                    queue.insert(0, (lead_ + "\t", rest, False))
                    continue
                if re.match(r"match\b", code_) and code_.endswith(":"):
                    arms.append(len(lead_) + 1)
            elif not has_lambda(code_):
                cuts = list(tops(code_, ";"))
                if cuts:
                    last = 0
                    for c in cuts + [len(code_)]:
                        piece = code_[last:c].strip()
                        last = c + 1
                        if piece:
                            made.append((lead_, piece))
                    continue
            made.append((lead_, code_))
        if len(made) == 1:
            out.append(line)
            continue
        # 갈래에 달린 주석은 조건 줄에, 이어 쓴 문장의 주석은 마지막 문장에 남긴다
        host = 0 if BLOCK.match(made[0][1]) or is_arm else len(made) - 1
        for i, (lead_, code_) in enumerate(made):
            text = lead_ + code_ + ("  " + note if note and i == host else "")
            out.append(Line(text, scan(text)))
    return out


def spacing(line):
    """문자열 밖에서 줄 맞춤용 빈칸을 없앤다."""
    if line.frozen or not line.body:
        return line if line.frozen else Line("", "", line.depth, False, line.cont)
    lead, code, note = parts(line)
    if "\t" in lead or not lead:
        lead = lead.replace("    ", "\t").rstrip(" ")
    kind = scan(code)
    res = []
    for i, (ch, t) in enumerate(zip(code, kind)):
        if t == "c" and ch in " \t":
            if res and res[-1][1] == "c" and res[-1][0] == " ":
                continue
            ch = " "
        res.append((ch, t))
    code = "".join(c for c, _ in res)
    if re.match(r"#[가-힣]", note):
        note = "# " + note[1:]
    text = lead + code + ("  " if code and note else "") + note
    return Line(text, scan(text), line.depth, False, line.cont)


def width(text):
    return sum(TAB if c == "\t" else 1 for c in text)


def wrap_note(lead, note):
    mark = re.match(r"#+\s?", note).group()
    room = MAX - width(lead)
    rows = []
    row = mark
    for word in note[len(mark):].split(" "):
        if len(row) > len(mark) and len(row) + 1 + len(word) > room:
            rows.append(lead + row)
            row = mark
        row += (" " if len(row) > len(mark) else "") + word
    rows.append(lead + row)
    return rows


def groups(code):
    """줄 안에서 닫히는 괄호 묶음: (깊이, 여는 자리, 닫는 자리)."""
    kind = scan(code)
    stack = []
    found = []
    for i, (ch, t) in enumerate(zip(code, kind)):
        if t != "c":
            continue
        if ch in "([{":
            stack.append(i)
        elif ch in ")]}" and stack:
            start = stack.pop()
            found.append((len(stack), start, i))
    return found


def wrap_group(lead, code, group):
    _, start, end = group
    inner = code[start + 1:end].strip()
    if not inner:
        return None
    before = code[:start].rstrip()
    if re.search(r"\bfunc$", before):  # 람다의 매개변수는 나누지 않는다
        return None
    after_name = re.search(r"[\w\])]$", before) and not re.search(r"\b(in|return|and|or|not|if|else|await)$", before)
    is_call = code[start] == "(" and after_name
    literal = code[start] in "[{" and (not after_name or code.startswith("enum "))
    if not is_call and not literal:
        return None
    step = lead + ("\t" if literal else "\t\t")
    cuts = list(tops(inner, ","))
    # 매개변수 목록과 호출은 한 줄에 다 들어가면 한 줄, 아니면 하나씩
    if not literal and width(step + inner) <= MAX:
        rows = [step + inner]
    else:
        rows = []
        last = 0
        for c in cuts + [len(inner)]:
            piece = inner[last:c].strip()
            last = c + 1
            if piece:
                rows.append(step + piece + ("," if c < len(inner) or literal else ""))
        if len(rows) < 2 and literal:
            return None
    return [lead + code[:start + 1]] + rows + [lead + code[end:]]


def wrap_inside(lead, code):
    """괄호 안의 긴 줄: 쉼표가 있으면 쉼표 뒤에서, 없으면 and·or·else 앞에서 바로 나눈다."""
    commas = list(tops(code, ","))
    if commas:
        rows = []
        row = ""
        last = 0
        for c in [x + 1 for x in commas] + [len(code)]:
            piece = code[last:c].strip()
            last = c
            if row and width(lead + row + " " + piece) > MAX:
                rows.append(lead + row)
                row = ""
            row += (" " if row and piece else "") + piece
        return rows + ([lead + row] if row else [])
    cuts = logic_cuts(code)
    if not cuts or has_lambda(code):
        return None
    rows = [lead + code[:cuts[0]].strip()]
    for a, b in zip(cuts, cuts[1:] + [len(code)]):
        rows.append(lead + "\t\t" + code[a:b].strip())
    return rows


def logic_cuts(expr):
    """괄호 밖에서 나눌 자리: if·else, 없으면 or, and, 비교, 더하기, 곱하기 순서로 찾는다."""
    marks = []
    for i in tops(expr, " "):
        hit = re.match(r" (and|or|if|else) ", expr[i:])
        if hit:
            marks.append((i, hit.group(1)))
    names = {n for _, n in marks}
    if names:
        use = {"if", "else"} if "if" in names else {"or"} if "or" in names else {"and"}
        return [i for i, n in marks if n in use]
    for signs in (("==", "!=", "<=", ">=", "<", ">"), ("+", "-"), ("*", "/", "%")):
        found = [i for i in tops(expr, " ") if expr[i + 1:].split(" ", 1)[0] in signs]
        if found:
            return found
    return []


def wrap_logic(lead, code):
    """괄호 묶음으로 못 줄이는 조건과 식은 괄호를 두르고 and·or 앞에서 나눈다."""
    m = re.match(r"((?:if|elif|while|return)\s+|(?:var|const) [^=]*:?= ?|[\w.\[\]\"]+ [-+*/]?= )", code)
    if not m:
        return None
    head = m.group(1).rstrip()
    tail = ""
    expr = code[m.end():]
    if re.match(r"(if|elif|while)\b", code):
        at = header_colon(code)
        if at < 0 or code[at + 1:].strip():
            return None
        expr, tail = code[m.end():at].strip(), ":"
    if has_lambda(expr):
        return None
    cuts = logic_cuts(expr)
    if not cuts:
        return None
    step = lead + "\t\t"
    rows = []
    last = 0
    for c in cuts + [len(expr)]:
        rows.append(step + expr[last:c].strip())
        last = c
    return [lead + head + " ("] + rows + [lead + ")" + tail]


def wrap(line):
    if line.frozen or line.cont or width(line.text) <= MAX:
        return [line]
    lead, code, note = parts(line)
    if code.endswith("\\"):
        return [line]
    out = []
    if note:
        out += [t for t in wrap_note(lead, note)]
    if code:
        out += wrap_code(lead, code, line.inside)
    return [Line(t, scan(t), line.depth) for t in out]


def wrap_code(lead, code, inside=False, room=MAX):
    if width(lead + code) <= room:
        return [lead + code]
    lam = re.match(r"(var \w+ :?= ?func\([^()]*\)(?: -> \w+)?:) (.+)$", code)
    if lam:  # 긴 한 줄 람다는 몸통을 다음 줄로 내린다
        return [lead + lam.group(1)] + wrap_code(lead + "\t", lam.group(2))
    arms = list(tops(code, ","))
    if code.endswith(":") and arms and not inside and not BLOCK.match(code):  # match 갈래만 \ 로 잇는다
        rows = [lead]
        for a, b in zip([0] + [x + 1 for x in arms], [x + 1 for x in arms] + [len(code)]):
            piece = code[a:b].strip()
            if rows[-1].strip() and width(rows[-1] + " " + piece) > MAX - 2:
                rows.append(lead + "\t\t")
            rows[-1] += (" " if rows[-1].strip() else "") + piece
        return [x + " \\" for x in rows[:-1]] + rows[-1:]
    if code.endswith(","):  # 목록 안의 항목: 쉼표는 묶음 밖에 둔다
        rows = wrap_code(lead, code[:-1], inside, MAX - 1)
        return rows[:-1] + [rows[-1] + ","]
    tries = []
    if inside or not has_lambda(code) and code.count("(") + code.count("[") + code.count("{") \
            == code.count(")") + code.count("]") + code.count("}"):
        logic = wrap_inside(lead, code) if inside else wrap_logic(lead, code)
        if logic:
            tries.append(logic)
    for group in sorted(groups(code), key=lambda g: (g[0], -(g[2] - g[1]))):
        rows = wrap_group(lead, code, group)
        if rows:
            tries.append(rows)
    if not tries:
        return [lead + code]

    def over(rows):
        return max(width(rows[0]), width(rows[-1]))

    best = next((t for t in tries if over(t) <= MAX), min(tries, key=over))
    if best == [lead + code] or max(len(x.strip()) for x in best) >= len(code):
        return [lead + code]
    out = []
    for i, row in enumerate(best):
        tabs = re.match(r"\t*", row).group()
        out += wrap_code(tabs, row[len(tabs):], inside or 0 < i < len(best) - 1)
    return out


def rejoin(lines):
    """여러 줄에 걸친 문장에 아직 긴 줄이 있으면 한 줄로 이은 뒤 처음부터 다시 나눈다."""
    out = []
    i = 0
    while i < len(lines):
        j = i + 1
        while j < len(lines) and (lines[j].depth or lines[j].cont):
            j += 1
        group = lines[i:j]
        i = j
        simple = len(group) > 1 and group[0].body and not any(
            x.frozen or "#" in x.kind or (x.body.endswith(":") and has_lambda(x.body)) for x in group)
        if not simple or all(width(x.text) <= MAX for x in group):
            out += group
            continue
        text = group[0].text.rstrip()
        for x in filter(lambda x: x.body, group[1:]):
            text = text[:-1].rstrip() if text.endswith("\\") else text
            glue = "" if text[-1] in "([{" or x.body[0] in ")]}" else " "
            if glue == "" and x.body[0] in ")]}":
                text = text[:-1] if text.endswith(",") else text
            text += glue + x.body
        out += wrap(Line(text, scan(text)))
    return out


def chunks(lines):
    """맨 바깥 단계의 덩어리: 바로 위에 붙은 주석과 @표시까지 한 덩어리로 본다."""
    out = []
    note = []
    current = None
    for line in lines:
        top = not line.frozen and not line.depth and not line.cont and line.body and line.indent == 0
        if not top:
            if current is not None:
                current.append(line)
            elif line.body or note:
                note.append(line)
            continue
        body = line.body
        loose = body.startswith("#") or (body.startswith("@") and re.fullmatch(r"@\w+(\(.*\))?", body))
        if loose and body not in ("@tool", "@static_unload"):
            if current is not None:
                out.append(current)
                current = None
            note.append(line)
            continue
        if current is not None:
            out.append(current)
        current = note + [line]
        note = []
    if current is not None:
        out.append(current)
    if note:
        out.append(note)
    return [trim(c) for c in out if any(x.body for x in c)]


def trim(chunk):
    while chunk and not chunk[-1].body and not chunk[-1].frozen:
        chunk.pop()
    while chunk and not chunk[0].body and not chunk[0].frozen:
        chunk.pop(0)
    return chunk


def sort_of(chunk):
    for line in chunk:
        body = line.body
        if body.startswith("#") or re.fullmatch(r"@\w+(\(.*\))?", body):
            continue
        body = re.sub(r"^@warning_ignore\([^)]*\) ", "", body)
        if FUNC.match(body):
            return "func"
        if body.startswith("class "):
            return "class"
        for key in ORDER:
            if body.startswith(key):
                return key
        return "head"
    return "note"


def arrange(lines):
    """선언을 함수보다 앞으로 모으고 빈 줄 수를 맞춘다. 같은 종류끼리의 순서는 그대로다."""
    pieces = chunks(lines)
    kinds = [sort_of(c) for c in pieces]
    first = next((i for i, k in enumerate(kinds) if k in ("func", "class")), len(kinds))
    late = [i for i in range(first, len(kinds)) if kinds[i] in ORDER]
    order = list(range(len(pieces)))
    if late:
        order = list(range(first)) + late + [i for i in range(first, len(kinds)) if i not in late]
    # 원래 붙어 있던 선언은 붙여 두고, 떨어져 있던 선언은 한 줄 띄운다
    gap = {}
    ids = {id(piece[0]): i for i, piece in enumerate(pieces)}
    empty = 0
    for line in lines:
        if id(line) in ids:
            gap[ids[id(line)]] = empty
        empty = empty + 1 if not line.body and not line.frozen else 0
    out = []
    before = None
    for pos, i in enumerate(order):
        kind, piece = kinds[i], pieces[i]
        if pos:
            if "func" in (kind, before) or "class" in (kind, before):
                out += [Line("", "")] * 2
            elif gap.get(i, 0) or i != order[pos - 1] + 1:
                out.append(Line("", ""))
        out += inside(piece)
        before = kind
    return out


def inside(piece):
    """함수 안의 빈 줄은 하나까지."""
    out = []
    for line in piece:
        if not line.body and not line.frozen:
            if out and not out[-1].body and not out[-1].frozen:
                continue
            if out and BLOCK.match(out[-1].body) and out[-1].body.endswith(":"):
                continue
        out.append(line)
    return out


def essence(text):
    """뜻을 이루는 글자만 센다: 코드·문자열·주석을 따로, 자리 옮김은 덩어리 단위로만."""
    kind = scan(text)
    code = Counter()
    word = []
    strings = Counter()
    notes = []
    i = 0
    while i < len(text):
        t = kind[i]
        j = i
        while j < len(text) and kind[j] == t:
            j += 1
        piece = text[i:j]
        if t == "s":
            strings[piece] += 1
            word.append('"')
        elif t == "#":
            notes += re.sub(r"#", " ", piece).split()
        else:
            word.append(piece)
        i = j
    flat = "".join(word)
    for token in re.findall(r"\w+|[^\w\s;,()\\]", flat):
        code[token] += 1
    return code, strings, Counter(notes)


def sequence(text):
    """선언을 옮기지 않은 파일은 순서까지 같아야 한다."""
    kind = scan(text)
    code = "".join(c for c, t in zip(text, kind) if t != "#")
    return re.sub(r"[\s;,()\\]", "", code)


def fix(text):
    lines = split_lines(text.replace("\r\n", "\n").rstrip("\n") + "\n")
    lines = one_statement(lines[:-1])
    lines = [spacing(x) for x in lines]
    lines = split_lines("\n".join(x.text for x in lines))
    wrapped = []
    for line in lines:
        wrapped += wrap(line)
    # 줄을 나눈 뒤의 괄호 깊이를 다시 센다
    wrapped = rejoin(split_lines("\n".join(x.text for x in wrapped)))
    stage = "\n".join(x.text for x in wrapped)
    if sequence(stage) != sequence(text):
        raise ValueError("글자 순서가 달라졌다")
    done = "\n".join(x.text for x in arrange(split_lines(stage))).rstrip("\n") + "\n"
    if essence(done) != essence(text):
        raise ValueError("글자가 달라졌다")
    return done


NAMES = [
    (re.compile(r"^\s*(?:static )?func (\w+)"), re.compile(r"_{0,2}[a-z][a-z0-9_]*$"), "함수 이름은 snake_case"),
    (re.compile(r"^\s*signal (\w+)"), re.compile(r"[a-z][a-z0-9_]*$"), "신호 이름은 snake_case"),
    (re.compile(r"^\s*class_name (\w+)"), re.compile(r"[A-Z][A-Za-z0-9]*$"), "클래스 이름은 PascalCase"),
    (re.compile(r"^\s*(?:static )?var (\w+)"), re.compile(r"_*[a-z][a-z0-9_]*$|_$"), "변수 이름은 snake_case"),
    (re.compile(r"^\s*const (\w+)"), re.compile(r"_?[A-Z][A-Za-z0-9_]*$"), "상수 이름은 CONSTANT_CASE, 불러온 스크립트는 PascalCase"),
]


def check(text):
    """어긴 곳: (줄 번호, 내용)."""
    found = []
    lines = split_lines(text)
    for n, line in enumerate(lines, 1):
        if line.frozen:
            continue
        lead, code, note = parts(line)
        # 긴 문자열과 띄어쓰기 없는 긴 주석은 나누지 않는다
        long_text = any(len(m) > MAX // 2 for m in re.findall("s+", line.kind) + note.split())
        if width(line.text) > MAX and not long_text:
            found.append((n, "100칸을 넘음"))
        if not line.depth and not line.cont and code:
            if not has_lambda(code) and list(tops(code, ";")):
                found.append((n, "한 줄에 두 문장"))
            if re.match(r"(static )?func \w", code) and "->" not in code and header_colon(code) >= 0:
                found.append((n, "반환 타입 없음"))
            if re.match(r"(static )?var \w+\s*=(?!=)", code):
                found.append((n, "변수 타입 없음"))
        for find, good, why in NAMES:
            hit = find.match(code if not lead else lead + code)
            if hit and "var" in find.pattern and re.search(r"load\(|: GDScript\b|: PackedScene\b|Manager: Node$", code):
                continue  # 불러온 스크립트와 씬은 변수에 담아도 PascalCase
            if hit and not good.match(hit.group(1)):
                found.append((n, why))
    try:
        if fix(text) != text:
            found.append((0, "서식이 다름 (--fix 로 고친다)"))
    except ValueError as err:
        found.append((0, f"서식을 고칠 수 없음: {err}"))
    return found


def files(args):
    if args:
        return [Path(a).resolve() for a in args]
    names = subprocess.check_output(
        ["git", "ls-files", "-z", "-co", "--exclude-standard", "*.gd"], cwd=ROOT).decode().split("\0")
    return [ROOT / n for n in names if n and not n.startswith(SKIP) and not Path(n).name.startswith("_") and (ROOT / n).exists()]


def work(path):
    """파일 하나: (이름, 어긴 곳, 고친 글 또는 None)."""
    text = path.read_text(encoding="utf-8")
    if "--fix" not in sys.argv:
        return check(text), None
    try:
        new = fix(fix(text))
    except ValueError as err:
        return [(0, f"고치지 않음: {err}")], None
    return [], new if new != text else None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    total = Counter()
    paths = files(args)
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        results = pool.map(work, paths, chunksize=8)
    for path, (found, new) in zip(paths, results):
        name = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
        if new is not None:
            path.write_text(new, encoding="utf-8")
            print(f"고침: {name}")
        for n, why in found:
            total[why.split(":")[0]] += 1
            if "--count" not in sys.argv:
                print(f"{name}:{n}: {why}")
    for why, n in total.most_common():
        print(f"{n:6d}  {why}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
