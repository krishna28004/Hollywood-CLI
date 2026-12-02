"""Exercise the packaged installer with disposable homes and fresh shells."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


archive = Path(sys.argv[1]).resolve()
version = sys.argv[2]
pty_check = Path(__file__).resolve().parents[1] / "posix-pty.py"


with tempfile.TemporaryDirectory(prefix="Hollywood install Ω ") as temp:
    root = Path(temp)
    package = root / "package"
    package.mkdir()
    subprocess.run(["tar", "-xzf", archive, "-C", package], check=True)
    installer = package / "install.sh"
    tools = root / "tools"
    tools.mkdir()
    for name in ("awk", "cat", "chmod", "cp", "dirname", "grep", "id", "ln", "mkdir", "mktemp", "mv",
                 "readlink", "rm", "rmdir", "tail", "wc"):
        (tools / name).symlink_to(shutil.which(name))
    home = root / "user home"
    home.mkdir()
    bin_dir = home / ".local/bin"
    config = home / ".config/hollywood/config.json"
    config.parent.mkdir(parents=True)
    config.write_text('{"sentinel":true}\n', encoding="utf-8")
    env = {key: value for key, value in os.environ.items() if not key.upper().startswith("DOTNET_")}
    env.update(HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
               DOTNET_BUNDLE_EXTRACT_BASE_DIR=str(root / "runtime"), PATH=f"{bin_dir}:{tools}")

    def run(*command, success=True, environment=env):
        result = subprocess.run(command, cwd=root, env=environment, text=True, capture_output=True, timeout=30)
        if (result.returncode == 0) != success:
            raise AssertionError(f"Unexpected exit {result.returncode} for {command}\n{result.stdout}{result.stderr}")
        return result.stdout

    def check(name):
        output = run("/bin/sh", "-c", f'command -v {name} && {name} --version')
        assert output.splitlines() == [str(bin_dir / name), f"Hollywood CLI {version}"], output

    run(installer, success=False, environment=dict(env, PATH=str(tools)))
    run(installer)
    check("hollywood")
    check("cmatrix")
    rain = run("/bin/sh", "-c", "cmatrix --no-config --snapshot --seed 42")
    assert rain.strip() and "HOLLYWOOD SIM" not in rain
    run(installer)
    check("hollywood")

    # An invalid replacement must leave the old executable and link in place.
    bad = root / "bad archive"
    bad.mkdir()
    shutil.copy2(installer, bad / "install.sh")
    fake = bad / "hollywood"
    fake.write_text("#!/bin/sh\nexit 1\n", encoding="ascii")
    fake.chmod(0o755)
    run(bad / "install.sh", success=False)
    check("hollywood")

    # Ignore the synthetic user configuration for the full installed PTY check.
    subprocess.run([sys.executable, pty_check, bin_dir / "hollywood"], cwd=root,
                   env=dict(env, XDG_CONFIG_HOME=str(root / "empty")), check=True)
    run(home / ".local/share/hollywood-cli/uninstall.sh", "--uninstall")
    run("/bin/sh", "-c", "command -v hollywood", success=False)
    run("/bin/sh", "-c", "command -v cmatrix", success=False)
    assert config.read_text(encoding="utf-8") == '{"sentinel":true}\n'

    unrelated = bin_dir / "hollywood"
    unrelated.write_text("#!/bin/sh\nprintf unrelated\\n\n", encoding="ascii")
    unrelated.chmod(0o755)
    original = unrelated.read_bytes()
    other_matrix = bin_dir / "cmatrix"
    other_matrix.write_bytes(original)
    other_matrix.chmod(0o755)
    run(installer)
    check("hollywood-cli")
    assert other_matrix.read_bytes() == original
    run(installer, "--uninstall")
    assert unrelated.read_bytes() == original
    assert other_matrix.read_bytes() == original
    assert not (bin_dir / "hollywood-cli").is_symlink()
    assert config.read_text(encoding="utf-8") == '{"sentinel":true}\n'

    # A shell may refer to the home directory through a path alias.
    alias = root / "home alias"
    alias.symlink_to(home, target_is_directory=True)
    alias_env = dict(env, HOME=str(alias), PATH=f"{alias}/.local/bin:{tools}")
    run(installer, environment=alias_env)
    assert run("/bin/sh", "-c", "hollywood-cli --version", environment=alias_env).strip() == f"Hollywood CLI {version}"
    run(installer, "--uninstall", environment=alias_env)

    home_without_path = root / "home without PATH"
    home_without_path.mkdir()
    bash_rc = home_without_path / ".bashrc"
    bash_rc.write_text("# existing bash settings\n", encoding="ascii")
    bash_profile = home_without_path / ".bash_profile"
    bash_profile.write_text("# existing login settings\n", encoding="ascii")
    no_path = dict(env, HOME=str(home_without_path), SHELL="/bin/bash", PATH=str(tools))
    run(installer, success=False, environment=no_path)
    run(installer, "--setup-path", environment=no_path)
    run(installer, "--setup-path", environment=no_path)
    assert bash_rc.read_text().count("# Hollywood CLI managed PATH") == 1
    assert bash_profile.read_text().count("# Hollywood CLI managed PATH") == 1
    assert run("/bin/bash", "--rcfile", bash_rc, "-ic", "hollywood --version",
               environment=no_path).strip() == f"Hollywood CLI {version}"
    assert run("/bin/bash", "--noprofile", "-lc", '. "$HOME/.bash_profile"; hollywood --version',
               environment=no_path).strip() == f"Hollywood CLI {version}"
    uninstall = home_without_path / ".local/share/hollywood-cli/uninstall.sh"
    with bash_rc.open("a", encoding="ascii") as profile:
        profile.write("# added after Hollywood installation\n")
    run(uninstall, "--uninstall", environment=no_path)
    assert bash_rc.read_text() == "# existing bash settings\n# added after Hollywood installation\n"
    assert bash_profile.read_text() == "# existing login settings\n"
    run("/bin/bash", "--rcfile", bash_rc, "-ic", "command -v hollywood", success=False, environment=no_path)

    if Path("/bin/zsh").is_file():
        zsh_env = dict(no_path, SHELL="/bin/zsh", ZDOTDIR=str(home_without_path))
        run(installer, "--setup-path", environment=zsh_env)
        assert run("/bin/zsh", "-ic", "hollywood --version", environment=zsh_env).strip() == f"Hollywood CLI {version}"
        run(uninstall, "--uninstall", environment=zsh_env)
        assert not (home_without_path / ".zshrc").exists()

print("PASS: packaged POSIX install, fresh shells, opt-in PATH setup, repair, failed replacement, PTY, collision, and uninstall")
