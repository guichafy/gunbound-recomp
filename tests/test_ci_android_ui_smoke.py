import importlib.util
from pathlib import Path
import unittest
import tempfile
from unittest.mock import Mock, patch

PATH=Path(__file__).resolve().parents[1]/'scripts/ci/android_ui_smoke.py'


class AndroidChargeTests(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location('ui_charge', PATH)
        self.ui = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.ui)
        fixtures = Path(__file__).parent / 'fixtures/android_ui'
        self.disabled = (fixtures / 'active_controls_api36.png').read_bytes()
        self.enabled = (fixtures / 'busy_controls_api36.png').read_bytes()
        self.region = dict(left=1120, top=700, width=48, height=47)
        self.anchor = dict(text='PASSAR', region=self.region)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.device = object.__new__(self.ui.Device)
        self.device.output = Path(folder.name)
        self.device.actions_attempted = []
        self.device.capture = Mock()
        self.device.run = Mock(return_value=self.enabled)
        sleep = patch.object(self.ui.time, 'sleep')
        sleep.start()
        self.addCleanup(sleep.stop)

    def test_charge_observes_enabled_marker_and_pass_on_the_same_frame(self):
        import android_native_ui
        # Replay control OCR from job 152278407682. Full-screen OCR read "vas}".
        header = 'level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext\n'
        row = '5\t1\t1\t1\t1\t1\t37\t88\t135\t40\t96.48\tPASS\n'
        self.device.run.side_effect = [self.disabled, self.enabled, '']
        with patch.object(android_native_ui, 'control_regions', return_value=[self.region]), \
                patch.object(self.ui, 'ocr_output', return_value=header+row) as ocr:
            self.device.attempt_player_charge('solo')
        self.assertEqual(self.device.run.call_count, 3)
        swipe = self.device.run.call_args.args
        self.assertEqual(swipe[:3], ('shell', 'input', 'swipe'))
        self.assertEqual(swipe[3:5], swipe[5:7])
        self.assertTrue(1216 <= int(swipe[3]) <= 1223 and 722 <= int(swipe[4]) <= 729)
        self.assertEqual(swipe[-1], '3500')
        self.assertTrue(ocr.called and all('-control' in c.args[0][1] for c in ocr.call_args_list))
        self.assertEqual(self.device.actions_attempted[0]['shot_outcome'], 'not-proven')
        self.device.capture.assert_called_once()

    def test_charge_timeout_distinguishes_disabled_from_unreadable(self):
        self.device.run.return_value = self.disabled
        with patch.object(self.ui.time, 'monotonic', side_effect=[0, 1, 26]), \
                patch.object(self.ui, 'control_targets', return_value=[self.anchor]):
            self.device.attempt_player_charge('solo')
        self.assertEqual(self.device.actions_attempted[0]['reason'], 'charge-control-disabled')
        with patch.object(self.ui.time, 'monotonic', side_effect=[0, 1, 2, 26]), \
                patch.object(self.ui, 'control_targets', side_effect=[[self.anchor], []]), \
                self.assertRaises(self.ui.CaptureTimeout):
            self.device.attempt_player_charge('jewel')
        self.assertEqual(len(self.device.actions_attempted), 1)
        self.assertTrue(all(c.args == ('exec-out', 'screencap', '-p') for c in self.device.run.call_args_list))

    def test_charge_retries_only_missing_observations_and_never_failed_input(self):
        self.device.run.side_effect = [self.enabled, self.enabled, RuntimeError('transport failed')]
        with patch.object(self.ui, 'control_targets', side_effect=[[], [self.anchor]]), \
                self.assertRaisesRegex(RuntimeError, 'transport failed'):
            self.device.attempt_player_charge('jewel')
        self.assertEqual(self.device.run.call_count, 3)
        self.assertEqual(self.device.run.call_args.args[:3], ('shell', 'input', 'swipe'))
        self.assertEqual(self.device.actions_attempted, [])
        self.device.capture.assert_not_called()

    def test_charge_rejects_ambiguous_and_expired_observations_before_input(self):
        for anchors, reason in [([self.anchor]*2, 'ambiguous'), ([self.anchor], 'expired'), ([], 'locate PASS')]:
            with self.subTest(reason=reason), patch.object(self.ui.time, 'monotonic', side_effect=[0, 1, 26]), \
                    patch.object(self.ui, 'control_targets', return_value=anchors), \
                    self.assertRaisesRegex(ValueError, reason):
                self.device.attempt_player_charge('solo')
            self.device.run.assert_called_once_with('exec-out', 'screencap', '-p', raw=True)
            self.device.run.reset_mock()
        self.assertEqual(self.device.actions_attempted, [])
        self.device.capture.assert_not_called()


