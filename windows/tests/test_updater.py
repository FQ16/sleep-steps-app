# -*- coding: utf-8 -*-
"""اختبارات المحدّث الداخلي بمحاكاة إصدار أحدث دون شبكة حقيقية."""
import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

def _energy_root():
    # جذر المشروع هو أول مجلد أب يحوي حزمة core، على ويندوز ولينكس
    # سواء شُغّلت الاختبارات من الجذر أو من مجلد tests أو عبر اكتشاف.
    for parent in Path(__file__).resolve().parents:
        if (parent / "core" / "__init__.py").is_file():
            return parent
    return Path(__file__).resolve().parent.parent


sys.path.insert(0, str(_energy_root()))
from core import updater  # noqa: E402


class FakeResponse(io.BytesIO):
    def __init__(self, payload, headers=None):
        super().__init__(payload)
        self.headers = headers or {"Content-Length": str(len(payload))}

    def __enter__(self):
        return self

    def __exit__(self, *args):
        self.close()


def release(tag, exe=b"NEW-EXE", sha=None, draft=False, prerelease=False):
    digest = sha if sha is not None else hashlib.sha256(exe).hexdigest()
    return {
        "tag_name": tag, "draft": draft, "prerelease": prerelease,
        "body": "notes",
        "assets": [
            {"name": "ENERGY.exe",
             "browser_download_url": "https://example.invalid/ENERGY.exe"},
            {"name": "ENERGY.exe.sha256",
             "browser_download_url": "https://example.invalid/ENERGY.exe.sha256"},
        ],
        "_exe": exe, "_sha": (digest + "  ENERGY.exe\n").encode(),
    }


class TestVersions(unittest.TestCase):
    def test_parse_and_compare(self):
        self.assertEqual(updater.parse_version("energy-windows-v2.4.1"), (2, 4, 1))
        self.assertTrue(updater.is_newer("2.4.0", "2.3.0"))
        self.assertFalse(updater.is_newer("2.3.0", "2.3.0"))
        self.assertFalse(updater.is_newer("2.2.9", "2.3.0"))
        self.assertFalse(updater.is_newer("garbage", "2.3.0"))


class TestPickRelease(unittest.TestCase):
    def test_picks_newest_windows_release_only(self):
        releases = [
            release("energy-windows-v2.4.0"),
            release("energy-windows-v2.5.0", draft=True),
            release("energy-ios-v9.9.9"),
            release("energy-windows-v2.4.2"),
            release("energy-windows-v2.3.0"),
        ]
        info = updater.pick_release(releases, "2.3.0")
        self.assertEqual(info["version"], "2.4.2")

    def test_none_when_current_is_latest(self):
        self.assertIsNone(updater.pick_release(
            [release("energy-windows-v2.3.0")], "2.3.0"))

    def test_missing_checksum_asset_ignored(self):
        rel = release("energy-windows-v2.4.0")
        rel["assets"] = rel["assets"][:1]
        self.assertIsNone(updater.pick_release([rel], "2.3.0"))


class TestDownloadVerify(unittest.TestCase):
    def opener_for(self, rel):
        def opener(request, timeout=None):
            url = request.full_url
            if url.endswith(".sha256"):
                return FakeResponse(rel["_sha"])
            if url.endswith("ENERGY.exe"):
                return FakeResponse(rel["_exe"])
            raise AssertionError(url)
        return opener

    def test_simulated_newer_release_downloads_and_verifies(self):
        rel = release("energy-windows-v2.4.0", exe=b"fake-new-energy-exe")
        info = updater.pick_release([rel], "2.3.0")
        self.assertEqual(info["version"], "2.4.0")
        with tempfile.TemporaryDirectory() as tmp:
            progress = []
            exe = updater.download_and_verify(
                info, tmp, opener=self.opener_for(rel),
                progress=lambda d, t: progress.append((d, t)))
            self.assertEqual(exe.read_bytes(), b"fake-new-energy-exe")
            self.assertTrue(progress)

    def test_bad_checksum_rejected_and_file_removed(self):
        rel = release("energy-windows-v2.4.0", exe=b"tampered",
                      sha="0" * 64)
        info = updater.pick_release([rel], "2.3.0")
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                updater.download_and_verify(
                    info, tmp, opener=self.opener_for(rel))
            self.assertFalse((Path(tmp) / "ENERGY.exe").exists())

    def test_check_for_update_with_fake_api(self):
        rel = release("energy-windows-v2.4.0")
        rel.pop("_exe"); rel.pop("_sha")
        payload = json.dumps([rel]).encode()

        def opener(request, timeout=None):
            return FakeResponse(payload)

        info = updater.check_for_update("2.3.0", opener=opener)
        self.assertEqual(info["version"], "2.4.0")


