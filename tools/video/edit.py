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
    (["battle_egyptian_1", "battle_japanese_1", "battle_norse_1"], [("s04_napoleon", "영웅: 나폴레옹"), ("s05_cleopatra", "영웅: 클레오파트라"),
        ("s06_yi", "영웅: 이순신"), ("s07_joan", "영웅: 잔 다르크"), ("s08_genghis", "영웅: 칭기즈 칸"), ("s09_musashi", "영웅: 미야모토 무사시")]),
    (["battle_greek_2"], [("s10_synergy", "조합 효과")]),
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

# 데모 영상: (장면, 표시, 앞에서 버릴 초, 쓸 초)
DEMO = [
    ("d3_foes", "japanese.shuten_doji", 1.2, 2.8), ("d2_menus", "t1", 0, 2.6), ("d2_menus", "select", 0, 2.7), ("d2_menus", "t2", 0, 1.9),
    ("d1_heroes", "napoleon", 0.7, 2.4), ("d1_heroes", "cleopatra", 0.7, 2.7), ("d1_heroes", "yi", 0.7, 2.6),
    ("d1_heroes", "joan", 0.7, 2.6), ("d1_heroes", "genghis", 0.7, 3.2), ("d1_heroes", "musashi", 0.7, 3.2),
    ("d2_menus", "t3", 0, 1.9), ("d2_menus", "codex", 0, 2.4), ("d2_menus", "map", 0, 2.7),
    ("d2_menus", "t4", 0, 1.9), ("d3_foes", "wolves", 0.7, 2.6), ("d3_foes", "medusa", 0.7, 2.4), ("d3_foes", "bones", 0.5, 2.4),
    ("d2_menus", "t5", 0, 1.9), ("d3_foes", "greek.hydra", 1.2, 3.6), ("d3_foes", "norse.surtr", 1.2, 3.6),
    ("d3_foes", "egyptian.ra_horakhty", 1.2, 3.6),
    ("d3_foes", "japanese.yamata_no_orochi", 1.2, 4.0), ("d2_menus", "end", 0, 4.5),
]
DEMO_BGM = "boss_yamata_no_orochi_p3"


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


def join(parts, dst, tmp):
    lst = tmp / "list.txt"
    lst.write_text("".join(f"file '{p}'\n" for p in parts))
    run(FFMPEG + ["-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", dst])


def music(names, length, dst, tail=1.5):
    """곡을 2초씩 겹쳐 이어 length 초를 채운다."""
    tracks, have = [], 0.0
    while have < length + 0.1:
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
    graph += f"[{last}]volume={gain}dB,aresample=48000,atrim=0:{length:.3f},afade=t=in:d=0.6,afade=t=out:st={max(0, length - tail):.3f}:d={tail}[out]"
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
            for i, (scene, name, skip, length) in enumerate(DEMO):
                jobs.append((raw / f"{scene}.mov", tmp / f"{i:02d}.mov", marks(raw, scene)[name] + skip, length, 0.0))
                at += length
            beds.append(([DEMO_BGM], at, tmp / "bed.wav"))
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
