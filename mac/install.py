#!/usr/bin/python3
import argparse
import os
import shutil
import sys
from pathlib import Path

MANAGED = {
    "agy-team": ["bridge.py"],
    "skills/agycli": ["SKILL.md", "agents/openai.yaml"],
    "skills/agycli-eco": ["SKILL.md", "agents/openai.yaml"],
}


def resolve_codex_home():
    override = os.environ.get("CODEX_HOME")
    return Path(override) if override else (Path.home() / ".codex")


def remove_empty_dir(path):
    try:
        if path.is_dir() and not any(path.iterdir()):
            path.rmdir()
            return True
    except OSError:
        pass
    return False


def main(argv=None):
    parser = argparse.ArgumentParser(description="Install, update or uninstall macOS codex-agy-bridge files.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--update", action="store_true", help="Overwrite managed files in place while preserving agy-team/runs/.")
    mode.add_argument("--uninstall", action="store_true", help="Remove managed files while preserving agy-team/runs/.")
    parser.add_argument("--dry-run", action="store_true", help="Show actions without modifying files.")
    args = parser.parse_args(argv)

    src_root = Path(__file__).resolve().parent
    codex_home = resolve_codex_home()

    if args.uninstall:
        for rel_dir, rel_files in MANAGED.items():
            dest_dir = codex_home / rel_dir
            if not dest_dir.exists():
                continue
            if args.dry_run:
                print(f"Would uninstall managed files from {dest_dir}")
                continue
            for rel_file in rel_files:
                target = dest_dir / rel_file
                if target.is_file() or target.is_symlink():
                    target.unlink()
            remove_empty_dir(dest_dir / "agents")
            if remove_empty_dir(dest_dir):
                print(f"Removed {dest_dir}")
            else:
                print(f"Preserved remaining files (e.g. runs/) in {dest_dir}")
        return 0

    for rel_dir, rel_files in MANAGED.items():
        dest_dir = codex_home / rel_dir
        if not args.update and dest_dir.exists():
            raise SystemExit(f"Already exists: {dest_dir} (use --update to upgrade in place while preserving runs/)")
        for rel_file in rel_files:
            src_file = src_root / rel_dir / rel_file
            if not src_file.is_file():
                raise SystemExit(f"Missing source file: {src_file}")

    for rel_dir, rel_files in MANAGED.items():
        dest_dir = codex_home / rel_dir
        verb = "Updated" if args.update else "Installed"
        if args.dry_run:
            print(f"Would {verb.lower()} {dest_dir}")
            continue
        dest_dir.mkdir(parents=True, exist_ok=True)
        for rel_file in rel_files:
            src_file = src_root / rel_dir / rel_file
            target = dest_dir / rel_file
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_file, target)
            if rel_file == "bridge.py":
                target.chmod(0o755)
        print(f"{verb} {dest_dir}")

    if not args.dry_run:
        agy_bin = Path.home() / ".local/bin/agy"
        if not agy_bin.is_file():
            print(f"Warning: Antigravity CLI not found at {agy_bin}. Install and run 'agy login' before invoking the skills.", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
