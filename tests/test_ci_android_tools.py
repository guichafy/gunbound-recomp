"""Android input locks and target-aware Godot template selection."""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest

CI = Path(__file__).resolve().parents[1] / 'scripts/ci'
sys.path.insert(0, str(CI))
import bootstrap


class AndroidToolsTests(unittest.TestCase):
    def test_boot_retries_transient_adb_read_timeout_before_unlocking(self):
        import android_tools,subprocess
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);tools=dict(ANDROID_SDK_ROOT=str(root/'sdk'),EMULATOR='emulator',ADB='adb',AVDMANAGER='avdmanager')
            reads=[];unlocks=[]
            def run(args,**kwargs):
                if args[0]=='avdmanager':
                    folder=Path(args[args.index('--path')+1]);folder.mkdir(parents=True);(folder/'config.ini').touch()
                if args[-1]=='sys.boot_completed':
                    reads.append(kwargs['timeout'])
                    if len(reads)==1:raise subprocess.TimeoutExpired(args,15)
                if args[-3:]==['input','keyevent','82']:unlocks.append(args)
                return subprocess.CompletedProcess(args,0,'1\n','')
            with patch.object(android_tools.subprocess,'Popen') as process,patch.object(android_tools.subprocess,'run',side_effect=run),patch.object(android_tools.time,'sleep'):
                process.return_value.poll.return_value=None
                android_tools.boot(root,tools,24)
                process.return_value.terminate.assert_not_called()
            self.assertEqual(reads,[15,15])
            self.assertEqual(len(unlocks),1)

    def test_boot_persistent_adb_read_timeouts_still_expire_at_original_deadline(self):
        import android_tools,subprocess
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);tools=dict(ANDROID_SDK_ROOT=str(root/'sdk'),EMULATOR='emulator',ADB='adb',AVDMANAGER='avdmanager')
            reads=[]
            def run(args,**kwargs):
                if args[0]=='avdmanager':
                    folder=Path(args[args.index('--path')+1]);folder.mkdir(parents=True);(folder/'config.ini').touch()
                    return subprocess.CompletedProcess(args,0,'','')
                if kwargs.get('timeout') == 4:
                    self.assertNotIn('input', args)
                    return subprocess.CompletedProcess(args,1)
                self.assertEqual(args[-1],'sys.boot_completed','No unlock or input commands before readiness')
                reads.append(kwargs['timeout'])
                raise subprocess.TimeoutExpired(args,15)
            with patch.object(android_tools.subprocess,'Popen') as process,patch.object(android_tools.subprocess,'run',side_effect=run),patch.object(android_tools.time,'sleep'),patch.object(android_tools.time,'monotonic',side_effect=[0,0,17,300]):
                process.return_value.poll.return_value=None
                with self.assertRaisesRegex(TimeoutError,'boot timed out'):
                    android_tools.boot(root,tools,24)
                process.return_value.terminate.assert_called_once()
            self.assertEqual(reads,[15,15])

    def test_optional_input_diagnostics_record_denial_without_skipping_boot_checks(self):
        import android_tools,subprocess,json
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);tools=dict(ANDROID_SDK_ROOT=str(root/'sdk'),EMULATOR='emulator',ADB='adb',AVDMANAGER='avdmanager')
            def run(args,**kwargs):
                if args[0]=='avdmanager':
                    folder=Path(args[args.index('--path')+1]);folder.mkdir(parents=True);(folder/'config.ini').write_text('hw.keyboard=yes\n')
                if '/proc/bus/input/devices' in args:
                    if kwargs.get('check'):raise subprocess.CalledProcessError(1,args,output='',stderr='Permission denied')
                    return subprocess.CompletedProcess(args,1,'','Permission denied')
                return subprocess.CompletedProcess(args,0,'1\n','')
            with patch.object(android_tools.subprocess,'Popen') as process,patch.object(android_tools.subprocess,'run',side_effect=run) as commands:
                process.return_value.poll.return_value=None
                android_tools.boot(root,tools,24)
                self.assertTrue(any(c.args[0][-3:]==['input','keyevent','82'] and c.kwargs.get('check') for c in commands.call_args_list))
            evidence=root/'.tools/android-reports/boot-api24'
            status=json.loads((evidence/'input-observation-status.json').read_text())
            self.assertEqual(status['input-devices.txt']['returncode'],1)
            self.assertIn('Permission denied',(evidence/'input-devices.txt.stderr').read_text())

    def test_legacy_avd_is_normalized_for_touch_and_software_keyboard(self):
        import android_tools,subprocess
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);tools=dict(ANDROID_SDK_ROOT=str(root/'sdk'),EMULATOR='emulator',ADB='adb',AVDMANAGER='avdmanager')
            def run(args,**kwargs):
                if args[0]=='avdmanager':
                    folder=Path(args[args.index('--path')+1]);folder.mkdir(parents=True)
                    (folder/'config.ini').write_text('hw.keyboard=yes\nhw.lcd.width=320\nhw.lcd.height=640\nabi.type=x86_64\n')
                return subprocess.CompletedProcess(args,0,'1\n')
            with patch.object(android_tools.subprocess,'Popen') as process,patch.object(android_tools.subprocess,'run',side_effect=run):
                process.return_value.poll.return_value=None
                android_tools.boot(root,tools,24)
                args=process.call_args.args[0]
                self.assertIn('-show-kernel',args)
                self.assertNotIn('-logcat',args)
                self.assertEqual(args[args.index('-qemu')+1:],['-append','i8042.nokbd'])
            config=(root/'.tools/android/avd/gunbound-ci-api24.avd/config.ini').read_text()
            self.assertIn('hw.keyboard=no\n',config)
            self.assertEqual(config.count('hw.keyboard='),1)
            self.assertEqual(config.count('hw.lcd.width='),1)
            self.assertIn('hw.lcd.width=1280\n',config)
            self.assertIn('abi.type=x86_64\n',config)
            self.assertIn('hw.ramSize=2048\n',config)

    def test_boot_uses_modern_swiftshader_backend_and_confirms_android_ready(self):
        import android_tools
        from unittest.mock import patch
        import subprocess
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);sdk=root/'sdk'
            (sdk/'system-images/android-36/default/x86_64/data').mkdir(parents=True)
            (sdk/'system-images/android-36/default/x86_64/data/empty_data_disk').touch()
            tools=dict(ANDROID_SDK_ROOT=str(sdk),ANDROID_HOME=str(sdk),EMULATOR='emulator',ADB='adb')
            with patch.object(android_tools.subprocess,'Popen') as popen,patch.object(android_tools.subprocess,'run',return_value=subprocess.CompletedProcess([],0,'1\n')) as run:
                popen.return_value.poll.return_value=None
                android_tools.boot(root,tools,36)
                args=popen.call_args.args[0]
                self.assertEqual(args[args.index('-gpu')+1],'swangle','Linux swiftshader still uses legacy GLES; select ANGLE explicitly')
                self.assertIn('hw.ramSize=4096\n', (root / '.tools/android/avd/gunbound-ci-api36.avd/config.ini').read_text())
                self.assertNotIn('-show-kernel',args)
                self.assertNotIn('-logcat',args)
                self.assertEqual(args[args.index('-qemu')+1:],['-append','i8042.nokbd'],'The x86 PC keyboard must not impersonate phone hardware')
                self.assertTrue(any(call.args[0][-1:] == ['sys.boot_completed'] for call in run.call_args_list))

    def test_modern_image_without_userdata_uses_emulator_data_directory(self):
        import android_tools
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            sdk=root/'sdk'
            image=sdk/'system-images/android-36/default/x86_64'
            (image/'data').mkdir(parents=True)
            (image/'data/empty_data_disk').write_text('')
            avds=root/'avd'
            android_tools.write_modern_avd(sdk,avds,36)
            config=(avds/'gunbound-ci-api36.avd/config.ini').read_text()
            self.assertIn('image.sysdir.1=system-images/android-36/default/x86_64/',config)
            self.assertIn('hw.cpu.arch=x86_64',config)
            self.assertIn('hw.keyboard=no\n',config,'Touch smoke must expose the software IME')
            self.assertIn('hw.initialOrientation=landscape',config)
            self.assertIn(str((avds/'gunbound-ci-api36.avd').resolve()),(avds/'gunbound-ci-api36.ini').read_text())
            self.assertFalse((image/'userdata.img').exists(),'Never fabricate a system image')
            with self.assertRaises(ValueError):android_tools.write_modern_avd(sdk,avds,24)
            (image/'data/empty_data_disk').unlink()
            with self.assertRaises(ValueError):android_tools.write_modern_avd(sdk,avds,36)

    def test_unzipped_emulator_registers_as_an_installed_sdk_package(self):
        import android_tools
        import xml.etree.ElementTree as ET
        with tempfile.TemporaryDirectory() as temp:
            folder=Path(temp)
            (folder/'source.properties').write_text('Pkg.Revision=37.3.9\nPkg.Path=emulator\n')
            android_tools.register_emulator(folder,'37.3.9')
            package=ET.parse(folder/'package.xml').find('localPackage')
            self.assertEqual(package.attrib['path'],'emulator')
            self.assertEqual([n.text for n in package.find('revision')],['37','3','9'])
            with self.assertRaises(ValueError):android_tools.register_emulator(folder,'37.3.8')

    def test_android_templates_are_selected_on_linux(self):
        self.assertTrue(hasattr(bootstrap, 'template_members'), 'target-aware templates missing')
        self.assertEqual(bootstrap.template_members('Linux', 'android'), [
            'templates/version.txt', 'templates/android_debug.apk', 'templates/android_release.apk'])
        self.assertIn('templates/linux_release.x86_64', bootstrap.template_members('Linux'))
        self.assertIn('templates/macos.zip', bootstrap.template_members('Darwin'))
        with self.assertRaises(ValueError):
            bootstrap.template_members('Linux', 'typo')

    def test_sdk_metadata_must_match_exact_package_and_revision(self):
        path = CI / 'android_tools.py'
        self.assertTrue(path.exists(), 'Android tooling missing')
        spec = importlib.util.spec_from_file_location('android_tools_test', path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'source.properties').write_text('Pkg.Revision=36.1.0\nPkg.Path=build-tools;36.1.0\n')
            module.validate_package(root, 'build-tools;36.1.0', '36.1.0')
            with self.assertRaises(ValueError):
                module.validate_package(root, 'build-tools;36.1.0', '36.0.0')
            (root / 'source.properties').unlink()
            with self.assertRaises(ValueError):
                module.validate_package(root, 'build-tools;36.1.0', '36.1.0')

    def test_avd_api_matrix_is_pinned_and_rejects_other_images(self):
        import android_tools
        self.assertTrue(hasattr(android_tools,'image_package'),'AVD image selection missing')
        self.assertEqual(android_tools.image_package(24),'system-images;android-24;default;x86_64')
        self.assertEqual(android_tools.image_package(36),'system-images;android-36;default;x86_64')
        with self.assertRaises(ValueError):
            android_tools.image_package(35)

    def test_prepare_filters_emulator_system_images_by_requested_api(self):
        import android_tools, subprocess, tarfile, zipfile
        from unittest.mock import patch
        config = bootstrap.CONFIG['android']
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fake_jdk = root / 'jdk.tar.gz'
            with tarfile.open(fake_jdk, 'w:gz') as tar:
                java_bin = root / 'java'
                java_bin.write_text('#!/bin/sh\n')
                tar.add(java_bin, arcname='jdk-17/bin/java')

            def make_pkg_zip(pkg):
                archive = root / (pkg['package'].replace(';', '_') + '.zip')
                if not archive.exists():
                    top = 'pkg'
                    with zipfile.ZipFile(archive, 'w') as zf:
                        zf.writestr(f'{top}/source.properties',
                                    f"Pkg.Revision={pkg['revision']}\nPkg.Path={pkg['package']}\n")
                        if pkg['package'] == 'platform-tools':
                            zf.writestr(f'{top}/adb', 'x')
                        elif pkg['package'].startswith('build-tools;'):
                            for tool in ('apksigner', 'zipalign', 'aapt'):
                                zf.writestr(f'{top}/{tool}', 'x')
                return archive

            pkg_by_url = {p['url']: p for p in config['packages']}
            for apis, expected_present, expected_absent in [
                (None, ['system-images;android-24;default;x86_64', 'system-images;android-36;default;x86_64'], []),
                ((24,), ['system-images;android-24;default;x86_64'], ['system-images;android-36;default;x86_64']),
                ((36,), ['system-images;android-36;default;x86_64'], ['system-images;android-24;default;x86_64']),
            ]:
                downloaded = []
                def fake_download(url, target, expected, algorithm='sha256'):
                    if url == config['java']['url']:
                        return fake_jdk
                    pkg = pkg_by_url[url]
                    downloaded.append(pkg['package'])
                    return make_pkg_zip(pkg)

                real_stat = Path.stat
                expected_sizes = {pkg['package'].replace(';', '_') + '.zip': pkg['size'] for pkg in config['packages']}

                class SizeOverlay:
                    def __init__(self, base, size):
                        self._base = base
                        self.st_size = size
                    def __getattr__(self, attr):
                        return getattr(self._base, attr)

                def fake_stat(self_path, *args, **kwargs):
                    base = real_stat(self_path, *args, **kwargs)
                    if self_path.name in expected_sizes:
                        return SizeOverlay(base, expected_sizes[self_path.name])
                    return base

                run_root = root / ('run_' + ('all' if apis is None else str(apis[0])))
                with patch.object(android_tools.platform, 'system', return_value='Linux'), \
                     patch.object(android_tools.platform, 'machine', return_value='x86_64'), \
                     patch.object(android_tools.bootstrap, 'download', side_effect=fake_download), \
                     patch.object(Path, 'stat', fake_stat), \
                     patch.object(android_tools.subprocess, 'check_output', return_value=config['java']['version']):
                    android_tools.prepare(run_root, emulator=True, apis=apis)
                for pkg in expected_present:
                    self.assertIn(pkg, downloaded)
                for pkg in expected_absent:
                    self.assertNotIn(pkg, downloaded)

    def test_jdk_tar_allows_internal_links_but_rejects_escape_before_write(self):
        import io,tarfile
        import android_tools
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp);archive=root/'jdk.tar'
            with tarfile.open(archive,'w') as out:
                member=tarfile.TarInfo('jdk/legal/java.base/LICENSE');member.size=7
                out.addfile(member,io.BytesIO(b'license'))
                link=tarfile.TarInfo('jdk/legal/java.desktop/LICENSE');link.type=tarfile.SYMTYPE;link.linkname='../java.base/LICENSE';out.addfile(link)
            android_tools.safe_tar(archive,root/'out')
            self.assertEqual((root/'out/jdk/legal/java.desktop/LICENSE').read_bytes(),b'license')
            for target in ('../../../../escape','/etc/passwd'):
                with tarfile.open(archive,'w') as out:
                    member=tarfile.TarInfo('jdk/file');member.size=1;out.addfile(member,io.BytesIO(b'x'))
                    link=tarfile.TarInfo('jdk/link');link.type=tarfile.SYMTYPE;link.linkname=target;out.addfile(link)
                with self.assertRaises(ValueError):
                    android_tools.safe_tar(archive,root/'bad')
                self.assertFalse((root/'bad/jdk/file').exists())
