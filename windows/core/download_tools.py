# -*- coding: utf-8 -*-
"""تحميل المقاطع عبر مكتبة مدمجة. هذا القسم وحده يحتاج اتصالًا."""
import os, json
from pathlib import Path
from .common import out_path, result, human_size, find_ffmpeg, ensure_dir

def _ydl(opts):
    import yt_dlp
    base = {"quiet": True, "no_warnings": True, "continuedl": True, "retries": 5,
            "fragment_retries": 5, "ignoreerrors": False}
    ff = find_ffmpeg()
    if ff:
        base["ffmpeg_location"] = str(Path(ff).parent)
    base.update(opts)
    return yt_dlp.YoutubeDL(base)

def analyze(url, out_dir):
    if not str(url).startswith(("http://", "https://")):
        raise ValueError("الصق رابطًا صحيحًا يبدأ ببروتوكول الويب")
    with _ydl({"skip_download": True}) as ydl:
        info = ydl.extract_info(url, download=False)
    if info.get("_type") == "playlist":
        entries = [e for e in info.get("entries", []) if e]
        lines = [f"قائمة تشغيل: {info.get('title', '')}", f"عدد المقاطع: {len(entries)}"]
        lines += [f"- {e.get('title', '')}" for e in entries[:30]]
        msg = "\n".join(lines)
    else:
        formats = []
        for f in info.get("formats", []):
            if f.get("height"):
                formats.append(f"{f['height']}p {f.get('ext', '')} {human_size(f.get('filesize') or f.get('filesize_approx') or 0)}")
        lines = [f"العنوان: {info.get('title', '')}",
                 f"المنصة: {info.get('extractor_key', '')}",
                 f"المدة: {info.get('duration', 0)} ثانية",
                 f"القناة: {info.get('uploader', '')}",
                 "الجودات المتاحة:"] + sorted(set(formats))
        msg = "\n".join(lines)
    p = out_path(out_dir, "تحليل-الرابط.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)

def _format_selector(quality, fmt):
    if quality == "best":
        return f"bestvideo[ext={fmt}]+bestaudio/bestvideo+bestaudio/best" if fmt else "bestvideo+bestaudio/best"
    h = quality.replace("p", "")
    return f"bestvideo[height<={h}]+bestaudio/best[height<={h}]/best"

def download(url, out_dir, quality="best", fmt="mp4", subtitles=False, thumbnail=False,
             playlist=False, max_items=0):
    ensure_dir(out_dir)
    opts = {"format": _format_selector(quality, fmt),
            "outtmpl": str(Path(out_dir) / "%(title).120s.%(ext)s"),
            "merge_output_format": fmt or "mp4",
            "noplaylist": not playlist,
            "writesubtitles": bool(subtitles), "writeautomaticsub": bool(subtitles),
            "subtitleslangs": ["ar", "en"], "writethumbnail": bool(thumbnail)}
    if max_items:
        opts["playlistend"] = int(max_items)
    before = {str(p) for p in Path(out_dir).iterdir()}
    with _ydl(opts) as ydl:
        info = ydl.extract_info(url, download=True)
    files = [str(p) for p in Path(out_dir).iterdir() if p.is_file() and str(p) not in before]
    return result(files, f"اكتمل التحميل: {info.get('title', '') if info else ''}")

def download_audio(url, out_dir, fmt="mp3", quality="192", playlist=False):
    ensure_dir(out_dir)
    opts = {"format": "bestaudio/best", "noplaylist": not playlist,
            "outtmpl": str(Path(out_dir) / "%(title).120s.%(ext)s"),
            "postprocessors": [{"key": "FFmpegExtractAudio", "preferredcodec": fmt,
                                "preferredquality": str(quality)}]}
    before = {str(p) for p in Path(out_dir).iterdir()}
    with _ydl(opts) as ydl:
        info = ydl.extract_info(url, download=True)
    files = [str(p) for p in Path(out_dir).iterdir() if p.is_file() and str(p) not in before]
    return result(files, f"اكتمل تحميل الصوت: {info.get('title', '') if info else ''}")

def download_batch(urls_text, out_dir, quality="best", audio_only=False):
    urls = [u.strip() for u in str(urls_text).splitlines() if u.strip()]
    if not urls:
        raise ValueError("الصق رابطًا واحدًا على الأقل")
    done, failed = [], []
    for u in urls:
        try:
            r = download_audio(u, out_dir) if audio_only else download(u, out_dir, quality=quality)
            done.extend(r["outputs"])
        except Exception as e:
            failed.append(f"{u}: {e}")
    msg = f"نجح {len(urls) - len(failed)} من {len(urls)}"
    if failed:
        msg += "\nالفاشلة:\n" + "\n".join(failed)
    return result(done, msg)
