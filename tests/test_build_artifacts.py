import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1]/'scripts/build_artifacts.py'
SPEC = importlib.util.spec_from_file_location('build_artifacts',SCRIPT)
artifacts = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(artifacts)


class ExportBindingTests(unittest.TestCase):
    def setUp(self):
        self.info = {'commit':'current-source','godot':'4.7.stable.fixture','built_at':'fixture'}

    def make_build(self, root, platform):
        build = root/platform
        build.mkdir()
        (build/artifacts.EXECUTABLES[platform]).write_bytes(b'export fixture')
        return build

    def test_completed_platforms_are_bound_to_exact_source_and_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            for platform in artifacts.EXECUTABLES:
                build = self.make_build(Path(directory),platform)
                artifacts.stamp_export(build,platform,self.info)
                self.assertEqual(artifacts.verify_export(build,platform,self.info)['commit'],'current-source')

    def test_shared_new_build_info_cannot_relabel_an_old_platform(self):
        with tempfile.TemporaryDirectory() as directory:
            build = self.make_build(Path(directory),'windows')
            artifacts.stamp_export(build,'windows',dict(self.info,commit='older-source'))
            with self.assertRaisesRegex(RuntimeError,'Stale platform'):
                artifacts.verify_export(build,'windows',self.info)

    def test_modified_or_extra_output_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            build = self.make_build(Path(directory),'linux')
            artifacts.stamp_export(build,'linux',self.info)
            (build/'Geng-Watch.x86_64').write_bytes(b'replaced executable')
            with self.assertRaisesRegex(RuntimeError,'files changed'):
                artifacts.verify_export(build,'linux',self.info)
            artifacts.stamp_export(build,'linux',self.info)
            (build/'extra.pck').write_bytes(b'old unbound game pack')
            with self.assertRaisesRegex(RuntimeError,'files changed'):
                artifacts.verify_export(build,'linux',self.info)

    def test_outputs_without_completion_evidence_cannot_be_packaged(self):
        with tempfile.TemporaryDirectory() as directory:
            build = self.make_build(Path(directory),'web')
            with self.assertRaisesRegex(RuntimeError,'before packaging'):
                artifacts.verify_export(build,'web',self.info)


if __name__=='__main__': unittest.main()
