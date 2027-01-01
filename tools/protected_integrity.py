from pathlib import Path
import hashlib
import json
import shutil
import sys
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[1]
GAME = Path(r"D:\program\steam\steamapps\common\Defilade")
MODS = GAME / "mods"
CONFIG = Path(r"C:\Users\tafce\AppData\Roaming\Godot\app_userdata\Defilade\defiladese_config.json")
BACKUPS = ROOT / "backups"
BASELINE = BACKUPS / "protected-baseline.json"
PROTECTED_DIRS = [
    "DefiladeSE",
    "defilade_tactical_balance",
    "tier_unlock",
    "airborne_reinforcements",
    "pla_heavy_brigade",
    "defilade_fps_optimizer",
    "defilade_unit_veterancy",
    "field_radio_downed",
    "defilade_cheat_menu",
]
VOLATILE_NAMES = {"dmm-last-game.json", ".workspace-managed"}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def collect_files() -> dict[str, str]:
    result = {}
    for dirname in PROTECTED_DIRS:
        base = MODS / dirname
        if not base.is_dir():
            raise FileNotFoundError(f"受保护目录不存在：{base}")
        for path in sorted(base.rglob("*")):
            if not path.is_file() or path.name in VOLATILE_NAMES or path.suffix == ".log":
                continue
            if "dumps" in path.relative_to(base).parts:
                continue
            key = path.relative_to(MODS).as_posix()
            result[key] = sha256(path)
    sentry = GAME / "libsentry_orig.dll"
    result["libsentry_orig.dll"] = sha256(sentry)
    return result


def protected_config() -> dict:
    data = json.loads(CONFIG.read_text(encoding="utf-8-sig"))
    settings = data.get("mod_settings")
    if isinstance(settings, dict):
        settings.pop("team_color_custom", None)
    battle_process = data.get("battle_process_mods")
    if isinstance(battle_process, dict):
        battle_process.pop("team_color_custom", None)
    return data


def diff_values(before, after, prefix="") -> list[str]:
    differences = []
    if isinstance(before, dict) and isinstance(after, dict):
        for key in sorted(set(before) | set(after)):
            path = f"{prefix}.{key}" if prefix else str(key)
            if key not in before:
                differences.append(f"新增 {path}")
            elif key not in after:
                differences.append(f"删除 {path}")
            else:
                differences.extend(diff_values(before[key], after[key], path))
    elif before != after:
        differences.append(f"改变 {prefix}")
    return differences


def snapshot() -> int:
    BACKUPS.mkdir(exist_ok=True)
    payload = {
        "created_at": datetime.now(timezone.utc).isoformat(),
        "files": collect_files(),
        "config": protected_config(),
    }
    BASELINE.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    shutil.copy2(CONFIG, BACKUPS / "defiladese_config.before-team-color.json")
    print(f"已记录 {len(payload['files'])} 个受保护文件及其他模组配置基线。")
    return 0


def verify() -> int:
    if not BASELINE.is_file():
        print("缺少保护基线，请先执行 snapshot。")
        return 2
    baseline = json.loads(BASELINE.read_text(encoding="utf-8"))
    before_files = baseline["files"]
    after_files = collect_files()
    differences = []
    for key in sorted(set(before_files) | set(after_files)):
        if key not in before_files:
            differences.append(f"新增文件 {key}")
        elif key not in after_files:
            differences.append(f"缺失文件 {key}")
        elif before_files[key] != after_files[key]:
            differences.append(f"文件哈希改变 {key}")
    differences.extend(diff_values(baseline["config"], protected_config(), "config"))
    if differences:
        print("受保护内容发生变化：")
        for line in differences[:100]:
            print(line)
        return 1
    print(f"校验通过：{len(after_files)} 个受保护文件及其他模组配置均无变化。")
    return 0


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in {"snapshot", "verify"}:
        print("用法：python tools/protected_integrity.py snapshot|verify")
        return 2
    return snapshot() if sys.argv[1] == "snapshot" else verify()


if __name__ == "__main__":
    sys.exit(main())
