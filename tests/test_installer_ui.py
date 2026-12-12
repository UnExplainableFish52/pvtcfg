#!/usr/bin/env python3
"""Check installer rendering and isolated activation; never change the real HOME."""
import errno
import os
import queue
import re
import select
import signal
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import time
import unittest

try:
    import pty
except ImportError:
    pty = None

ROOT = Path(__file__).resolve().parents[1]
BASH = shutil.which('bash')
UI = (ROOT / 'lib/ui.sh').read_text(encoding='utf-8')


@unittest.skipUnless(BASH, 'Bash is required')
class InstallerUI(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='.installer-ui-', dir=ROOT)
        self.addCleanup(self.temp.cleanup)
        self.fixture = Path(self.temp.name)
        self.home = self.fixture / 'untouched-home'
        target = self.home.as_posix()
        if os.name == 'nt':
            target = '/' + target[0].lower() + target[2:]
        self.env = dict(os.environ, ZSHCFG_HOME=target, TERM='xterm-256color',
                        COLORTERM='truecolor', LC_ALL='C.UTF-8')
        self.env.pop('NO_COLOR', None)
        self.source = (ROOT / 'install.sh').read_text(encoding='utf-8')

    def command(self, *args, input=None, extra=None):
        result = subprocess.run([BASH, *args], cwd=ROOT,
                                env=dict(self.env, **(extra or {})), input=input,
                                text=True, encoding='utf-8', capture_output=True,
                                timeout=15)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    @staticmethod
    def bash_path(path):
        value = path.as_posix()
        if os.name == 'nt':
            value = '/' + value[0].lower() + value[2:]
        return value

    def installer_fixture(self, failing_link=False):
        seed = self.fixture / 'seed'
        seed.mkdir()
        for name in ('.zshrc', '.p10k.zsh', '.nanorc', 'VERSION', '.gitattributes',
                     '.gitignore', 'install.sh'):
            target = seed / name
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(ROOT / name, target)
        shutil.copytree(ROOT / 'zsh', seed / 'zsh')
        shutil.copytree(ROOT / 'bin', seed / 'bin')
        for args in (('init', '-b', 'main'), ('add', '.'),
                     ('-c', 'user.name=UI test', '-c', 'user.email=test@example.invalid',
                      'commit', '-m', 'Fixture')):
            subprocess.run(['git', '-C', str(seed), *args], check=True, capture_output=True)
        tools = self.fixture / 'tools'
        tools.mkdir()
        # Portable suite validates installer flow; Linux workflow tests use real Zsh.
        (tools / 'zsh').write_text('#!/usr/bin/env bash\n[[ "$1" == -n ]]\n', newline='\n')
        (tools / 'zsh').chmod(0o755)
        if failing_link:
            (tools / 'ln').write_text('''#!/usr/bin/env bash
for arg in "$@"; do
  if [[ "$arg" == "$ZSHCFG_HOME/.nanorc" ]]; then
    echo 'simulated link failure' >&2
    exit 29
  fi
done
exec "$REAL_LN" "$@"
''', newline='\n')
            (tools / 'ln').chmod(0o755)
        self.home.mkdir()
        (self.home / '.zshrc').write_text('# original startup\n')
        (self.home / '.nanorc').write_text('# original editor\n')
        return seed, tools

    def install(self, seed, tools, *, input=None, options=()):
        return subprocess.run([BASH, '-c',
                               'export REAL_LN="$(command -v ln)"; '
                               'export PATH="$1:$PATH"; '
                               'installer="$2/install.sh"; shift 2; '
                               'exec bash "$installer" --skip-deps --no-chsh "$@"',
                               'ui-test', self.bash_path(tools), self.bash_path(seed),
                               *options],
                              cwd=ROOT, env=self.env, text=True, encoding='utf-8',
                              input=input, capture_output=True, timeout=20)

    def test_bash_syntax(self):
        self.command('-n', 'install.sh')

    def test_redirected_preview_is_plain_and_does_not_install(self):
        output = self.command('install.sh', '--preview')
        self.assertTrue(output.startswith('pvtcfg init\n'))
        self.assertRegex(output, r'Started  \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}')
        self.assertIn('  System Information\n', output)
        for label in ('OS', 'Kernel', 'Uptime', 'CPU', 'RAM', 'Local IP'):
            self.assertRegex(output, rf'(?m)^  {label} +\S')
        self.assertIn('Preview only (no changes).', output)
        self.assertIn('Back up and link dotfiles', output)
        self.assertRegex(output, r'unchanged Packages \(\d+s\) All 10 already available')
        self.assertIn('done 5 | unchanged 1 | skipped 1 | warnings 1 | failed 0', output)
        self.assertNotIn('\x1b', output)
        self.assertFalse(self.home.exists())

    def test_intro_prefers_ipv4_and_falls_back_to_ipv6_or_unavailable(self):
        script = r'''
set -euo pipefail
source lib/ui.sh
exec 3>&1
ip() {
  [[ "$*" == '-o address show scope global' && "$MODE" != offline ]] || return 1
  printf '%s\n' '2: eth0 inet6 2001:db8::1/64 scope global'
  if [[ "$MODE" == dual ]]; then printf '%s\n' '2: eth0 inet 192.0.2.7/24 scope global'; fi
}
MODE=$1
ui_setup true false false
ui_header
'''
        for mode, address in (('dual', '192.0.2.7'), ('ipv6', '2001:db8::1'), ('offline', 'unavailable')):
            with self.subTest(mode=mode):
                output = self.command('-c', script, 'ui-test', mode)
                self.assertIn(f'Local IP  {address}\n', output)

    def test_system_information_colors_values_and_fits_terminal_width(self):
        script = r'''
set -euo pipefail
source lib/ui.sh
exec 3>&1
UI_WIDTH=$1 UI_UTF8=$2 UI_DIM=$'\e[2m' UI_RESET=$'\e[0m'
UI_LIGHT_TEAL=$'\e[96m' UI_LIGHT_YELLOW=$'\e[93m'
ui_system_information 'Ubuntu 26.04.1 LTS' '6.17.0-25-generic' '2d 3h 12m' \
  '13th Gen Intel Core i5-13420H (12 logical CPUs)' '7.1 / 7.6 GiB available' '192.0.2.7'
'''
        for width, utf8 in ((36, False), (80, True)):
            with self.subTest(width=width, utf8=utf8):
                output = self.command('-c', script, 'ui-test', str(width), str(utf8).lower())
                self.assertIn('OS        \x1b[96mUbuntu 26.04.1 LTS', output)
                self.assertIn('Kernel    \x1b[96m6.17.0-25-generic', output)
                self.assertIn('Uptime    \x1b[93m2d 3h 12m', output)
                self.assertIn('CPU       \x1b[96m13th Gen Intel', output)
                self.assertIn('RAM       \x1b[93m7.1 / 7.6 GiB', output)
                self.assertIn('Local IP  \x1b[96m192.0.2.7', output)
                clean = re.sub(r'\x1b\[[0-9]*m', '', output).splitlines()
                left, right, bottom = ('╭', '╮', '╰') if utf8 else ('+', '+', '+')
                self.assertTrue(clean[0].startswith(f'  {left}'))
                self.assertTrue(clean[0].endswith(right))
                self.assertTrue(clean[-1].startswith(f'  {bottom}'))
                self.assertIn('System Information', clean[0])
                self.assertEqual(len({len(line) for line in clean}), 1)
                self.assertLess(len(clean[0]), width)
                if width == 36:
                    self.assertGreater(len(clean), 8)

    def test_successful_remarks_are_green_and_unchanged_stages_count_separately(self):
        script = r'''
set -euo pipefail
source lib/ui.sh
exec 3>&1
UI_WIDTH=$1 UI_ANIMATE=$2 UI_TOTAL=3
UI_GREEN=$'\e[32m' UI_GRAY=$'\e[37m' UI_RESET=$'\e[0m'
ui_begin 0 static
ui_end unchanged 'All 10 already available'
ui_begin 1 static
ui_end done 'Component verified'
ui_skip 2 Declined
ui_summary 0
'''
        for width, animate in ((80, True), (42, True), (0, False)):
            with self.subTest(width=width, animate=animate):
                raw = self.command('-c', script, 'ui-test', str(width), str(animate).lower())
                self.assertIn('\x1b[37mPackages', raw)
                self.assertRegex(raw, r'\x1b\[32m *All 10 already available')
                self.assertRegex(raw, r'\x1b\[32m *Component verified')
                self.assertNotRegex(raw, r'\x1b\[32m *Declined')
                clean = re.sub(r'\x1b\[[0-9]*m', '', raw)
                self.assertIn('done 1 | unchanged 1 | skipped 1 | warnings 0 | failed 0', clean)
                if animate:
                    self.assertIn('3/3 100% stages', clean)

    def test_plain_color_and_locale_fallbacks(self):
        for args, extra in [
            (['--plain'], {}), (['--no-color'], {}),
            ([], {'NO_COLOR': ''}), ([], {'TERM': 'dumb'}),
            ([], {'LC_ALL': 'C'}),
        ]:
            with self.subTest(args=args, env=extra):
                output = self.command('install.sh', '--preview', *args, extra=extra)
                self.assertNotIn('\x1b', output)
                if extra.get('LC_ALL') == 'C':
                    self.assertTrue(output.isascii())
                self.assertFalse(self.home.exists())

    def test_safe_mode_can_decline_deployment(self):
        seed, tools = self.installer_fixture()
        result = self.install(seed, tools, options=('--safe',), input='invalid\ny\nn\n')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Enter y or n', result.stdout)
        self.assertIn('Installation partially complete', result.stdout)
        self.assertNotIn('next: exec zsh', result.stdout)
        self.assertEqual((self.home / '.zshrc').read_text(), '# original startup\n')
        self.assertEqual(list(self.home.glob('.zshrc.bak.*')), [])

    def test_login_shell_uses_privileged_target_and_verifies_account(self):
        account = self.source.split('account_shell() {', 1)[1].split('\n}\n', 1)[0]
        login = self.source.split('offer_default_shell() {', 1)[1].split('\n}\n', 1)[0]
        script = self.fixture / 'login.sh'
        script.write_text('set -eu\naccount_shell() {' + account
                          + '\n}\noffer_default_shell() {' + login + '\n}\n' + r'''
INSTALL_USER=fixture INSTALL_HOME=$PWD CONFIG_HOME=$PWD NO_CHSH=false
shell="$PWD/fake/zsh"; saved=/bin/bash
command() { printf '%s\n' "$shell"; }
getent() { printf 'fixture:x:1000:1000::/home/fixture:%s\n' "$saved"; }
grep() { return 0; }
approve() { return 0; }
ui_detail() { :; }
as_admin() {
  [[ "$*" == "chsh -s $shell fixture" ]]
  if [[ "$MODE" == change ]]; then saved=$3; fi
}
MODE=$1
offer_default_shell
echo "$LOGIN_OUTCOME"
''', encoding='utf-8', newline='\n')
        self.assertEqual(self.command(self.bash_path(script), 'change').strip(), 'done')
        self.assertEqual(self.command(self.bash_path(script), 'unchanged').strip(), 'warning')

    def test_crlf_config_stops_before_activation(self):
        seed, tools = self.installer_fixture()
        # Keep CRLF in the permanent checkout just as an affected installation would.
        result = self.install(seed, tools)
        self.assertEqual(result.returncode, 0, result.stderr)
        config = self.home / '.local/share/zshcfg/repo/zsh/aliases.zsh'
        config.write_bytes(b'alias demo=true\r\n')
        result = self.install(seed, tools)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('CRLF', result.stderr)
        self.assertEqual(len(list(self.home.glob('.zshrc.bak.*'))), 1)

    def test_help_describes_existing_switches(self):
        output = self.command('install.sh', '--help')
        for option in ('--preview', '--plain', '--no-color', '--skip-deps', '--no-chsh', '--verbose'):
            self.assertIn(option, output)
        self.assertFalse(self.home.exists())

    def test_enter_installs_and_keeps_backups_and_diagnostics(self):
        seed, tools = self.installer_fixture()
        result = self.install(seed, tools, input='\n')
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('  skipped  Packages', result.stdout)
        self.assertIn('  done     Configuration checkout', result.stdout)
        self.assertIn('  done     Back up and link dotfiles', result.stdout)
        self.assertNotIn('Linked:', result.stdout)
        self.assertNotIn('Cloning into', result.stdout)
        self.assertEqual(result.stderr, '')
        self.assertIn('next: exec zsh', result.stdout)
        logs = list((self.home / '.local/state/zshcfg').glob('install-*.log'))
        self.assertEqual(len(logs), 1)
        log = logs[0].read_text()
        self.assertIn('Backup:', log)
        self.assertIn('Linked:', log)
        self.assertIn('Cloning into', log)
        self.assertIn('shcfghelp', (self.home / '.zsh_config/aliases.zsh').read_text(encoding='utf-8'))
        self.assertIn('# original startup', next(self.home.glob('.zshrc.bak.*')).read_text())

    def test_failure_reports_stage_and_rolls_back(self):
        seed, tools = self.installer_fixture(failing_link=True)
        result = self.install(seed, tools)
        self.assertEqual(result.returncode, 29, result.stdout + result.stderr)
        self.assertNotIn('next: exec zsh', result.stdout)
        self.assertIn('simulated link failure', result.stderr)
        self.assertIn('log:', result.stderr)
        self.assertIn('restoring replaced configuration', result.stderr)
        self.assertIn('Failed during Back up and link dotfiles (exit 29)', result.stderr)
        self.assertEqual((self.home / '.zshrc').read_text(), '# original startup\n')
        self.assertEqual((self.home / '.nanorc').read_text(), '# original editor\n')
        self.assertFalse((self.home / '.p10k.zsh').exists())

    def test_administrator_prompt_bypasses_log(self):
        auth = self.source.split('authorize() {', 1)[1].split('for option in', 1)[0]
        script = self.fixture / 'auth.sh'
        script.write_text('set -euo pipefail\n' + UI + '\nauthorize() {' + auth + '''
exec 3>&1 4<&0 5>&2
(( EUID != 0 )) || exit 0
sudo() {
  case "$1" in
    -v) echo 'authentication prompt' ;;
    -n) echo 'package diagnostics' ;;
    *) exit 99 ;;
  esac
}
ui_setup false false false
UI_LOG="${BASH_SOURCE[0]}.log"
authorize
trap 'kill "$AUTH_PID"; wait "$AUTH_PID" || true' EXIT
as_admin package >> "$UI_LOG" 2>&1
as_admin chsh >> "$UI_LOG" 2>&1
''', encoding='utf-8', newline='\n')
        output = self.command(script.relative_to(ROOT).as_posix())
        if not output:
            self.skipTest('requires a non-root caller')
        self.assertTrue(output.startswith('Authentication\nauthentication prompt\n'))
        self.assertEqual(output.count('authentication prompt'), 1)
        self.assertNotIn('package diagnostics', output)
        log = Path(str(script) + '.log').read_text()
        self.assertEqual(log.count('package diagnostics'), 2)
        self.assertNotIn('authentication prompt', log)

    def test_embedded_ui_matches_the_only_source(self):
        self.command('-n', 'lib/ui.sh')
        self.command('-n', 'tools/sync-installer-ui.sh')
        self.command('tools/sync-installer-ui.sh', '--check')
        fixture = self.fixture / 'bundle'
        (fixture / 'tools').mkdir(parents=True)
        (fixture / 'lib').mkdir()
        shutil.copy2(ROOT / 'install.sh', fixture)
        shutil.copy2(ROOT / 'tools/sync-installer-ui.sh', fixture / 'tools')
        (fixture / 'lib/ui.sh').write_text(UI + '\n# stale embed\n', encoding='utf-8')
        sync = fixture / 'tools/sync-installer-ui.sh'
        result = subprocess.run([BASH, self.bash_path(sync), '--check'], cwd=ROOT,
                                capture_output=True, timeout=10)
        self.assertEqual(result.returncode, 1)
        self.command(self.bash_path(sync))
        self.command(self.bash_path(sync), '--check')

    def test_font_hint_checks_patched_hack_and_ignores_remote_or_failed_probes(self):
        check = self.source.split('show_font_hint() {', 1)[1].split('\n}\n', 1)[0]
        script = 'set -euo pipefail\nshow_font_hint() {' + check + '\n}\n' + r'''
exec 3>&1
unset SSH_CONNECTION SSH_CLIENT WSL_DISTRO_NAME WSL_INTEROP
CONFIG_READY=true CONFIG_HOME=/fixture INSTALL_HOME=/fixture
UI_LIGHT_YELLOW='' UI_RESET=''
uname() { printf '%s\n' "$KERNEL"; }
as_user() { "$@"; }
fc-list() { [[ "$MODE" != failed ]] && printf '%s\n' "$FAMILIES"; }
MODE=$1 FAMILIES=$2 KERNEL=$3
if [[ "$MODE" == ssh ]]; then SSH_CONNECTION=fixture; fi
show_font_hint
'''
        for mode, families, kernel, expected in (
            ('local', 'Hack', '6.12.1', True),
            ('local', 'Hack Nerd Font Mono,Hack NFM', '6.12.1', False),
            ('local', 'Hack', '6.12.1-microsoft-standard-WSL2', False),
            ('ssh', 'Hack', '6.12.1', False),
            ('failed', '', '6.12.1', False),
        ):
            with self.subTest(mode=mode, families=families, kernel=kernel):
                output = self.command('-c', script, 'ui-test', mode, families, kernel)
                self.assertEqual('install and select Hack Nerd Font Mono' in output, expected)

    def test_verbose_preserves_errexit_and_current_shell(self):
        log = self.bash_path(self.fixture / 'verbose.log')
        script = r"""
set -euo pipefail
source lib/ui.sh
exec 3>&1 5>&2
UI_VERBOSE=true
ui_setup false false false
UI_LOG="$1/verbose.log"
trap 'status=$?; ui_stop; if (( status )); then ui_end failed; ui_report_failure "$status"; fi; exit "$status"' EXIT
ui_begin 0 static
cd "$1"
export UI_FIXTURE='exported'
source ./state.sh
[[ "$PWD" == "$1" && "$FROM_SOURCE" == yes ]]
tee() { command tee "$@"; return 19; }
{
    ui_external quiet bash -c 'printf "command succeeded\n"'
    ui_external quiet bash -c 'printf "raw diagnostic: %s\n" "$UI_FIXTURE"; exit 37'
    printf 'errexit was ignored\n'
} >> "$UI_LOG" 2>&1
ui_end done
"""
        (self.fixture / 'state.sh').write_text('FROM_SOURCE=yes\n', encoding='utf-8')
        result = subprocess.run([BASH, '-c', script, 'ui-test', self.bash_path(self.fixture)],
                                cwd=ROOT, env=self.env, capture_output=True, text=True,
                                encoding='utf-8', timeout=10)
        self.assertEqual(result.returncode, 37, result.stdout + result.stderr)
        self.assertIn('command succeeded', result.stdout)
        self.assertIn('raw diagnostic: exported', result.stdout)
        self.assertIn('Could not mirror command output', result.stderr)
        self.assertIn('Failed during Packages (exit 37)', result.stderr)
        self.assertIn(log, result.stderr)
        self.assertNotIn('errexit was ignored', (self.fixture / 'verbose.log').read_text())

    def test_unterminated_prompt_is_visible_before_input(self):
        script = r"""
set -euo pipefail
source lib/ui.sh
exec 3>&1 5>&2
ui_setup false false false
UI_LOG="$1"
ui_begin 0 static
ui_external prompt bash -c 'printf "Fake password: " >&2; read -r answer; [[ "$answer" == reply ]]'
ui_end done
"""
        log = self.fixture / 'prompt.log'
        with subprocess.Popen([BASH, '-c', script, 'ui-test', self.bash_path(log)],
                              cwd=ROOT, env=self.env, stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as child:
            output = queue.Queue()

            def wait_for_prompt():
                captured = b''
                while not captured.endswith(b'Fake password: '):
                    byte = child.stdout.read(1)
                    if not byte:
                        break
                    captured += byte
                output.put(captured)

            reader = threading.Thread(target=wait_for_prompt, daemon=True)
            reader.start()
            try:
                visible = output.get(timeout=5)
                self.assertTrue(visible.endswith(b'Fake password: '), visible)
                self.assertNotIn(b'\x1b', visible)
                child.stdin.write(b'reply\n')
                child.stdin.flush()
                self.assertEqual(child.wait(timeout=5), 0, child.stdout.read())
            finally:
                if child.poll() is None:
                    child.kill()
                reader.join(timeout=5)
        contents = log.read_text()
        self.assertIn('Fake password: ', contents)
        self.assertIn('Packages: done', contents)
        self.assertNotIn('reply', contents)


    @staticmethod
    def terminal_read(master, until, timeout=5):
        data = b''
        deadline = time.monotonic() + timeout
        while not until(data):
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select([master], [], [], remaining)[0]:
                raise AssertionError(f'Terminal output timed out: {data!r}')
            try:
                chunk = os.read(master, 8192)
            except OSError as error:
                if error.errno != errno.EIO:
                    raise
                break
            if not chunk:
                break
            data += chunk
        return data

    def terminal(self, script):
        master, slave = pty.openpty()
        self.addCleanup(os.close, master)
        try:
            child = subprocess.Popen([BASH, '-c', script], cwd=ROOT, env=self.env,
                                     stdin=slave, stdout=slave, stderr=slave,
                                     start_new_session=True)
        finally:
            os.close(slave)
        self.addCleanup(self.stop_terminal, child)
        return child, master

    @staticmethod
    def stop_terminal(child):
        if child.poll() is None:
            os.killpg(child.pid, signal.SIGKILL)
            child.wait(timeout=5)

    @unittest.skipIf(pty is None, 'requires a POSIX pseudo-terminal')
    def test_narrow_terminal_fits_and_uses_ascii_in_c_locale(self):
        script = r"""
set -euo pipefail
source lib/ui.sh
exec 3>&1 5>&2
export LC_ALL=C
COLUMNS=36
ui_setup false false true
trap ui_stop EXIT
ui_preview
"""
        child, master = self.terminal(script)
        raw = self.terminal_read(master, lambda data: b'backups: none' in data)
        self.assertEqual(child.wait(timeout=5), 0)
        self.assertIn(b'\x1b[?25l', raw)
        self.assertIn(b'\x1b[?25h', raw)
        self.assertIn(b'8/8 100%', raw)
        clean = re.sub(rb'\x1b\[[0-?]*[ -/]*[@-~]', b'', raw)
        self.assertTrue(clean.isascii())
        for line in clean.splitlines():
            if line.startswith(b'  '):
                self.assertLess(len(line), 36, line)

    @unittest.skipIf(pty is None, 'requires a POSIX pseudo-terminal')
    def test_wide_terminal_uses_actual_width(self):
        child, master = self.terminal('COLUMNS=132 bash install.sh --preview')
        raw = self.terminal_read(master, lambda data: b'backups: none' in data)
        self.assertEqual(child.wait(timeout=5), 0)
        clean = re.sub(rb'\x1b\[[0-?]*[ -/]*[@-~]', b'', raw).decode('utf-8')
        widths = [len(line) for line in clean.splitlines() if '8/8 100%' in line]
        self.assertTrue(any(120 <= width < 132 for width in widths), widths)
        self.assertIn(b'\x1b[1m\x1b[95mpvtcfg\x1b[0m', raw)
        self.assertIn('╭─ System Information', clean)
        self.assertIn(b'OS        \x1b[96m', raw)
        self.assertIn(b'CPU       \x1b[96m', raw)
        self.assertIn(b'\x1b[1mConfiguration checkout', raw)
        self.assertIn(b'\x1b[32mdone', raw)
        self.assertIn(b'\x1b[32mAll 10 already available', raw)
        self.assertIn(b'\x1b[32mComponent verified', raw)
        self.assertIn(b'\x1b[1m\x1b[33mInstallation complete with warnings\x1b[0m', raw)

    @unittest.skipIf(pty is None, 'requires a POSIX pseudo-terminal')
    def test_verbose_retains_color_without_animation_and_no_color_disables_it(self):
        for prefix in ('', 'NO_COLOR=1 '):
            with self.subTest(no_color=bool(prefix)):
                child, master = self.terminal(prefix + 'bash install.sh --preview --verbose')
                raw = self.terminal_read(master, lambda data: b'backups: none' in data)
                self.assertEqual(child.wait(timeout=5), 0)
                self.assertNotIn(b'\x1b[?25l', raw)
                if prefix:
                    self.assertNotIn(b'\x1b', raw)
                else:
                    self.assertIn(b'\x1b[32mdone', raw)
                    self.assertIn(b'\x1b[1m\x1b[33mwarning', raw)

    @unittest.skipIf(pty is None, 'requires a POSIX pseudo-terminal')
    def test_terminal_prompt_is_immediate_and_stays_static(self):
        script = r"""
set -euo pipefail
source lib/ui.sh
exec 3>&1 5>&2
COLUMNS=42
ui_setup false false false
[[ "$UI_ANIMATE" == true ]]
UI_LOG=/dev/null
ui_begin 0 static
ui_external prompt bash -c 'printf "Fake password: " >&2; read -r answer; [[ "$answer" == reply ]]'
ui_end done
printf 'prompt finished\n'
"""
        child, master = self.terminal(script)
        prompt = b'Fake password: '
        raw = self.terminal_read(master, lambda data: prompt in data)
        self.assertEqual(raw.partition(prompt)[2], b'')
        self.assertNotIn(b'\x1b[?25l', raw)
        self.assertFalse(select.select([master], [], [], 0.4)[0])
        os.write(master, b'reply\n')
        self.assertIn(b'prompt finished',
                      self.terminal_read(master, lambda data: b'prompt finished' in data))
        self.assertEqual(child.wait(timeout=5), 0)

    @unittest.skipIf(pty is None, 'requires a POSIX pseudo-terminal')
    def test_interrupt_stops_renderer_and_restores_cursor(self):
        script = r"""
set -euo pipefail
source lib/ui.sh
exec 3>&1 5>&2
COLUMNS=42
ui_setup false false true
trap 'exit 130' INT
trap 'status=$?; spinner=$UI_SPINNER_PID; ui_stop; ! kill -0 "$spinner" 2>/dev/null; printf "renderer stopped\n"; exit "$status"' EXIT
ui_begin 6 animate
sleep 30
"""
        child, master = self.terminal(script)
        before = self.terminal_read(master, lambda data: b'0/8' in data)
        self.assertIn(b'\x1b[?25l', before)
        os.killpg(child.pid, signal.SIGINT)
        after = self.terminal_read(master, lambda data: b'renderer stopped' in data)
        self.assertIn(b'\x1b[?25h', after)
        self.assertIn(b'renderer stopped', after)
        self.assertEqual(child.wait(timeout=5), 130)


if __name__ == '__main__':
    unittest.main(verbosity=2)