class TestApplyScript(unittest.TestCase):
    def test_script_waits_backs_up_and_rolls_back(self):
        script = updater.build_apply_script(
            r"C:\Users\a\AppData\Roaming\ENERGY\update\ENERGY.exe",
            r"C:\Users\a\Downloads\ENERGY.exe", 4242)
        self.assertIn("4242", script)
        self.assertIn(".backup", script)
        self.assertIn('move /y "%TARGET%" "%BACKUP%"', script)
        self.assertNotIn('copy /y "%NEW%" "%TARGET%"', script)
        self.assertIn(":rollback", script)
        self.assertIn('start "" "%TARGET%"', script)

    def test_apply_refuses_when_not_frozen_windows(self):
        # بيئة الاختبار ليست نسخة ويندوز مجمعة، فيجب الرفض بصدق
        self.assertFalse(updater.apply_update("whatever.exe"))


class FakeProc:
    def __init__(self, returncode=None):
        self.returncode = returncode

    def poll(self):
        return self.returncode


class TestInstallOnWindowsLock(unittest.TestCase):
    """محاكاة قفل ويندوز: الملف العامل لا يُكتب فوقه ولا يُحذف،
    وإعادة تسميته قد تصطدم بقفل مؤقت WinError 32 ثم تنجح."""

    def make(self, tmp):
        target = Path(tmp) / "ENERGY.exe"
        target.write_bytes(b"OLD-EXE")
        new = Path(tmp) / "download" / "ENERGY.exe"
        new.parent.mkdir()
        new.write_bytes(b"NEW-EXE")
        return new, target

    def test_installs_atomically_and_relaunches(self):
        with tempfile.TemporaryDirectory() as tmp:
            new, target = self.make(tmp)
            launched = []
            lock = {"tries": 0}

            def windows_rename(src, dst):
                # ويندوز: إعادة التسمية فوق موجود ممنوعة، وقفل
                # العملية العاملة يرفع WinError 32 أول محاولات.
                if Path(dst).exists():
                    err = PermissionError(32, "used by another process")
                    err.winerror = 32
                    raise err
                if Path(src) == target and lock["tries"] < 3:
                    lock["tries"] += 1
                    err = PermissionError(32, "used by another process")
                    err.winerror = 32
                    raise err
                Path(src).rename(dst)

            ok = updater.install_update(
                new, target,
                launcher=lambda exe: launched.append(Path(exe)) or FakeProc(),
                rename=windows_rename, sleep=lambda _s: None,
                health_wait=0.01)
            self.assertTrue(ok)
            self.assertEqual(target.read_bytes(), b"NEW-EXE")
            backup = Path(str(target) + ".backup")
            self.assertEqual(backup.read_bytes(), b"OLD-EXE")
            self.assertEqual(launched, [target])
            # التنظيف عند البدء التالي يحذف الاحتياطي بعد خروج القديم
            updater.cleanup_after_update(target)
            self.assertFalse(backup.exists())

    def test_restores_backup_when_new_exe_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            new, target = self.make(tmp)
            launched = []

            def launcher(exe):
                launched.append(Path(exe))
                # الجديد يموت فورًا، والقديم المستعاد يعمل
                return FakeProc(1 if len(launched) == 1 else None)

            ok = updater.install_update(
                new, target, launcher=launcher,
                sleep=lambda _s: None, health_wait=0.01)
            self.assertFalse(ok)
            self.assertEqual(target.read_bytes(), b"OLD-EXE")
            self.assertEqual(
                Path(str(target) + ".failed").read_bytes(), b"NEW-EXE")
            self.assertFalse(Path(str(target) + ".backup").exists())
            self.assertEqual(launched, [target, target])


if __name__ == "__main__":
    unittest.main()
