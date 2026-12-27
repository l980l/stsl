#!/usr/bin/env python3
"""녹화한 장면을 이어 붙이고 게임 배경 음악을 깐다.
python3 tools/video/edit.py guide|demo <녹화 폴더> <결과.mp4>
"""
import re, subprocess, sys, tempfile, concurrent.futures as cf
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BGM = REPO / "assets/audio/bgm"
FFMPEG = ["ffmpeg", "-v", "error", "-y"]
VIDEO = ["-r", "60", "-c:v", "libx264", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", "-video_track_timescale", "60000"]

# 설명 영상: (음악, [(장면, 유튜브 챕터 이름 또는 None)])
GUIDE = [
    (["menu_1", "menu_2"], [("s01_start", "시작하기"), ("s28_tutorial", "튜토리얼")]),
    (["menu_3"], [("s02_map", "지도")]),
    (["battle_greek_1"], [("s03_battle", "전투 기본")]),
    (["battle_egyptian_1", "battle_japanese_1", "battle_norse_1"], [("s04_napoleon", "영웅: 아우스터리츠의 태양"), ("s05_cleopatra", "영웅: 마지막 파라오"),
        ("s06_yi", "영웅: 불패의 통제사"), ("s07_joan", "영웅: 오를레앙의 성녀"), ("s08_genghis", "영웅: 초원의 정복자"), ("s09_musashi", "영웅: 두 자루의 검객")]),
    (["battle_greek_2"], [("s10_synergy", "시너지")]),
    (["battle_egyptian_2"], [("s11_myth", "신화의 규칙"), ("s12_myth2", None)]),
    (["battle_norse_2", "battle_chinese_1"], [("s13_mech_a", "특별한 적"), ("s14_mech_b", None), ("s15_mech_c", None)]),
    (["battle_greek_3"], [("s16_elite", "엘리트와 호위")]),
    (["boss_hydra"], [("s17_boss_a", "신화의 보스 18명")]),
    (["boss_surtr"], [("s18_boss_b", None)]),
    (["boss_raijin"], [("s19_boss_c", None)]),
    (["boss_yamata_no_orochi"], [("s20_boss_d", None), ("s20e_counter", "카운터")]),
    (["battle_japanese_2"], [("s21_reward", "보상과 동료"), ("s22_upgrade", "카드 강화")]),
    (["event_mysterious_1"], [("s23_event", "이벤트")]),
    (["shop_1"], [("s24_shop", "상점")]),
    (["rest_1"], [("s25_rest", "휴식")]),
    (["menu_1", "menu_2"], [("s26_codex", "도감"), ("s27_settings", "설정과 언어"), ("s29_end", "여정의 끝")]),
]

# 데모 영상: 한 마디(네 박)를 단위로 자른다. at 은 IN 표시(이름) 또는 카드를 놓는 순간(이름!)에서 떨어진 초.
# view 는 (배율, 시작 중심, 끝 중심) — 화면을 당기고 시작에서 끝으로 따라간다. text 는 (작은 글, 큰 글).
BAR = 4 * 60 / 121.9
DEMO_BGM, DEMO_BGM_FROM = "battle_japanese_2", 0.43  # 첫 박
WIDE = (1.1, (960, 491), (960, 491))
TEAM = (1.45, (670, 400), (670, 400))
EVENT = (2.7, (960, 270), (960, 270))  # 그림만. 게임 제목은 화면 밖으로
DEMO = [
    ("t1_party", "lineup", 2.46, 1, WIDE, ("", "영웅 셋, 한 팀", "top")),
    ("t1_party", "cleopatra!", 0.1, 1, (1.15, (850, 470), (1050, 470)), ("마지막 파라오", "독으로 무너뜨리고")),
    ("t1_party", "napoleon!", -0.4, 1, WIDE, ("아우스터리츠의 태양", "대포로 몰아치고")),
    ("t1_party", "yi!", -0.4, 1.5, WIDE, ("불패의 통제사", "쌓은 방어로 되받아친다")),
    ("t2_synergy", "iron_march", 0.0, 1, WIDE, ("", "함께 싸우면 더 강하다", "top")),
    ("t2_synergy", "iron_march!", -0.7, 1.5, TEAM, ("시너지 · 철벽 진군", "사기가 오르면 방어도 오른다")),
    ("t2_synergy", "holy_poison!", -0.45, 1.5, (1.2, (880, 450), (880, 450)), ("시너지 · 성스러운 독", "독을 걸면 팀이 회복한다")),
    ("t2_synergy", "joint3", 1.5, 1.5, WIDE, ("시너지 · 수륙 협공", "대포와 기병이 함께 공격한다")),
    ("t3_run", "map", 0.7, 1, (1.7, (950, 762), (950, 762)), ("", "매번 달라지는 길", "top")),
    ("t3_run", "oni_shogi", 0.0, 1, EVENT, ("", "오니와 장기를 두고")),
    ("t3_run", "hades_contract", 0.0, 1, EVENT, ("", "하데스와 계약을 맺고")),
    ("t3_run", "shop", 0.6, 1, (1.6, (960, 397), (960, 397)), ("", "상점에서 덱을 채우고")),
    ("t3_run", "recruit", 0.4, 1, (1.15, (960, 611), (960, 611)), ("", "새 동료를 맞는다")),
    ("t1_party", "musashi!", -0.3, 1, WIDE, ("두 자루의 검객", "쌍검으로 베고")),
    ("t1_party", "genghis!", 0.1, 1.5, WIDE, ("초원의 정복자", "기병으로 휩쓸고")),
    ("t1_party", "joan!", 0.0, 1, WIDE, ("오를레앙의 성녀", "성스러운 불로 태운다")),
    ("t4_boss", "greek.hydra!", -0.4, 2, (1.3, (1050, 420), (1050, 420)), ("", "몰릴수록 머리가 늘어난다")),
    ("t4_boss", "japanese.yamata_no_orochi!", -0.6, 2, (1.3, (1080, 420), (1080, 420)), ("", "궁지에 몰리면 모습이 바뀐다")),
    ("t4_boss", "final!", -0.2, 2, WIDE, None),
    (None, "", 0.0, 2.5, None, ("신화에 맞서는 덱빌딩 로그라이크", "Of Myth and Memory")),
]
LIFT = {"map": 1.4, "japanese.yamata_no_orochi!": 1.25}  # 어두운 장면만 밝게(감마)
FONT = REPO / "assets/pixel/fonts/Galmuri14.woff"  # Galmuri11-Bold 는 "통"이 "동"으로 읽힌다

def run(args):
    subprocess.run([str(a) for a in args], check=True)


def seconds(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=duration", "-of", "csv=p=0", str(path)],
                         check=True, capture_output=True, text=True).stdout
    return float(out.strip().strip(","))


def cut(src, dst, start, length, fade):
    """한 조각을 자른다. 소리는 짧게 여닫아 딱 소리가 나지 않게 한다."""
    v = f"fade=t=in:d={fade},fade=t=out:st={length - fade:.3f}:d={fade}" if fade else "null"
    run(FFMPEG + ["-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", src, "-vf", v,
                  "-af", f"afade=t=in:d=0.05,afade=t=out:st={length - 0.12:.3f}:d=0.12", *VIDEO, "-threads", "3", "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2", dst])


def words(text, dst, center=False):
    """도트 글꼴을 원래 크기의 정수배로 찍는다. 글이 읽히게 아래를 어둡게 한다."""
    from PIL import Image, ImageDraw, ImageFont
    page = Image.new("RGBA", (1920, 1080))
    small, big = text[:2]
    top = len(text) > 2
    if not center:
        shade = Image.new("L", (1, 1080))
        for y in range(1080):
            shade.putpixel((0, y), int(190 * min(1, max(0, (330 - y if top else y - 750) / 220))))
        page.paste((13, 10, 28, 255), (0, 0), shade.resize((1920, 1080)))
    rows = [(small, 3 if big else 4, (232, 190, 92), 838 if big else 905), (big, 6, (245, 238, 220), 86 if top else 892)]
    if center:
        rows = [(big, 10, (240, 206, 110), 400), (small, 3, (245, 238, 220), 615)]
    for line, k, color, y in rows:
        if not line:
            continue
        font = ImageFont.truetype(str(FONT), 15 * k)  # 글꼴의 점 하나가 k픽셀이 되어 번지지 않는다
        w = int(font.getlength(line) / k) + 5
        dot = Image.new("L", (w * k, 22 * k))
        for x in (2, 3):  # 한 점 밀어 겹쳐 굵게
            ImageDraw.Draw(dot).text((x * k, 2 * k), line, font=font, fill=255)
        at = ((1920 - w * k) // 2, y)
        page.paste((13, 10, 28, 255), (at[0] + k, at[1] + k), dot)
        page.paste(color + (255,), at, dot)
    page.save(dst)


def framed(src, dst, start, length, view, text, lift=1.0):
    """화면을 당겨 따라가며 자르고 글을 얹는다."""
    zoom, a, b = view
    w, h = round(1920 * zoom / 2) * 2, round(1080 * zoom / 2) * 2
    k = f"(1-pow(1-min(t/{length * 0.6:.3f},1),3))"  # 빨리 따라가고 천천히 멈춘다
    def path(i, limit, half):
        p, q = [min(max(c[i] * zoom - half, 0), limit) for c in (a, b)]
        return f"{p:.1f}+({q - p:.1f})*{k}"
    graph = f"[0:v]scale={w}:{h}:flags=lanczos,crop=1920:1080:'{path(0, w - 1920, 960)}':'{path(1, h - 1080, 540)}',eq=gamma={lift},setsar=1"
    inputs = ["-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", src]
    if text:
        png = dst.with_suffix(".png")
        words(text, png)
        inputs += ["-loop", "1", "-framerate", "60", "-t", f"{length:.3f}", "-i", png]
        graph += "[v];[1:v]fade=t=in:d=0.15:alpha=1[t];[v][t]overlay=shortest=1"
    run(FFMPEG + [*inputs, "-filter_complex", graph + "[o]", "-map", "[o]", "-map", "0:a", "-frames:v", str(round(length * 60)),
                  "-af", f"afade=t=in:d=0.05,afade=t=out:st={length - 0.12:.3f}:d=0.12", *VIDEO, "-threads", "3",
                  "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2", dst])


def end_card(src, dst, start, length, text):
    """마지막 장면을 흐리고 어둡게 깔고 제목을 띄운다."""
    png = dst.with_suffix(".png")
    words(text, png, True)
    run(FFMPEG + ["-ss", f"{start:.3f}", "-i", src, "-loop", "1", "-framerate", "60", "-i", png, "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
                  "-filter_complex", f"[0:v]trim=end_frame=1,loop=-1:1,setpts=N/60/TB,gblur=sigma=14,eq=brightness=-0.12,setsar=1[v];[1:v]fade=t=in:d=0.3:alpha=1[t];"
                  f"[v][t]overlay,fade=t=out:st={length - 0.8:.3f}:d=0.8[o]",
                  "-map", "[o]", "-map", "2:a", "-frames:v", str(round(length * 60)), "-t", f"{length:.3f}", *VIDEO, "-c:a", "pcm_s16le", dst])


def join(parts, dst, tmp):
    lst = tmp / "list.txt"
    lst.write_text("".join(f"file '{p}'\n" for p in parts))
    run(FFMPEG + ["-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", dst])


def music(names, length, dst, tail=1.5, skip=0.0):
    """곡을 2초씩 겹쳐 이어 length 초를 채운다."""
    tracks, have = [], 0.0
    while have < length + skip + 0.1:
        track = BGM / f"bgm_{names[len(tracks) % len(names)]}.mp3"
        d = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(track)],
                                 check=True, capture_output=True, text=True).stdout)
        have += d - (2.0 if tracks else 0.0)
        tracks.append(track)
    graph, last = "", "0:a"
    for i in range(1, len(tracks)):
        graph += f"[{last}][{i}:a]acrossfade=d=2:c1=tri:c2=tri[x{i}];"
        last = f"x{i}"
    gain = 0 if names[0].startswith(("battle", "boss")) else 5  # 메뉴 구간은 효과음이 적어 작게 들린다
    graph += f"[{last}]volume={gain}dB,aresample=48000,atrim={skip:.3f}:{skip + length:.3f},asetpts=PTS-STARTPTS,afade=t=in:d=0.6,afade=t=out:st={max(0, length - tail):.3f}:d={tail}[out]"
    run(FFMPEG + sum([["-i", t] for t in tracks], []) + ["-filter_complex", graph, "-map", "[out]", "-ac", "2", "-c:a", "pcm_s16le", dst])


