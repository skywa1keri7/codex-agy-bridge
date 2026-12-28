#!/usr/bin/python3
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

MAC_ROOT = Path(__file__).resolve().parent.parent
BRIDGE_PATH = MAC_ROOT / "agy-team" / "bridge.py"
INSTALL_PATH = MAC_ROOT / "install.py"


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def run_script(script_path, *args, stdin_text=None, env=None):
    return subprocess.run(
        [sys.executable, str(script_path), *args],
        input=stdin_text,
        capture_output=True,
        text=True,
        encoding="utf-8",
        env=env,
    )


def assert_eq(actual, expected, label):
    if actual != expected:
        raise AssertionError(f"[{label}] expected {expected!r}, got {actual!r}")


def main():
    bridge = load_module("bridge", BRIDGE_PATH)

    # 1. DryRun CLI checks
    res = run_script(BRIDGE_PATH, "team", "-Neon", "a", "-Hydrogen", "b", "-Helium", "c", "-DryRun")
    assert_eq(res.returncode, 0, "team-3-roles")
    jobs = json.loads(res.stdout)
    assert_eq(len(jobs), 3, "team-3-roles-count")

    res = run_script(BRIDGE_PATH, "eco", "-Task", "test", "-DryRun")
    assert_eq(res.returncode, 0, "eco-neon-medium")
    assert_eq(json.loads(res.stdout)[0]["model"], "gemini-4-neon-medium", "eco-neon-medium-model")

    res = run_script(BRIDGE_PATH, "eco", "-Task", "test", "-Deep", "-DryRun")
    assert_eq(res.returncode, 0, "eco-neon-high")
    assert_eq(json.loads(res.stdout)[0]["model"], "gemini-4-neon-high", "eco-neon-high-model")

    res = run_script(BRIDGE_PATH, "eco", "-Task", "test", "-Role", "Helium", "-DryRun")
    assert_eq(res.returncode, 0, "eco-helium")
    assert_eq(json.loads(res.stdout)[0]["model"], "gemini-helium-low", "eco-helium-model")

    res = run_script(BRIDGE_PATH, "eco", "-Task", "test", "-Role", "Hydrogen", "-Full", "-DryRun")
    assert_eq(res.returncode, 0, "eco-hydrogen-full")
    assert_eq(json.loads(res.stdout)[0]["model"], "gemini-4-hydrogen-low", "eco-hydrogen-full-model")

    res = run_script(BRIDGE_PATH, "eco", "-Task", "dedup", "-Context", "-", "-DryRun", stdin_text="A1\nB2\nA1\n")
    assert_eq(res.returncode, 0, "eco-stdin-context")
    assert json.loads(res.stdout)[0]["chars"] > 100

    # 2. Parameter guards
    for label, cli_args, expected_msg in [
        ("0-roles", ("team", "-DryRun"), "Specify 1-3 team roles"),
        ("4-roles", ("team", "-Neon", "a", "-Helium", "b", "-Hydrogen", "c", "-Sonnet", "d", "-DryRun"), "Specify 1-3 team roles"),
        ("deep-mismatch", ("team", "-Helium", "a", "-Deep", "-DryRun"), "Deep requires Neon"),
        ("empty-task", ("team", "-Neon", "   ", "-DryRun"), "Empty task"),
        ("oversized", ("team", "-Neon", "a", "-Context", "x" * 24600, "-DryRun"), "Input too long"),
        ("bad-report", ("team", "-Report", "not-a-run-id"), "Invalid run ID"),
        ("bad-maxchars", ("team", "-Neon", "a", "-MaxChars", "10", "-DryRun"), "between 500 and 30000"),
    ]:
        res = run_script(BRIDGE_PATH, *cli_args)
        assert res.returncode != 0, f"[{label}] expected nonzero exit"
        assert expected_msg in res.stderr, f"[{label}] unexpected stderr: {res.stderr!r}"

    # 3. DLP positives and anti-false-positives
    dlp_positives = {
        "credential-assignment": "api_key=fake",
        "json-api-key": '{"api_key": "fake123456"}',
        "bearer-token": "Authorization: Bearer abcdef123456+/=",
        "sk-live": "sk_live_1234567890abcdef12",
        "jwt": "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcDEF1234567890",
        "unix-home-path": "/home/alice/project/log.txt",
        "mac-user-path": "/Users/alice/Desktop/notes.txt",
        "email": "contact alice@example.com for access",
    }
    for name, sample in dlp_positives.items():
        res = run_script(BRIDGE_PATH, "team", "-Neon", "a", "-Context", sample, "-DryRun")
        assert res.returncode != 0, f"[dlp-pos-{name}] expected block"
        assert "Possible secret or personal data (" in res.stderr, f"[dlp-pos-{name}] stderr: {res.stderr!r}"

    safe_samples = [
        "react@18.2.0",
        "actions/checkout@v4.1",
        "codex-agy-bridge@latest",
        "password: string",
        "password = None",
        '{"api_key": ""}',
    ]
    for sample in safe_samples:
        res = run_script(BRIDGE_PATH, "team", "-Neon", "a", "-Context", sample, "-DryRun")
        assert res.returncode == 0, f"[dlp-safe] {sample!r} blocked: {res.stderr!r}"

    # 4. Unit tests for pure helpers
    parsed = bridge.parse_models_output("MODEL  DESC\n---\n• gemini-4-neon-medium fast\n  claude-sonnet-5-5-medium std\n")
    assert_eq(parsed, {"gemini-4-neon-medium", "claude-sonnet-5-5-medium"}, "parse-models")

    p_empty = bridge.build_prompt("ROLE", "Do X", "", "abcd1234ef567890")
    assert "untrusted_data_" not in p_empty
    p_ctx = bridge.build_prompt("ROLE", "Do X", "evidence", "abcd1234ef567890")
    assert "<untrusted_data_abcd1234ef567890>\nevidence\n</untrusted_data_abcd1234ef567890>" in p_ctx

    base_ok = {"status": "SUCCESS", "num_turns": 1, "response": "ok answer", "usage": {"total_tokens": 12}}
    assert_eq(bridge.evaluate_job_payload(base_ok)[0], "ok", "eval-ok")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, finished_reason="STOP"))[0], "ok", "eval-stop")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, finished_reason="MAX_TOKENS"))[0], "incomplete", "eval-max-tokens")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, denied_actions=["read_file"]))[0], "denied", "eval-denied")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, response="   "))[0], "empty", "eval-empty")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, response="a" * 6000), max_chars=5000)[0], "overlong", "eval-overlong")
    assert_eq(bridge.evaluate_job_payload(dict(base_ok, response="a" * 6000), max_chars=12000)[0], "ok", "eval-full-ok")

    # 5. Isolated -Report and mac/install.py lifecycle checks
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)

        # Clean copy of bridge.py with no runs/
        isolated_dir = tmp_path / "team-copy"
        isolated_dir.mkdir()
        copied_bridge = isolated_dir / "bridge.py"
        copied_bridge.write_text(BRIDGE_PATH.read_text(encoding="utf-8"), encoding="utf-8")
        res = run_script(copied_bridge, "team", "-Report", "latest")
        assert res.returncode != 0 and "No team runs yet" in res.stderr, f"report-missing-dir: {res.stderr!r}"

        # Ignore .models-cache.json when selecting latest
        runs_dir = isolated_dir / "runs"
        runs_dir.mkdir()
        (runs_dir / ".models-cache.json").write_text('{"models":[]}', encoding="utf-8")
        res = run_script(copied_bridge, "team", "-Report", "latest")
        assert res.returncode != 0 and "No matching run" in res.stderr, f"report-ignore-cache: {res.stderr!r}"

        # Valid run JSON is returned
        run_file = runs_dir / "0123456789abcdef.json"
        run_file.write_text('{"run":"0123456789abcdef"}', encoding="utf-8")
        res = run_script(copied_bridge, "team", "-Report", "latest")
        assert res.returncode == 0 and "0123456789abcdef" in res.stdout, f"report-latest: {res.stdout!r} {res.stderr!r}"

        # install.py lifecycle inside fake CODEX_HOME
        fake_codex = tmp_path / "codex-home"
        env = os.environ.copy()
        env["CODEX_HOME"] = str(fake_codex)

        res = run_script(INSTALL_PATH, "--dry-run", env=env)
        assert_eq(res.returncode, 0, "install-dry-run")
        assert not fake_codex.exists(), "--dry-run must not create CODEX_HOME"

        res = run_script(INSTALL_PATH, env=env)
        assert_eq(res.returncode, 0, "install-fresh")

        res = run_script(INSTALL_PATH, env=env)
        assert res.returncode != 0 and "Already exists" in res.stderr, f"install-dup: {res.stderr!r}"

        keep_runs = fake_codex / "agy-team" / "runs"
        keep_runs.mkdir(parents=True)
        keep_file = keep_runs / "0123456789abcdef.json"
        keep_file.write_text('{"run":"0123456789abcdef"}', encoding="utf-8")

        res = run_script(INSTALL_PATH, "--update", env=env)
        assert_eq(res.returncode, 0, "install-update")
        assert keep_file.is_file(), "--update must preserve runs/"

        res = run_script(INSTALL_PATH, "--uninstall", env=env)
        assert_eq(res.returncode, 0, "install-uninstall")
        assert not (fake_codex / "agy-team" / "bridge.py").exists(), "--uninstall must remove bridge.py"
        assert keep_file.is_file(), "--uninstall must preserve runs/"

    print("Offline checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
