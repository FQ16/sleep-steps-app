# -*- coding: utf-8 -*-
"""الصوت والمقاطع عبر محرك الوسائط المضمّن مع كشف توفره."""
import os, subprocess, json
from pathlib import Path
from .common import out_path, result, require_file, human_size, find_ffmpeg, find_ffprobe

def _ff():
    ff = find_ffmpeg()
    if not ff:
        raise RuntimeError("محرك الوسائط غير متوفر في هذه الحزمة")
    return ff

def _run(args):
    proc = subprocess.run(args, capture_output=True, text=True)
    if proc.returncode != 0:
        tail = "\n".join(proc.stderr.strip().splitlines()[-4:])
        raise RuntimeError(f"فشلت المعالجة: {tail}")
    return proc

def media_info(file, out_dir):
    probe = find_ffprobe()
    if not probe:
        # بديل بلا أداة منفصلة: قراءة وصف محرك الوسائط نفسه
        src = require_file(file)
        proc = subprocess.run([_ff(), "-i", str(src)], capture_output=True, text=True)
        text = proc.stderr
        lines = [f"الحجم: {human_size(src.stat().st_size)}"]
        for line in text.splitlines():
            line = line.strip()
            if line.startswith(("Duration:", "Stream ", "Input ")):
                lines.append(line)
        if len(lines) < 2:
            raise RuntimeError("تعذرت قراءة معلومات هذا الملف")
        p = out_path(out_dir, "معلومات-الوسائط.txt")
        p.write_text("\n".join(lines), encoding="utf-8")
        return result([p], "\n".join(lines), {})
    proc = _run([probe, "-v", "quiet", "-print_format", "json",
                 "-show_format", "-show_streams", str(require_file(file))])
    data = json.loads(proc.stdout)
    fmt = data.get("format", {})
    lines = [f"المدة: {float(fmt.get('duration', 0)):.1f} ثانية",
             f"الحجم: {human_size(int(fmt.get('size', 0)))}",
             f"معدل البيانات: {fmt.get('bit_rate', '')}"]
    for s in data.get("streams", []):
        lines.append(f"مسار {s.get('codec_type')}: {s.get('codec_name')} "
                     f"{s.get('width', '')}x{s.get('height', '')} {s.get('sample_rate', '')}")
    p = out_path(out_dir, "معلومات-الوسائط.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines), {"duration": float(fmt.get("duration", 0))})

def trim(file, out_dir, start="0", end="", duration=""):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "-مقصوص" + src.suffix)
    args = [_ff(), "-y", "-ss", str(start), "-i", str(src)]
    if end:
        args += ["-to", str(end)]
    elif duration:
        args += ["-t", str(duration)]
    args += ["-c", "copy", str(p)]
    try:
        _run(args)
    except RuntimeError:
        args = [_ff(), "-y", "-ss", str(start), "-i", str(src)]
        if end:
            args += ["-to", str(end)]
        elif duration:
            args += ["-t", str(duration)]
        args.append(str(p)); _run(args)
    return result([p], "تم قص المقطع")

def merge_media(files, out_dir, fmt="mp4"):
    if len(files) < 2:
        raise ValueError("اختر ملفين على الأقل")
    listing = out_path(out_dir, "قائمة-الدمج.txt")
    listing.write_text("\n".join(f"file '{Path(f).resolve()}'" for f in files), encoding="utf-8")
    p = out_path(out_dir, "مدمج." + fmt)
    try:
        _run([_ff(), "-y", "-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy", str(p)])
    except RuntimeError:
        _run([_ff(), "-y", "-f", "concat", "-safe", "0", "-i", str(listing), str(p)])
    listing.unlink(missing_ok=True)
    return result([p], f"تم دمج {len(files)} ملف")

def convert_media(file, out_dir, fmt="mp4", quality=23):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "." + fmt)
    args = [_ff(), "-y", "-i", str(src)]
    if fmt in ("mp4", "mkv", "webm", "mov"):
        args += ["-crf", str(int(quality))]
    args.append(str(p)); _run(args)
    return result([p], f"تم التحويل بحجم {human_size(os.path.getsize(p))}")