def finish(picture, bed, dst, bgm_db):
    """효과음과 음악을 섞고 -16 LUFS 로 맞춘다."""
    mix = f"[1:a]volume={bgm_db}dB[m];[0:a][m]amix=inputs=2:duration=first:normalize=0"
    probe = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(picture), "-i", str(bed), "-filter_complex", mix + ",ebur128[o]", "-map", "[o]", "-f", "null", "-"],
                           capture_output=True, text=True, check=True).stderr
    now = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", probe)[-1])
    run(FFMPEG + ["-i", picture, "-i", bed, "-filter_complex", mix + f",volume={-16 - now:.2f}dB,alimiter=limit=0.6:level=false,aresample=48000[o]",
                  "-map", "0:v", "-map", "[o]", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", dst])
    print(f"음량 {now} → -16 LUFS")


def marks(raw, scene):
    found, name = {}, None
    for t, text in re.findall(r"^MARK ([\d.]+) (.*)$", (raw / f"{scene}.log").read_text(), re.M):
        if text.startswith("IN "):
            name = text[3:]
            found[name] = float(t)
        elif text.startswith("DROP ") and name:
            found.setdefault(name + "!", float(t))
    return found


def main():
    kind, raw, dst = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    with tempfile.TemporaryDirectory(dir=raw.parent) as t, cf.ThreadPoolExecutor(3) as pool:
        tmp = Path(t)
        jobs, beds, chapters, at = [], [], [], 0.0
        if kind == "guide":
            for n, (names, scenes) in enumerate(GUIDE):
                span = 0.0
                for scene, chapter in scenes:
                    d = seconds(raw / f"{scene}.mov")
                    if chapter:
                        chapters.append(f"{int(at + span) // 60}:{int(at + span) % 60:02d} {chapter}")
                    jobs.append((raw / f"{scene}.mov", tmp / f"{scene}.mov", 0.0, d, 0.25))
                    span += d
                beds.append((names, span, tmp / f"bed{n}.wav"))
                at += span
        else:
            spots, last = [], None
            for i, (scene, name, skip, bars, view, text) in enumerate(DEMO):
                length = round((at + bars * BAR) * 60) / 60 - round(at * 60) / 60  # 프레임 반올림이 쌓이지 않게
                out = tmp / f"{i:02d}.mov"
                if scene:
                    start = marks(raw, scene)[name] + skip
                    spots.append((framed, raw / f"{scene}.mov", out, start, length, view, text, LIFT.get(name, 1.0)))
                    last = (raw / f"{scene}.mov", start + length)
                else:
                    spots.append((end_card, last[0], out, last[1], length, text))
                jobs.append((None, out))
                at += bars * BAR
            list(pool.map(lambda c: c[0](*c[1:]), spots))
            music([DEMO_BGM], at, tmp / "bed.wav", 2.5, DEMO_BGM_FROM)
            beds.append((None, at, tmp / "bed.wav"))
        if kind == "guide":
            list(pool.map(lambda j: cut(*j), jobs))
            list(pool.map(lambda b: music(*b), beds))
        join([j[1] for j in jobs], tmp / "all.mov", tmp)
        join([b[2] for b in beds], tmp / "bed_all.wav", tmp)
        finish(tmp / "all.mov", tmp / "bed_all.wav", dst, -10 if kind == "guide" else -3)
    if chapters:
        dst.with_suffix(".chapters.txt").write_text("\n".join(chapters) + "\n")
        print("\n".join(chapters))
    print(f"{dst} {seconds(dst):.1f}초")


main()