class AndroidUISmokeTests(unittest.TestCase):
    def test_save_waits_for_settings_layout_after_keyboard_back(self):
        from unittest.mock import Mock, patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        ui=importlib.util.module_from_spec(spec);spec.loader.exec_module(ui)
        before=dict(left=949,top=689,width=106,height=13,text='Save changes')
        stale=dict(left=790,top=335,width=54,height=8,text='Save changes')
        restored=dict(left=950,top=690,width=104,height=12,text='Save changes')
        device=object.__new__(ui.Device)
        device.actions_attempted=[]
        device.locate_text=Mock(side_effect=[stale,restored])
        device.run=Mock()
        with patch.object(ui.time,'sleep'):
            target=device.tap_text(ui.SAVE_PATTERN,label='save-profile',wait_timeout=15,reference=before)
        self.assertEqual(target,restored)
        self.assertEqual(device.locate_text.call_count,2)
        device.run.assert_called_once_with('shell','input','tap','1002','696')

        device.locate_text=Mock(return_value=stale)
        device.run.reset_mock()
        with patch.object(ui.time,'monotonic',side_effect=[0,16]):
            with self.assertRaises(ui.CaptureTimeout):
                device.tap_text(ui.SAVE_PATTERN,label='save-profile',wait_timeout=15,reference=before)
        device.run.assert_not_called()

    def test_profile_capture_rejects_draft_and_requires_observed_lobby(self):
        import tempfile
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        ui=importlib.util.module_from_spec(spec);spec.loader.exec_module(ui)
        png=(Path(__file__).parent/'fixtures/android_ui/lobby_api36.png').read_bytes()
        device=object.__new__(ui.Device)
        device.run=lambda *args,**kwargs:png
        device.observations=[]
        with tempfile.TemporaryDirectory() as temp:
            device.output=Path(temp)
            with patch.object(ui,'ocr_output',return_value='Nickname\nAndroid42|'),patch.object(ui,'native_targets',return_value=[]),patch.object(ui.time,'monotonic',side_effect=[0,31]):
                with self.assertRaises(ui.CaptureTimeout):
                    device.capture('profile-saved',r'\bAndroid42\b',require_lobby=True)
            self.assertEqual(device.observations,[])
            with patch.object(ui,'ocr_output',side_effect=['Nickname\nAndroid42|','Android42']),patch.object(ui,'native_targets',side_effect=[[],[dict(text='CREATE')]]) as native,patch.object(ui.time,'sleep'):
                observer=device.capture('profile-persisted',r'\bAndroid42\b',require_lobby=True)
            self.assertEqual(observer,'Android42')
            self.assertEqual([call.args[1] for call in native.call_args_list],['CREATE','CREATE'])
            self.assertEqual(device.observations[0]['screenshot'],'profile-persisted.png')

    def test_final_ui_reobserves_pause_before_tapping_during_battle_effects(self):
        from unittest.mock import Mock, patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        ui=importlib.util.module_from_spec(spec);spec.loader.exec_module(ui)
        observer=object.__new__(ui.Device)
        observer.actions_attempted=[]
        observer.run=Mock()
        found=dict(left=1227,top=118,width=35,height=9,text='PAUSE')
        observer.locate_text=Mock(side_effect=[ValueError('OCR target is missing'),found])
        device=Mock()
        device.run.return_value=''

        class ObservedPause(Exception):
            pass

        def tap(pattern,label,**kwargs):
            if label=='solo-touch-pause':
                observer.tap_text(pattern,label=label,**kwargs)
                raise ObservedPause

        device.tap_text.side_effect=tap
        with patch.object(ui.time,'sleep'),self.assertRaises(ObservedPause):
            ui.final_ui(device,Path('candidate.apk'),'com.chafy.gunboundrecomp.ci')
        self.assertEqual(observer.locate_text.call_count,2)
        observer.run.assert_called_once_with('shell','input','tap','1244','122')

    def test_ocr_has_one_worker_without_changing_the_timeout_or_parent_environment(self):
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        with patch.dict(m.os.environ,{'OMP_THREAD_LIMIT':'8','OCR_TEST_MARKER':'preserved'}),patch.object(m.subprocess,'check_output',return_value='text') as run:
            self.assertEqual(m.ocr_output(['tesseract','screen.png','stdout']),'text')
            self.assertEqual(run.call_args.kwargs['env']['OMP_THREAD_LIMIT'],'1')
            self.assertEqual(run.call_args.kwargs['env']['OCR_TEST_MARKER'],'preserved')
            self.assertEqual(run.call_args.kwargs['timeout'],30)
            self.assertEqual(m.os.environ['OMP_THREAD_LIMIT'],'8')

    def test_ocr_passes_cannot_join_distant_camera_and_on_labels(self):
        import struct,tempfile,re
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        png=(Path(__file__).parent/'fixtures/android_ui/active_controls_api36.png').read_bytes()
        device=object.__new__(m.Device);device.observations=[];device.run=lambda *args,**kwargs:png
        with tempfile.TemporaryDirectory() as temp,patch.object(m.subprocess,'check_output',return_value='CAMERA'),patch.object(m,'enhanced_ocr',return_value='ON'),patch.object(m,'control_targets',return_value=[]):
            device.output=Path(temp)
            text=device.capture('camera',r'CAMERA')
            self.assertIsNone(re.search(m.CAMERA_ON_PATTERN,text,re.I))

    def test_os_onboarding_target_requires_system_package_title_and_unique_button(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        xml='<hierarchy><node package="com.android.systemui" text="Viewing full screen"/><node package="com.android.systemui" text="Got it" clickable="true" enabled="true" bounds="[840,165][916,215]"/></hierarchy>'
        self.assertEqual(m.system_tip_target(xml),dict(left=840,top=165,width=76,height=50,text='Got it'))
        self.assertIsNone(m.system_tip_target(xml.replace('com.android.systemui','com.chafy.gunboundrecomp.ci')))
        self.assertIsNone(m.system_tip_target(xml.replace('Viewing full screen','Game settings')))
        with self.assertRaises(ValueError):m.system_tip_target(xml.replace('</hierarchy>',xml.split('<hierarchy>')[1]))
        with self.assertRaises(ValueError):m.system_tip_target(xml.replace('[840,165][916,215]','[916,215][840,165]'))

    def test_window_read_repeats_once_after_transport_drop_but_input_never_does(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        import subprocess
        import tempfile
        from unittest import mock
        calls=[];drops=[1]
        def adb(command,**_):
            calls.append(command[3:])
            if 'cat' in command or 'input' in command:
                if drops[0]:
                    drops[0]-=1
                    raise subprocess.CalledProcessError(255,command,output='')
                return '<hierarchy/>'
            return ''
        with tempfile.TemporaryDirectory() as folder,mock.patch.object(m.subprocess,'check_output',adb):
            device=m.Device.__new__(m.Device);device.adb='adb';device.serial='emulator-5554';device.output=Path(folder)
            self.assertIsNone(device.system_tip_target())
            self.assertEqual(sum('cat' in call for call in calls),2)
            self.assertIn(['wait-for-device'],calls)
            drops[0]=2
            with self.assertRaises(RuntimeError):device.system_tip_target()
            calls.clear();drops[0]=1
            with self.assertRaises(RuntimeError):device.run('shell','input','tap','1','1')
            self.assertEqual(len(calls),1)

    def test_window_cleanup_survives_a_transport_drop_at_any_command(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        import subprocess
        import tempfile
        from unittest import mock
        # Before the dump, dump, cat and the final cleanup.
        for dropped in range(4):
            calls=[]
            def adb(command,**_):
                if 'wait-for-device' not in command:
                    calls.append(command[3:])
                    if len(calls)==dropped+1:
                        raise subprocess.CalledProcessError(255,command,output='')
                return '<hierarchy/>' if 'cat' in command else ''
            with self.subTest(dropped=dropped),tempfile.TemporaryDirectory() as folder,mock.patch.object(m.subprocess,'check_output',adb):
                device=m.Device.__new__(m.Device);device.adb='adb';device.serial='emulator-5554';device.output=Path(folder)
                self.assertIsNone(device.system_tip_target())
                self.assertEqual(calls[dropped],calls[dropped+1])
                self.assertEqual(len(calls),5)

    def test_only_reads_repeat_when_the_transport_drops_after_the_answer(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        import subprocess
        from unittest import mock
        reads=[('shell','getprop','ro.product.cpu.abi'),('exec-out','screencap','-p'),('shell','dumpsys','input_method'),
               ('shell','pidof','app'),('logcat','-d','--pid=1')]
        actions=[('shell','input','tap','1','1'),('shell','input','keyevent','KEYCODE_BACK'),('shell','am','start','-W','-n','app/.Main'),
                 ('shell','am','force-stop','app'),('install','-r','a.apk'),('uninstall','app'),('logcat','-c')]
        for code in (255,1):
            for args in reads+actions:
                calls=[]
                def adb(command,**_):
                    calls.append(tuple(command[3:]))
                    if calls.count(args)==1 and calls[-1]==args:
                        raise subprocess.CalledProcessError(code,command,output='x86_64')
                    return 'x86_64'
                with self.subTest(args=args,code=code),mock.patch.object(m.subprocess,'check_output',adb):
                    device=m.Device.__new__(m.Device);device.adb='adb';device.serial='emulator-5554'
                    if args in reads and code==255:
                        self.assertEqual(device.run(*args),'x86_64')
                        self.assertEqual(calls,[args,('wait-for-device',),args])
                    else:
                        with self.assertRaises(RuntimeError):device.run(*args)
                        self.assertEqual(calls,[args])

    def test_camera_pan_reobserves_a_turn_reset_before_one_bounded_new_gesture(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class Frames:
            size=(1280,800)
            actions_attempted=[]
            taps=[]
            swipes=[]
            reads=0
            def capture(self,label,pattern,**kwargs):
                self.reads+=1
                if self.reads==3:raise m.CaptureTimeout('Turn reset the camera')
                return 'CAMERA' if self.reads in [1,4] else 'CAMERA\nON'
            def tap_text(self,pattern,label):self.taps.append(pattern)
            def run(self,*args):self.swipes.append(args)
        frames=Frames()
        m.Device.pan_camera(frames,'solo')
        self.assertEqual(len(frames.swipes),2)
        self.assertEqual(len(frames.taps),2)
        self.assertEqual(frames.actions_attempted[-1]['outcome'],'gesture-delivered-camera-mode-visible')
        self.assertEqual(frames.actions_attempted[-1]['attempts'],2)

    def test_camera_on_can_wrap_inside_one_target_without_accepting_distant_words(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        header='level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext\n'
        camera='5\t1\t1\t1\t1\t1\t100\t100\t60\t16\t95\tCAMERA\n'
        on='5\t1\t2\t1\t1\t1\t120\t122\t20\t16\t95\tON\n'
        target=m.text_target(header+camera+on,m.CAMERA_ON_PATTERN)
        self.assertEqual((target['left'],target['top'],target['width'],target['height']),(100,100,60,38))
        self.assertEqual(m.text_target(header+camera+on,r'CAMERA')['height'],16)
        hinted_camera=camera.replace('\t100\t100\t60\t16\t','\t29\t67\t146\t26\t')
        hinted_on=on.replace('\t120\t122\t20\t16\t','\t73\t120\t52\t25\t')
        self.assertEqual(m.text_target(header+hinted_camera+hinted_on,m.CAMERA_ON_PATTERN)['text'],'CAMERA ON')
        for distant in [on.replace('\t122\t','\t500\t'),on.replace('\t120\t','\t500\t')]:
            with self.assertRaisesRegex(ValueError,'missing'):m.text_target(header+camera+distant,m.CAMERA_ON_PATTERN)
        duplicate=camera.replace('\t100\t100\t','\t500\t100\t')+on.replace('\t120\t','\t520\t')
        with self.assertRaisesRegex(ValueError,'ambiguous'):m.text_target(header+camera+on+duplicate,m.CAMERA_ON_PATTERN)

    def test_api24_logs_preserve_all_application_pids_without_new_cli_flags(self):
        import tempfile
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class OldAndroid(m.Device):
            def __init__(self,output):self.output=output;self.calls=[]
            def run(self,*args):
                self.calls.append(args)
                if args==('shell','pidof','com.chafy.gunboundrecomp.ci'):return '222\n'
                if args==('shell','getprop','ro.build.version.sdk'):return '24\n'
                if args==('shell','am','get-current-user'):return '0\n'
                if args==('shell','dumpsys','package','com.chafy.gunboundrecomp.ci'):
                    return 'Packages:\n  Package [com.chafy.gunboundrecomp.ci] (abc):\n    userId=10123\n  Package [other.app] (def):\n    userId=10124\n'
                if args==('logcat','-d','-v','threadtime','-v','uid'):
                    return ('--------- beginning of main\n'
                            '11-15 12:00:00.001 10123 111 111 E godot: SCRIPT ERROR: earlier process\n'
                            '11-15 12:00:01.001 10124 333 333 I other: unrelated\n'
                            '11-15 12:00:02.001 10123 222 222 I godot: alive\n')
                raise AssertionError('Unsupported Android7 command: '+str(args))
        with tempfile.TemporaryDirectory() as temp:
            device=OldAndroid(Path(temp))
            with self.assertRaisesRegex(ValueError,'Android runtime error'):device.logs('com.chafy.gunboundrecomp.ci')
            logs=(Path(temp)/'logcat.txt').read_text()
            self.assertIn('earlier process',logs);self.assertIn('alive',logs);self.assertNotIn('unrelated',logs)

    def test_api24_log_parser_rejects_missing_uid_and_scopes_exact_package(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        dump='Packages:\n  Package [other.app] (a):\n    userId=10124\n  Package [wanted.app] (b):\n    userId=10123\nShared users:\n    userId=99999\n'
        self.assertEqual(m.legacy_package_uid(dump,'wanted.app'),'10123')
        with self.assertRaises(ValueError):m.legacy_package_uid(dump,'absent.app')
        with self.assertRaises(ValueError):m.legacy_uid_logs('11-15 12:00:00.001 111 111 I godot: UID missing\n','10123')
        self.assertEqual(m.legacy_uid_logs('--------- beginning of main\n','10123'),'')

    def test_camera_already_off_never_taps_an_obsolete_on_label(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class Frames:
            actions_attempted=[]
            reads=0
            def capture(self,*args,**kwargs):self.reads+=1;return 'CAMERA\nPAUSE'
            def tap_text(self,*args,**kwargs):raise ValueError('OCR target is missing')
        frames=Frames();m.Device.disable_camera(frames,'solo')
        self.assertEqual(frames.reads,1)
        self.assertEqual(frames.actions_attempted[-1]['attempts'],0)

    def test_camera_off_resynchronizes_visible_state_with_bounded_actions(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class Frames:
            actions_attempted=[]
            taps=[]
            reads=0
            def capture(self,label,pattern,**kwargs):
                self.reads+=1
                if self.reads==2:raise m.CaptureTimeout('Still CAMERA ON')
                return 'CAMERA ON\nPAUSE' if self.reads in [1,3] else 'CAMERA\nPAUSE'
            def tap_text(self,pattern,label):self.taps.append(pattern)
        frames=Frames()
        m.Device.disable_camera(frames,'solo')
        self.assertEqual(len(frames.taps),2)
        self.assertEqual(frames.actions_attempted[-1]['attempts'],2)

    def test_failed_ui_reports_first_error_without_token_or_second_command(self):
        import io
        from contextlib import redirect_stdout
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        with tempfile.TemporaryDirectory() as temp:
            output=Path(temp)
            apk=output/'test.apk'
            apk.touch()
            summary=output/'summary'
            argv=['android_ui_smoke.py','--apk',str(apk),'--app-id','com.example',
                  '--version','0.20.5','--token','private','--output',str(output)]
            with patch.dict(m.os.environ,GITHUB_STEP_SUMMARY=str(summary)),patch.object(m.sys,'argv',argv), \
                    patch.object(m,'Device',return_value=Mock(log_pid=None)),redirect_stdout(io.StringIO()) as log, \
                    patch.object(m,'final_ui',side_effect=ValueError('OCR CAMERA private\n::warning::bad')), \
                    self.assertRaises(ValueError):
                m.main()
            self.assertIn('::error',log.getvalue())
            self.assertIn('OCR CAMERA',summary.read_text())
            self.assertNotIn('private',summary.read_text()+log.getvalue())
            self.assertNotIn('::warning::',log.getvalue())

    def test_failed_new_run_cannot_leave_an_old_pass_report(self):
        import tempfile
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        with tempfile.TemporaryDirectory() as temp:
            output=Path(temp);report=output/'report.json';report.write_text('{"status":"passed"}')
            argv=['android_ui_smoke.py','--apk',str(output/'test.apk'),'--app-id','com.chafy.gunboundrecomp.ci','--version','0.20.5','--output',str(output)]
            with patch.object(m.sys,'argv',argv),patch.object(m,'Device',side_effect=RuntimeError('offline')):
                with self.assertRaisesRegex(RuntimeError,'offline'):m.main()
            self.assertFalse(report.exists(),'A failed rerun must remove the previous PASS')

    def test_camera_off_waits_for_rendered_on_label_to_disappear(self):
        import struct,tempfile
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        png=(Path(__file__).parent/'fixtures/android_ui/active_controls_api36.png').read_bytes()
        device=object.__new__(m.Device);device.observations=[]
        device.run=lambda *args,**kwargs:png
        with tempfile.TemporaryDirectory() as temp,patch.object(m.subprocess,'check_output',side_effect=['CAMERA ON\nPAUSE','CAMERA\nPAUSE']) as ocr,patch.object(m.time,'sleep'),patch.object(m,'enhanced_ocr',return_value=''),patch.object(m,'native_targets',return_value=[]),patch.object(m,'control_targets',return_value=[]):
            device.output=Path(temp)
            text=device.capture('camera-off',r'CAMERA',absent=r'CAMERA\s+ON')
            self.assertEqual(text.strip(),'CAMERA\nPAUSE')
            self.assertEqual(ocr.call_count,2)

    def test_smoke_rejects_personal_or_non_emulator_targets(self):
        self.assertTrue(PATH.exists(),'adb final APK smoke missing')
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        m.validate_emulator('emulator-5554','1','gunbound-ci-api36')
        m.validate_emulator('emulator-5590','1','gunbound_android_v1')
        for args in [('phone123','1','gunbound-ci-api36'),('emulator-5554','0','gunbound-ci-api36'),('emulator-5554','1','personal')]:
            with self.subTest(args=args),self.assertRaises(ValueError):
                m.validate_emulator(*args)

    def test_ui_coordinates_fit_uniformly_without_stretch(self):
        self.assertTrue(PATH.exists(),'adb final APK smoke missing')
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertEqual(m.point(640,400,(1280,800)),(640,400))
        self.assertEqual(m.point(640,400,(1920,1080)),(960,540))

    def test_rendered_screenshot_size_wins_over_physical_portrait(self):
        import struct
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m,'png_size'),'rendered screenshot dimensions missing')
        self.assertEqual(m.png_size(b'\x89PNG\r\n\x1a\n'+b'\x00\x00\x00\rIHDR'+struct.pack('>II',2400,1080)),(2400,1080))
        with self.assertRaises(ValueError):
            m.png_size(b'bad')

    def test_tsv_targets_use_rendered_regions_and_reject_absent_or_ambiguous_labels(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m,'text_target'),'OCR TSV target selection missing')
        header='level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext\n'
        tsv=header+'5\t1\t1\t1\t1\t1\t136\t900\t80\t30\t95\tSAVE\n'+'5\t1\t1\t1\t1\t2\t226\t900\t140\t30\t95\tCHANGES\n'
        target=m.text_target(tsv,r'SAVE CHANGES')
        self.assertEqual((target['left'],target['top'],target['width'],target['height']),(136,900,230,30))
        with self.assertRaisesRegex(ValueError,'missing'):
            m.text_target(tsv,r'CREATE')
        repeated=tsv+'5\t1\t2\t1\t1\t1\t700\t900\t80\t30\t95\tSAVE\n'
        with self.assertRaisesRegex(ValueError,'ambiguous'):
            m.text_target(repeated,r'SAVE')
        with self.assertRaises(ValueError):
            m.text_target('text\nCREATE\n',r'CREATE')

    def test_label_read_twice_at_the_same_place_is_one_target(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        header='level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext\n'
        # Real rows from run 53150774624: a tornado behind the only PAUSE button.
        scenery='5\t1\t19\t1\t1\t3\t3685\t299\t106\t140\t64.641190\tpause\n'
        label='5\t1\t19\t1\t1\t4\t3678\t357\t108\t27\t96.510521\tPAUSE\n'
        for rows in (scenery+label,label+scenery):
            target=m.text_target(header+rows,r'PAUSE|PAUSA')
            self.assertEqual((target['left'],target['top'],target['width'],target['height']),(3678,357,108,27))
        elsewhere=label.replace('\t3678\t357\t','\t3678\t2160\t')
        with self.assertRaisesRegex(ValueError,'ambiguous'):
            m.text_target(header+scenery+label+elsewhere,r'PAUSE|PAUSA')

    def test_native_pause_popup_requires_option_content_and_ok(self):
        import re
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m,'OPTIONS_POPUP_PATTERN'),'Native options pause OCR oracle missing')
        self.assertIsNotNone(re.search(m.OPTIONS_POPUP_PATTERN,'Configuration\nSFX\nOK',re.I))
        self.assertIsNotNone(re.search(m.OPTIONS_POPUP_PATTERN,'Aiming Mode\nScroll\nOK',re.I))
        for text in ('Resume','Configuration','OK','CAMERA PAUSE'):
            self.assertIsNone(re.search(m.OPTIONS_POPUP_PATTERN,text,re.I))

    def test_system_tip_requires_exact_os_onboarding_signature(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m,'system_tip_visible'),'Specific OS full-screen onboarding recognition missing')
        self.assertTrue(m.system_tip_visible('Viewing full screen\nTo exit, swipe down from the top of your screen\nGot it'))
        for text in ('OK','Got it','Viewing full screen','SHOP\nTo exit swipe down\nGot it'):
            self.assertFalse(m.system_tip_visible(text))

    def test_system_tip_fade_is_polled_after_one_click(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        before='Viewing full screen\nTo exit, swipe down from the top of your screen\nGot it'
        class Frames:
            actions_attempted=[]
            clicks=[]
            remaining=iter([before,before,'AVATAR SHOP GOLD'])
            def system_tip_target(self):return None
            def capture(self,label):
                return next(self.remaining)
            def tap_text(self,pattern,label):
                self.clicks.append((pattern,label))
        frames=Frames()
        m.Device.dismiss_system_tips(frames)
        self.assertEqual(len(frames.clicks),1)
        self.assertEqual(frames.actions_attempted[-1]['action'],'dismiss-system-fullscreen-onboarding')

    def test_adb_failure_surfaces_output_without_retrying_keyevent(self):
        import subprocess
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        device=object.__new__(m.Device);device.adb='/test/adb';device.serial='emulator-5590'
        error=subprocess.CalledProcessError(1,['adb'],output='error: device offline; transport closed')
        with patch.object(m.subprocess,'check_output',side_effect=error) as boundary:
            with self.assertRaisesRegex(RuntimeError,'device offline; transport closed'):
                device.run('shell','input','keyevent','KEYCODE_BACK')
            self.assertEqual(boundary.call_count,1)

    def test_install_selects_file_transfer_only_for_api24(self):
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        device=object.__new__(m.Device);device.adb='/test/adb';device.serial='emulator-5590'
        apk=Path('builds/android/candidate.apk')
        for api,flags in [('24',['--no-streaming']),('36',[])]:
            with self.subTest(api=api),patch.object(m.subprocess,'check_output',side_effect=[f'{api}\n','Success\n']) as adb:
                device.install(apk)
                self.assertEqual([call.args[0][3:] for call in adb.call_args_list],[
                    ['shell','getprop','ro.build.version.sdk'],['install',*flags,'-r',str(apk)]])
                self.assertEqual(adb.call_args.kwargs['timeout'],120)

    def test_install_reports_partial_timeout_without_retrying(self):
        import subprocess
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        device=object.__new__(m.Device);device.adb='/test/adb';device.serial='emulator-5590'
        error=subprocess.TimeoutExpired(['adb','install'],120,output=b'Performing Push Install\n')
        with patch.object(m.subprocess,'check_output',side_effect=['24\n',error]) as adb:
            with self.assertRaisesRegex(RuntimeError,r'API 24.*120 s[\s\S]*Performing Push Install'):
                device.install(Path('candidate.apk'))
            self.assertEqual(adb.call_count,2)

    def test_constructor_waits_for_transport_before_reading_properties(self):
        from unittest.mock import patch
        import struct,tempfile
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        png=b'\x89PNG\r\n\x1a\n'+b'\x00\x00\x00\rIHDR'+struct.pack('>II',2400,1080)
        calls=[]
        def adb(command,**kwargs):
            args=command[3:];calls.append(args)
            if args==['wait-for-device']:return ''
            if args==['shell','getprop','ro.kernel.qemu']:return '1\n'
            if args==['emu','avd','name']:return 'gunbound_android_v1\nOK\n'
            if args==['exec-out','screencap','-p']:return png
            self.fail(f'Unexpected adb arguments: {args}')
        with tempfile.TemporaryDirectory() as temp,patch.object(m.subprocess,'check_output',side_effect=adb):
            m.Device('/test/adb','emulator-5590',Path(temp))
        self.assertEqual(calls[0],['wait-for-device'])
        calls.clear()
        with tempfile.TemporaryDirectory() as temp,patch.object(m.subprocess,'check_output',side_effect=adb):
            with self.assertRaises(ValueError):m.Device('/test/adb','personal-phone',Path(temp))
        self.assertFalse(calls)

    def test_final_logs_cover_prior_process_errors_for_same_app_uid(self):
        import tempfile
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class LogHistory:
            def __init__(self,output):self.output=output;self.calls=[]
            def run(self,*args):
                self.calls.append(args)
                if args==('shell','pidof','com.chafy.gunboundrecomp.ci'):return '222\n'
                if args==('shell','getprop','ro.build.version.sdk'):return '36\n'
                if args==('shell','cmd','package','list','packages','-U','com.chafy.gunboundrecomp.ci'):return 'package:com.chafy.gunboundrecomp.ci uid:10123\n'
                if args==('logcat','-d','--uid=10123'):return '111: SCRIPT ERROR: previous process failed\n222: current process alive\n'
                if args==('logcat','-d','--pid=222'):return '222: current process alive\n'
                raise AssertionError(args)
        with tempfile.TemporaryDirectory() as temp:
            history=LogHistory(Path(temp))
            with self.assertRaisesRegex(ValueError,'Android runtime error'):
                m.Device.logs(history,'com.chafy.gunboundrecomp.ci')
            self.assertIn(('logcat','-d','--uid=10123'),history.calls)
            self.assertNotIn(('logcat','-d','--pid=222'),history.calls)

    def test_keyboard_visibility_uses_explicit_input_method_state(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m,'keyboard_visible'),'IME visibility synchronization missing')
        self.assertTrue(m.keyboard_visible('mInputShown=true\nmIsInputViewShown=true'))
        self.assertFalse(m.keyboard_visible('mInputShown=false\nmIsInputViewShown=true'))
        self.assertFalse(m.keyboard_visible('mInputShown=false\nmIsInputViewShown=false'))
        with self.assertRaises(ValueError):m.keyboard_visible('unknown state')

    def test_keyboard_dismiss_wait_polls_without_sending_another_back(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        self.assertTrue(hasattr(m.Device,'wait_keyboard'),'IME state polling missing')
        class InputMethod:
            states=iter(['mInputShown=true','mInputShown=false'])
            def run(self,*args):
                if args!=('shell','dumpsys','input_method'):raise AssertionError(args)
                return next(self.states)
        m.Device.wait_keyboard(InputMethod(),False)

    def test_keyboard_wait_retries_only_transient_read_not_input(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class InputMethod:
            calls=0
            def run(self,*args):
                if args!=('shell','dumpsys','input_method'):raise AssertionError(args)
                self.calls+=1
                if self.calls==1:raise RuntimeError('dumpsys failed while IME connects')
                return 'mInputShown=false'
        source=InputMethod()
        m.Device.wait_keyboard(source,False)
        self.assertEqual(source.calls,2)

    def test_keyboard_open_waits_for_godot_input_connection(self):
        spec=importlib.util.spec_from_file_location('android_ui_test',PATH)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        class ConnectingInput:
            calls=0
            states=iter(['mInputShown=true\nmServedConnecting=true\nmServedInputConnection=null\nmServedView=org.godotengine.godot.input.GodotEditText',
                         'mInputShown=true\nmServedConnecting=false\nmServedInputConnection=RemoteInputConnection\nmServedView=org.godotengine.godot.input.GodotEditText'])
            def run(self,*args):
                if args!=('shell','dumpsys','input_method'):raise AssertionError(args)
                self.calls+=1
                return next(self.states)
        source=ConnectingInput()
        m.Device.wait_keyboard(source,True)
        self.assertEqual(source.calls,2)