def compress_media(file, out_dir, level="medium"):
    crf = {"light": 20, "medium": 26, "strong": 32, "extreme": 38}[level]
    scale = {"light": "1280", "medium": "960", "strong": "720", "extreme": "480"}[level]
    src = require_file(file); before = os.path.getsize(src)
    p = out_path(out_dir, src.stem + "-مضغوط.mp4")
    _run([_ff(), "-y", "-i", str(src), "-vf", f"scale='min({scale},iw)':-2",
          "-c:v", "libx264", "-crf", str(crf), "-preset", "fast",
          "-c:a", "aac", "-b:a", "96k", str(p)])
    after = os.path.getsize(p)
    return result([p], f"الحجم قبل {human_size(before)} وبعد {human_size(after)}")

def extract_audio(file, out_dir, fmt="mp3", bitrate="192k"):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "." + fmt)
    _run([_ff(), "-y", "-i", str(src), "-vn", "-b:a", bitrate, str(p)])
    return result([p], "تم استخراج الصوت")

def mute(file, out_dir):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "-بدون-صوت" + src.suffix)
    _run([_ff(), "-y", "-i", str(src), "-an", "-c:v", "copy", str(p)])
    return result([p], "تم كتم الصوت")

def replace_audio(video, audio, out_dir):
    v, a = require_file(video), require_file(audio)
    p = out_path(out_dir, v.stem + "-صوت-جديد.mp4")
    _run([_ff(), "-y", "-i", str(v), "-i", str(a), "-map", "0:v", "-map", "1:a",
          "-c:v", "copy", "-c:a", "aac", "-shortest", str(p)])
    return result([p], "تم استبدال الصوت")

def extract_frames(file, out_dir, every_seconds=2, fmt="jpg"):
    src = require_file(file)
    pattern = str(Path(out_dir) / ("لقطة-%04d." + fmt))
    Path(out_dir).mkdir(parents=True, exist_ok=True)
    _run([_ff(), "-y", "-i", str(src), "-vf", f"fps=1/{max(1,int(every_seconds))}", pattern])
    outs = sorted(Path(out_dir).glob("لقطة-*." + fmt))
    if not outs:
        raise RuntimeError("لم يتم استخراج لقطات")
    return result(outs, f"تم استخراج {len(outs)} لقطة")

def frame_at(file, out_dir, at="1"):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "-لقطة.jpg")
    _run([_ff(), "-y", "-ss", str(at), "-i", str(src), "-frames:v", "1", str(p)])
    return result([p], "تم استخراج اللقطة")

def make_gif(file, out_dir, start="0", duration=4, width=480, fps=12):
    src = require_file(file)
    p = out_path(out_dir, src.stem + ".gif")
    _run([_ff(), "-y", "-ss", str(start), "-t", str(duration), "-i", str(src),
          "-vf", f"fps={int(fps)},scale={int(width)}:-1:flags=lanczos", str(p)])
    return result([p], f"تم إنشاء الصورة المتحركة بحجم {human_size(os.path.getsize(p))}")

def change_speed(file, out_dir, factor=1.5):
    src = require_file(file); f = float(factor)
    if not 0.25 <= f <= 4:
        raise ValueError("السرعة بين ربع وأربعة أضعاف")
    p = out_path(out_dir, src.stem + "-سرعة" + src.suffix)
    atempo = f
    chain = []
    while atempo > 2:
        chain.append("atempo=2.0"); atempo /= 2
    while atempo < 0.5:
        chain.append("atempo=0.5"); atempo /= 0.5
    chain.append(f"atempo={atempo}")
    _run([_ff(), "-y", "-i", str(src), "-filter:v", f"setpts={1/f}*PTS",
          "-filter:a", ",".join(chain), str(p)])
    return result([p], f"تم تغيير السرعة إلى {f} ضعف")

def change_volume(file, out_dir, percent=150):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "-صوت-معدل" + src.suffix)
    _run([_ff(), "-y", "-i", str(src), "-filter:a", f"volume={int(percent)/100}",
          "-c:v", "copy", str(p)])
    return result([p], "تم تعديل مستوى الصوت")

def audio_trim(file, out_dir, start="0", duration=""):
    return trim(file, out_dir, start=start, duration=duration)

def normalize_audio(file, out_dir):
    src = require_file(file)
    p = out_path(out_dir, src.stem + "-موازن" + src.suffix)
    _run([_ff(), "-y", "-i", str(src), "-filter:a", "loudnorm", str(p)])
    return result([p], "تم توازن مستوى الصوت")
