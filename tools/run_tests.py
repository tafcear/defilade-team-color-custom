from pathlib import Path
import ctypes
import ctypes.wintypes as wt
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src" / "team_color_custom"
DEST = Path(r"D:\program\steam\steamapps\common\Defilade\mods\team_color_custom")
EXE = Path(r"D:\program\steam\steamapps\common\Defilade\Defilade.exe")
SE_DIR = Path(r"D:\program\steam\steamapps\common\Defilade\mods\DefiladeSE")
ARTIFACTS = ROOT / "artifacts"


def game_running() -> bool:
    text = subprocess.check_output(
        ["tasklist", "/FI", "IMAGENAME eq Defilade.exe"],
        text=True,
        errors="ignore",
    )
    return "Defilade.exe" in text


def close_test_window(pid: int) -> None:
    user32 = ctypes.windll.user32
    callback_type = ctypes.WINFUNCTYPE(ctypes.c_bool, wt.HWND, wt.LPARAM)

    @callback_type
    def callback(hwnd, _):
        window_pid = wt.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(window_pid))
        if window_pid.value == pid and user32.IsWindowVisible(hwnd):
            length = user32.GetWindowTextLengthW(hwnd)
            title = ctypes.create_unicode_buffer(length + 1)
            user32.GetWindowTextW(hwnd, title, length + 1)
            if title.value == "Defilade":
                user32.PostMessageW(hwnd, 0x0010, 0, 0)
        return True

    user32.EnumWindows(callback, 0)


def copy_logs() -> None:
    ARTIFACTS.mkdir(exist_ok=True)
    for name in ("defiladese_runtime.log", "defiladese_native.log", "defiladese_battle.log"):
        source = SE_DIR / name
        if source.is_file():
            shutil.copy2(source, ARTIFACTS / name)


def main() -> int:
    if game_running():
        print("检测到 Defilade 正在运行，拒绝部署和测试。")
        return 3
    if not SRC.is_dir():
        print("模组源码目录不存在。")
        return 2
    if not (SRC / "main.gd").is_file():
        print("模组入口 main.gd 不存在，测试按预期失败。")
        return 2
    runner_name = "probe.gd" if "--team-color-probe" in sys.argv else "test_runner.gd"
    runner = ROOT / "tests" / runner_name
    if not runner.is_file():
        print(f"测试入口不存在：{runner}")
        return 2
    if DEST.exists() and not (DEST / ".workspace-managed").exists():
        print("目标目录已有未知版本，拒绝覆盖。")
        return 4

    ARTIFACTS.mkdir(exist_ok=True)
    shutil.copytree(SRC, DEST, dirs_exist_ok=True)
    (DEST / ".workspace-managed").write_text("managed by workspace tests", encoding="utf-8")
    env = os.environ.copy()
    env["TEAM_COLOR_TEST_RUNNER"] = str(runner)
    output_name = "probe-scene.json" if runner_name == "probe.gd" else "test-results.json"
    env["TEAM_COLOR_TEST_OUTPUT"] = str(ARTIFACTS / output_name)
    extra_args = [arg for arg in sys.argv[1:] if arg != "--"]
    game_output = (ARTIFACTS / "game-stdout.log").open("w", encoding="utf-8")
    proc = subprocess.Popen(
        [str(EXE), "--", "--team-color-self-test"] + extra_args,
        env=env,
        stdout=game_output,
        stderr=subprocess.STDOUT,
    )
    try:
        result = proc.wait(timeout=int(os.environ.get("TEAM_COLOR_TEST_TIMEOUT", "120")))
    except subprocess.TimeoutExpired:
        close_test_window(proc.pid)
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            pass
        game_output.close()
        copy_logs()
        print("测试超时；已向本次测试窗口发送正常关闭请求。")
        return 5
    game_output.close()
    copy_logs()
    print(f"测试进程退出码：{result}")
    return result


if __name__ == "__main__":
    sys.exit(main())
