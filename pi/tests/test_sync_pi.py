"""Изолированные проверки: python3 pi/tests/test_sync_pi.py."""

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


PI = Path(__file__).resolve().parents[1]


class SyncPiTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        self.home = root / 'home'
        self.home.mkdir()
        self.agent = self.home / '.pi/agent'
        self.skills = self.home / '.agents/skills'
        self.repo = root / 'dotfiles/pi'
        shutil.copytree(PI, self.repo, ignore=shutil.ignore_patterns('skills', '__pycache__'))
        self.plugins = root / 'krapukhin-skills/plugins'
        for name in ('flow-spec', 'flow-plan', 'flow-tasks', 'flow-work', 'flow-review',
                     'handoff', 'procommit', 'weekly-review', 'free-expert-choose', 'fix-pi-open-tui'):
            plugin = 'flow' if name.startswith('flow-') else name
            folder = self.plugins / plugin / 'skills' / name
            folder.mkdir(parents=True)
            (folder / 'SKILL.md').write_text(f'---\nname: {name}\n---\n')
            if name in ('flow-spec', 'flow-plan', 'flow-review', 'flow-tasks'):
                (folder / 'template.md').touch()
            if name == 'free-expert-choose':
                (folder / 'scripts').mkdir()
                (folder / 'scripts/select_model.py').touch()
            if name == 'fix-pi-open-tui':
                (folder / 'footer.patch').touch()
        self.env = {'HOME': str(self.home), 'PATH': os.environ['PATH']}

    def sync(self, *args: str, code: int = 0) -> str:
        result = subprocess.run([self.repo / 'sync-pi', *args], env=self.env,
                                capture_output=True, text=True, cwd=self.home)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode, code, output)
        return output

    def test_check_install_repeat(self) -> None:
        self.sync('--check', code=1)
        self.assertEqual(list(self.home.iterdir()), [])
        self.sync()
        self.assertEqual(len(list(self.skills.iterdir())), 10)
        for skill in self.skills.iterdir():
            self.assertTrue(skill.is_symlink() and (skill / 'SKILL.md').is_file())
        self.assertTrue((self.agent / 'extensions/agent-guard.ts').is_symlink())
        self.assertFalse((self.agent / 'skills').is_symlink())
        before = {p: p.lstat().st_mtime_ns for p in self.home.rglob('*')}
        self.sync('--check')
        self.sync()
        self.assertEqual(before, {p: p.lstat().st_mtime_ns for p in self.home.rglob('*')})

    def test_conflict_backup_restore_and_unmanaged_files(self) -> None:
        old = self.agent / 'skills/procommit'
        old.mkdir(parents=True)
        (old / 'SKILL.md').write_text('local edit')
        extra = self.skills / 'orca-cli'
        extra.mkdir(parents=True)
        (extra / 'SKILL.md').write_text('third party')
        other = self.agent / 'skills/other'
        other.mkdir()
        config = self.agent / 'settings.json'
        config.write_text('{"defaultModel":"local-only"}')
        for args in [('--check',), ()]:
            self.assertIn('procommit', self.sync(*args, code=2))
            self.assertEqual(list(self.skills.iterdir()), [extra])
            self.assertFalse((self.agent / 'AGENTS.md').exists())
        self.sync('--links-only', '--replace')
        self.assertFalse(old.exists())
        self.assertTrue((self.skills / 'procommit').is_symlink())
        self.assertEqual(config.read_text(), '{"defaultModel":"local-only"}')
        backup, = self.agent.glob('sync-backup.*')
        self.sync('--restore', str(backup))
        self.assertEqual((old / 'SKILL.md').read_text(), 'local edit')
        self.assertEqual((extra / 'SKILL.md').read_text(), 'third party')
        self.assertTrue(other.is_dir())
        self.assertFalse((self.skills / 'procommit').is_symlink())

    def test_old_directory_link(self) -> None:
        legacy = self.repo / 'skills'
        legacy.mkdir()
        (legacy / 'flow-plan').mkdir()
        self.agent.mkdir(parents=True)
        (self.agent / 'skills').symlink_to(legacy)
        self.sync('--replace')
        self.assertTrue((legacy / 'flow-plan').is_dir())
        self.assertFalse((self.agent / 'skills').is_symlink())
        backup, = self.agent.glob('sync-backup.*')
        self.sync('--restore', str(backup))
        self.assertEqual((self.agent / 'skills').resolve(), legacy)

    def test_missing_source(self) -> None:
        self.plugins.rename(self.plugins.with_name('offline'))
        self.sync('--replace', code=2)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_missing_resource_blocks_replacement(self) -> None:
        old = self.skills / 'handoff'
        old.mkdir(parents=True)
        (self.plugins / 'flow/skills/flow-review/template.md').unlink()
        self.assertIn('template.md', self.sync('--replace', code=2))
        self.assertFalse(old.is_symlink())
        self.assertFalse(self.agent.exists())

    def test_restore_refuses_post_sync_edits(self) -> None:
        self.sync()
        backup, = self.agent.glob('sync-backup.*')
        config = self.agent / 'settings.json'
        config.write_text('{}')
        self.sync('--restore', str(backup), code=2)
        self.assertEqual(config.read_text(), '{}')
        self.assertTrue((self.skills / 'flow-work').is_symlink())

    def test_foreign_skills_link_is_not_followed(self) -> None:
        self.agent.mkdir(parents=True)
        other = self.home / 'outside'
        other.mkdir()
        (self.agent / 'skills').symlink_to(other)
        self.sync('--replace', code=2)
        self.assertEqual(list(other.iterdir()), [])
        self.assertEqual((self.agent / 'skills').resolve(), other)

    def test_custom_profile_and_keys(self) -> None:
        profile = self.home / 'custom'
        profile.mkdir()
        self.env['PI_CODING_AGENT_DIR'] = str(profile)
        models = profile / 'models.json'
        provider = next(iter(json.loads((self.repo / 'models.shared.json').read_text())['providers']))
        models.write_text(json.dumps({'providers': {provider: {'apiKey': 'local-key'}}}))
        self.assertNotIn('local-key', self.sync())
        self.assertEqual(json.loads(models.read_text())['providers'][provider]['apiKey'], 'local-key')
        self.assertTrue((profile / 'skills/handoff').is_symlink())
        self.assertFalse(self.skills.exists())
        self.sync('--check')
        backup, = profile.glob('sync-backup.*')
        self.sync('--restore', str(backup))
        self.assertEqual(json.loads(models.read_text()), {'providers': {provider: {'apiKey': 'local-key'}}})


if __name__ == '__main__':
    unittest.main()
