# Defilade 敌我颜色自定义 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在独立代码工作区制作并验收 `team_color_custom`，覆盖小地图、兵牌卡片和头顶兵牌，提供全中文 F9、自定义 RGB、一键预设及精确恢复。

**Architecture:** 主控制器调度雷达、卡片、头顶兵牌三个适配器；原生属性优先，节点独立样式副本其次，只读绘制挂点使用定向覆盖绘制。所有修改由快照存储器记录并在关闭、卸载、热重载和对局结束时恢复。先通过只读局内探测生成当前游戏版本的目标映射，再实现适配器，不猜测卡片和兵牌挂点。

**Tech Stack:** Godot 4 GDScript、DefiladeSE 1.4.0 API 5、Python 3 标准库、Windows Win32 后台截图与窗口消息、Git。

## Global Constraints

- 代码根目录固定为 `D:\KimiData\kimi\tasks\2027-01-02\00-44-26-4d1f0ea9`，不使用 E 盘。
- 只编辑工作区内的源码；游戏目录只用于明确部署和测试，不作为代码编辑区。
- 每次部署和局内操作前必须确认 `Defilade.exe` 未运行且无可见 Defilade 窗口；发现用户已开局则立即停止并报告。
- 新模组为 `mods\team_color_custom\`，不得修改 PCK、DefiladeSE、`libsentry_orig.dll`、PLA、兵种限制、Tier Unlock、空投及其他现有模组。
- F9 标签、说明、选项、按钮和提示全部使用中文。
- 默认 `enabled=true`，两个范围开关均为 `true`，默认预设为原版蓝红：友军 `(41,97,189)`，敌军 `(199,56,41)`。
- 青橙高辨识：友军 `(53,200,255)`，敌军 `(255,138,61)`；蓝黄高对比：友军 `(77,159,255)`，敌军 `(255,212,71)`。
- 只改 RGB，保留每个目标原 alpha；恢复使用修改前快照，不能用原版预设代替恢复。
- 使用 `api.get_player_team()` 和 `api.is_online_mp()`；联机时恢复并停止应用。
- 不读取或绘制战争迷雾中本应隐藏的敌军，不修改网络包、生产规则、单位属性或点击行为。
- 使用 `watch_nodes` 和约 0.5 秒低频补扫，不做每帧全场景遍历。
- 运行中配置只通过 SE 设置 API 修改，不直接写 `defiladese_config.json`。
- 每个任务先写失败测试，确认失败原因正确，再写最小实现并确认通过；每个任务结束后进行独立审查和 Git 提交。
- 未经用户明确选择，不启动子代理；当前会话内逐任务执行。

## 实施修订（局内探测后）

- 原 Task 6 与 Task 7 合并为“兵牌卡片与头顶标识换色”，实现文件改为 `src/team_color_custom/unit_marks_adapter.gd`。
- `UnitRoster` 与 `UnitMarks` 共享 `ours/theirs` 的 `col`，且原生刷新会重建颜色；适配器在自身 `_process` 中仅对已缓存条目重新应用目标色，低频补扫仅用于发现新节点和条目。
- F9 范围开关合并为 `unit_marks_enabled`，注册设置总数为 11 项；原 Task 7 不再单独开发覆盖层。

## File Map

- `src/team_color_custom/mod.json`：中文模组清单。
- `src/team_color_custom/main.gd`：生命周期、F9、低频调度、联机保护、自测入口。
- `src/team_color_custom/palette.gd`：预设、RGB 限制和 Color 生成。
- `src/team_color_custom/snapshot_store.gd`：原生颜色、主题样式、主题颜色的快照、所有权检查与恢复。
- `src/team_color_custom/radar_adapter.gd`：雷达直接改色和只读时的绘制兜底。
- `src/team_color_custom/unit_marks_adapter.gd`：共享兵牌卡片与头顶标识颜色源的可逆改色及可见性过滤。
- `src/team_color_custom/targets.json`：由只读探测生成并人工核对的当前版本目标映射。
- `tests/test_runner.gd`：游戏内单元测试入口，写 JSON 结果并正常退出测试进程。
- `tests/fixtures/readonly_radar.gd`：只读常量测试夹具。
- `tests/fixtures/writable_radar.gd`：可写颜色变量测试夹具。
- `tests/probe.gd`：只读场景与样式探测器。
- `tools/run_tests.py`：安全检查、部署本模组、启动自测、收集结果。
- `tools/protected_integrity.py`：受保护源码哈希和其他模组配置语义比对。
- `tools/package.py`：只打包验收通过的模组源码与中文说明。
- `docs/使用说明.md`：中文安装、F9 操作和恢复说明。
- `artifacts/`：测试 JSON、日志、截图、哈希差异和验收记录。
- `dist/`：最终离线安装包。

---

### Task 1: 建立项目、保护基线和可重复测试入口

**Files:**
- Create: `.gitignore`
- Create: `src/team_color_custom/mod.json`
- Create: `tests/test_runner.gd`
- Create: `tools/run_tests.py`
- Create: `tools/protected_integrity.py`
- Test: `artifacts/test-results.json`

**Interfaces:**
- Produces: `python tools/run_tests.py` 返回测试进程退出码，结果写入 `artifacts/test-results.json`。
- Produces: `python tools/protected_integrity.py snapshot|verify` 分别写基线和验证受保护文件。
- `main.gd` 保留 `_mod_init(api)`、`_mod_ready(api)`、`_mod_unload()` 生命周期。

- [ ] **Step 1: 写项目忽略规则和最小失败测试**

`.gitignore`：

```gitignore
reference/
backups/
artifacts/
dist/
__pycache__/
*.pyc
```

`tests/test_runner.gd` 先只包含启动契约断言：

```gdscript
extends Node

var failures: Array[String] = []

func run(api, output_path: String) -> void:
	_check(api.manifest.get("id", "") == "team_color_custom", "模组 id 正确")
	_check(api.manifest.get("name", "") == "敌我颜色自定义", "模组名称为中文")
	_check(api.has_method("get_player_team"), "SE API 5 可用")
	_finish(output_path)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func _finish(output_path: String) -> void:
	var f := FileAccess.open(output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"ok": failures.is_empty(), "failures": failures}, "\t"))
		f.close()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
```

- [ ] **Step 2: 确认测试因模组尚未建立而失败**

Run: `python tools/run_tests.py`

Expected: 非零退出，报告中说明部署源目录不存在；不得启动游戏。

- [ ] **Step 3: 建立最小模组和自测入口**

`src/team_color_custom/mod.json`：

```json
{
  "id": "team_color_custom",
  "name": "敌我颜色自定义",
  "short_name": "敌我配色",
  "version": "0.1.0",
  "author": "tafcear",
  "description": "小地图、兵牌卡片与头顶兵牌敌我颜色自定义；全中文设置，一键预设，关闭后精确恢复。需要 DefiladeSE 1.4.0。",
  "priority": 100,
  "depends": [],
  "entry": "main.gd"
}
```

`src/team_color_custom/main.gd` 的最小自测分支：

```gdscript
extends Node

var _api = null

func _mod_init(api) -> void:
	_api = api

func _mod_ready(api) -> void:
	if "--team-color-self-test" not in OS.get_cmdline_user_args():
		return
	var runner_path := OS.get_environment("TEAM_COLOR_TEST_RUNNER")
	var scr = api.load_script(runner_path)
	if scr == null:
		get_tree().quit(2)
		return
	var runner = scr.new()
	add_child(runner)
	runner.call_deferred("run", api, OS.get_environment("TEAM_COLOR_TEST_OUTPUT"))

func _mod_unload() -> void:
	pass
```

`tools/run_tests.py` 必须先检查游戏未运行，再只部署 `team_color_custom`，并通过环境变量传入测试入口和输出路径：

```python
from pathlib import Path
import os, shutil, subprocess, sys

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src" / "team_color_custom"
DEST = Path(r"D:\program\steam\steamapps\common\Defilade\mods\team_color_custom")
EXE = Path(r"D:\program\steam\steamapps\common\Defilade\Defilade.exe")
ARTIFACTS = ROOT / "artifacts"

def game_running():
    text = subprocess.check_output(["tasklist", "/FI", "IMAGENAME eq Defilade.exe"], text=True, errors="ignore")
    return "Defilade.exe" in text

def main():
    if game_running():
        print("检测到 Defilade 正在运行，拒绝部署和测试。")
        return 3
    if not SRC.is_dir():
        print("模组源码目录不存在。")
        return 2
    if DEST.exists() and not (DEST / ".workspace-managed").exists():
        print("目标目录已有未知版本，拒绝覆盖。")
        return 4
    ARTIFACTS.mkdir(exist_ok=True)
    shutil.copytree(SRC, DEST, dirs_exist_ok=True)
    (DEST / ".workspace-managed").write_text("managed by workspace tests", encoding="utf-8")
    env = os.environ.copy()
    runner_name = "probe.gd" if "--team-color-probe" in sys.argv else "test_runner.gd"
    env["TEAM_COLOR_TEST_RUNNER"] = str(ROOT / "tests" / runner_name)
    output_name = "probe-scene.json" if "--team-color-probe" in sys.argv else "test-results.json"
    env["TEAM_COLOR_TEST_OUTPUT"] = str(ARTIFACTS / output_name)
    extra_args = [arg for arg in sys.argv[1:] if arg != "--"]
    proc = subprocess.Popen([str(EXE), "--", "--team-color-self-test"] + extra_args, env=env)
    try:
        return proc.wait(timeout=120)
    except subprocess.TimeoutExpired:
        print("测试超时；不强制结束游戏，请检查测试窗口。")
        return 5

if __name__ == "__main__":
    sys.exit(main())
```

`tools/protected_integrity.py` 对 DefiladeSE、兵种限制、Tier Unlock、空投、PLA 的源码建立 SHA-256 清单，排除运行日志、`dmm-last-game.json` 和 `dumps/`；配置比较时排除本模组自己的 `mod_settings.team_color_custom`，其余键和值必须一致。命令分别为：

Run: `python tools/protected_integrity.py snapshot`

Expected: `backups/protected-baseline.json` 存在，清单包含 `defilade_tactical_balance/default_limits.json`、`tier_unlock`、`airborne_reinforcements` 和 `pla_heavy_brigade`。

- [ ] **Step 4: 运行最小测试并确认通过**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`；`artifacts/test-results.json` 中 `"ok": true`，游戏由测试入口正常退出。

Run: `python tools/protected_integrity.py verify`

Expected: 退出码 `0`，受保护源码和其他模组配置无差异。

- [ ] **Step 5: 初始化项目版本管理并提交**

```bash
git init -b main
git add .gitignore src tests tools docs
git commit -m "chore: establish team color mod project and test harness"
```

---

### Task 2: 配色预设与 RGB 状态转换

**Files:**
- Create: `src/team_color_custom/palette.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Produces: `Palette.get_preset(name: String) -> Dictionary`，返回 `friend`、`enemy` 两个 Color。
- Produces: `Palette.from_channels(values: Dictionary, prefix: String) -> Color`。
- Produces: `Preset` 常量，值为原版蓝红、青橙高辨识、蓝黄高对比、自定义。

- [ ] **Step 1: 写预设和边界失败测试**

```gdscript
func test_palette(api) -> void:
	var p = api.load_script(api.mod_dir.path_join("palette.gd"))
	_check(p != null, "palette.gd 可编译")
	if p == null:
		return
	var cyan_orange: Dictionary = p.get_preset("青橙高辨识")
	_check(cyan_orange["friend"] == Color8(53, 200, 255), "青橙友军色精确")
	_check(cyan_orange["enemy"] == Color8(255, 138, 61), "青橙敌军色精确")
	var c: Color = p.from_channels({"friend_r": -4, "friend_g": 128, "friend_b": 300}, "friend")
	_check(c == Color(0.0, 128.0 / 255.0, 1.0), "RGB 通道限制在 0 到 255")
```

在 `run()` 中调用 `test_palette(api)`。

- [ ] **Step 2: 确认因 palette.gd 不存在而失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项为 `palette.gd 可编译`。

- [ ] **Step 3: 实现配色模块**

```gdscript
extends RefCounted

const PRESET_NAMES := ["原版蓝红", "青橙高辨识", "蓝黄高对比", "自定义"]
const PRESETS := {
	"原版蓝红": {"friend": [41, 97, 189], "enemy": [199, 56, 41]},
	"青橙高辨识": {"friend": [53, 200, 255], "enemy": [255, 138, 61]},
	"蓝黄高对比": {"friend": [77, 159, 255], "enemy": [255, 212, 71]},
}

static func get_preset(preset_name: String) -> Dictionary:
	var data: Dictionary = PRESETS.get(preset_name, PRESETS["原版蓝红"])
	return {
		"friend": Color8(data["friend"][0], data["friend"][1], data["friend"][2]),
		"enemy": Color8(data["enemy"][0], data["enemy"][1], data["enemy"][2]),
	}

static func from_channels(values: Dictionary, prefix: String) -> Color:
	return Color(
		clampi(int(values.get(prefix + "_r", 0)), 0, 255) / 255.0,
		clampi(int(values.get(prefix + "_g", 0)), 0, 255) / 255.0,
		clampi(int(values.get(prefix + "_b", 0)), 0, 255) / 255.0,
		1.0
	)
```

- [ ] **Step 4: 运行测试并确认通过**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`，所有预设和边界断言通过。

- [ ] **Step 5: 提交**

```bash
git add src/team_color_custom/palette.gd tests/test_runner.gd
git commit -m "feat: add team color presets and RGB validation"
```

---

### Task 3: 可逆快照存储器

**Files:**
- Create: `src/team_color_custom/snapshot_store.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Produces: `recolor_property(node: Object, prop: String, color: Color) -> bool`。
- Produces: `recolor_stylebox(control: Control, theme_name: String, field: String, color: Color) -> bool`，`field` 仅允许 `bg_color`、`border_color`、`shadow_color`。
- Produces: `recolor_theme_color(control: Control, theme_name: String, color: Color) -> bool`。
- Produces: `restore_all() -> void`。

- [ ] **Step 1: 写原生属性、共享样式和无覆盖恢复测试**

```gdscript
func test_snapshot_store(api) -> void:
	var scr = api.load_script(api.mod_dir.path_join("snapshot_store.gd"))
	_check(scr != null, "snapshot_store.gd 可编译")
	if scr == null:
		return
	var store = scr.new()
	var rect := ColorRect.new()
	add_child(rect)
	rect.color = Color(0.1, 0.2, 0.3, 0.4)
	_check(store.recolor_property(rect, "color", Color8(53, 200, 255)), "原生颜色可写")
	_check(is_equal_approx(rect.color.a, 0.4), "原生 alpha 保留")
	store.restore_all()
	_check(rect.color == Color(0.1, 0.2, 0.3, 0.4), "原生颜色精确恢复")
	rect.queue_free()

	var panel := PanelContainer.new()
	add_child(panel)
	var shared := StyleBoxFlat.new()
	shared.bg_color = Color(0.2, 0.3, 0.4, 0.5)
	panel.add_theme_stylebox_override("panel", shared)
	_check(store.recolor_stylebox(panel, "panel", "bg_color", Color8(255, 138, 61)), "样式副本可改色")
	_check(shared.bg_color == Color(0.2, 0.3, 0.4, 0.5), "共享原样式未被修改")
	_check(panel.get_theme_stylebox("panel") != shared, "节点使用独立样式副本")
	store.restore_all()
	_check(panel.get_theme_stylebox("panel") == shared, "恢复原覆盖资源引用")
	panel.remove_theme_stylebox_override("panel")
	_check(store.recolor_stylebox(panel, "panel", "bg_color", Color8(77, 159, 255)), "无原覆盖时也可改色")
	store.restore_all()
	_check(not panel.has_theme_stylebox_override("panel"), "无原覆盖时恢复为无覆盖")
	panel.queue_free()
```

- [ ] **Step 2: 确认因存储器不存在而失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项为 `snapshot_store.gd 可编译`。

- [ ] **Step 3: 实现属性快照和所有权检查**

```gdscript
extends RefCounted

var _records: Dictionary = {}

func _has_prop(obj: Object, prop_name: String) -> bool:
	for p in obj.get_property_list():
		if str(p.get("name", "")) == prop_name:
			return true
	return false

func recolor_property(node: Object, prop_name: String, color: Color) -> bool:
	if node == null or not is_instance_valid(node) or not _has_prop(node, prop_name):
		return false
	var before_v = node.get(prop_name)
	if not (before_v is Color):
		return false
	var before: Color = before_v
	var key := "%d:p:%s" % [node.get_instance_id(), prop_name]
	if not _records.has(key):
		_records[key] = {"kind": "property", "node": node, "original": before, "applied": before, "prop": prop_name}
	var rec: Dictionary = _records[key]
	if node.get(prop_name) != rec["applied"]:
		return false
	var desired := Color(color.r, color.g, color.b, before.a)
	node.set(prop_name, desired)
	if node.get(prop_name) != desired:
		node.set(prop_name, before)
		return false
	rec["applied"] = desired
	return true
```

- [ ] **Step 4: 实现样式副本、主题颜色和恢复**

`recolor_stylebox()` 必须保存原有效样式、原覆盖资源引用、`had_override`、独立工作副本、字段原色和最后写入色。重复应用前，只有当前覆盖仍是工作副本且字段色仍等于最后写入色才继续；否则返回 `false`，表示所有权已变化。

`recolor_theme_color()` 使用同样的快照规则记录 `has_theme_color_override()` 和原覆盖色。`restore_all()` 的核心恢复逻辑：

```gdscript
func restore_all() -> void:
	for rec in _records.values():
		var node = rec.get("node")
		if node == null or not is_instance_valid(node):
			continue
		match str(rec["kind"]):
			"property":
				if node.get(rec["prop"]) == rec["applied"]:
					node.set(rec["prop"], rec["original"])
			"stylebox":
				var control := node as Control
				if control.get_theme_stylebox(rec["theme"]) == rec["work"] and rec["work"].get(rec["field"]) == rec["applied"]:
					if rec["had_override"]:
						control.add_theme_stylebox_override(rec["theme"], rec["original_override"])
					else:
						control.remove_theme_stylebox_override(rec["theme"])
			"theme_color":
				var control := node as Control
				if control.get_theme_color(rec["theme"]) == rec["applied"]:
					if rec["had_override"]:
						control.add_theme_color_override(rec["theme"], rec["original"])
					else:
						control.remove_theme_color_override(rec["theme"])
	_records.clear()
```

- [ ] **Step 5: 运行测试并确认通过**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`；原样式未变、资源引用和覆盖存在状态均恢复。

- [ ] **Step 6: 提交**

```bash
git add src/team_color_custom/snapshot_store.gd tests/test_runner.gd
git commit -m "feat: add reversible color and style snapshots"
```

---

### Task 4: 只读局内挂点探测与目标映射

**Files:**
- Create: `tests/probe.gd`
- Create: `src/team_color_custom/targets.json`
- Create: `artifacts/probe-scene.json`
- Create: `artifacts/probe-main-menu.jpg`
- Create: `artifacts/probe-skirmish.jpg`

**Interfaces:**
- Produces: `targets.json` 版本字段固定为 `0.1.283`，含 `radar`、`cards`、`markers` 三组。
- 每个卡片／兵牌目标记录原生 `script`、节点名、队伍属性、颜色属性、样式名和可见性属性；没有对应属性的字段省略，不写猜测值。

- [ ] **Step 1: 写只读探测器**

探测器遍历场景树但不调用任何 `set`、样式覆盖或游戏操作方法。每个候选节点记录：

```gdscript
var info := {
	"path": str(node.get_path()),
	"name": str(node.name),
	"class": node.get_class(),
	"script": node.get_script().resource_path if node.get_script() != null else "",
	"properties": [],
	"styleboxes": [],
}
for p in node.get_property_list():
	var pn := str(p.get("name", ""))
	if pn.to_lower().contains("col") or pn.to_lower().contains("team") or pn.to_lower().contains("mark"):
		info["properties"].append({"name": pn, "usage": int(p.get("usage", 0)), "value": str(node.get(pn))})
if node is Control:
	for theme_name in ["panel", "normal", "background", "fill"]:
		var sb: StyleBox = node.get_theme_stylebox(theme_name)
		if sb != null:
			info["styleboxes"].append({"name": theme_name, "type": sb.get_class(), "value": str(sb)})
```

候选条件必须同时满足：原生 `res://scripts/` 路径，且节点名或脚本路径包含 `radar`、`card`、`marker`、`plate`、`squad`、`unit` 之一。输出完整候选清单，不凭名称直接改色。

- [ ] **Step 2: 在主菜单采集并确认无对局改动**

Run: `python tools/run_tests.py -- --team-color-probe`

Expected: `artifacts/probe-scene.json` 写入主菜单候选；`probe-main-menu.jpg` 由 PrintWindow 后台截图生成；不发送生产或地图点击。

- [ ] **Step 3: 新开离线测试局采集动态卡片和兵牌**

再次确认无用户游戏进程后启动测试实例。只进入新的离线遭遇战，不加载用户存档；使用后台截图确认界面，真实前台点击仅用于主菜单“遭遇战／开始”和 F9，不点击生产卡、地图空地或兵种按钮。

Expected: `probe-skirmish.jpg` 同时可见小地图、原生兵牌卡片和至少一个头顶兵牌；`probe-scene.json` 已追加局内候选。

- [ ] **Step 4: 生成并审查 targets.json**

雷达条目必须包含 `COL_FRIEND`、`COL_ENEMY` 及 `_world_to_map`；卡片和头顶兵牌条目必须来自实际截图与场景记录交集。若三类中任何一类不能明确定位，停止后续适配器任务并回到设计复核，不用宽泛颜色替换代替定位。

- [ ] **Step 5: 提交探测器和经核对的映射**

```bash
git add tests/probe.gd src/team_color_custom/targets.json
git commit -m "test: map native team color targets for game 0.1.283"
```

---

### Task 5: 雷达换色与只读兜底

**Files:**
- Create: `tests/fixtures/readonly_radar.gd`
- Create: `tests/fixtures/writable_radar.gd`
- Create: `src/team_color_custom/radar_adapter.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Consumes: `SnapshotStore.recolor_property()` 和 `targets.json.radar`。
- Produces: `apply(radar: Control, friend: Color, enemy: Color) -> bool`。
- Produces: `restore() -> void`。
- Produces: `uses_overlay() -> bool`，用于测试只读常量路径。

- [ ] **Step 1: 写可写变量与只读常量夹具测试**

`writable_radar.gd`：

```gdscript
extends Control
var COL_FRIEND := Color(0.16, 0.38, 0.74, 1.0)
var COL_ENEMY := Color(0.78, 0.22, 0.16, 1.0)
```

`readonly_radar.gd`：

```gdscript
extends Control
const COL_FRIEND := Color(0.16, 0.38, 0.74, 1.0)
const COL_ENEMY := Color(0.78, 0.22, 0.16, 1.0)
```

测试分别断言：可写夹具直接改色且 `uses_overlay()==false`；只读夹具写入失败后 `uses_overlay()==true`；`restore()` 后两个原色与初始值完全一致。

- [ ] **Step 2: 确认适配器缺失导致失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项明确指出 `radar_adapter.gd` 不可加载。

- [ ] **Step 3: 实现直接改色和失败回退**

```gdscript
extends RefCounted

var _store = null
var _overlay = null

func _init(store_script) -> void:
	_store = store_script.new()

func apply(radar: Control, friend: Color, enemy: Color) -> bool:
	if radar == null or not is_instance_valid(radar):
		return false
	var ok_friend: bool = _store.recolor_property(radar, "COL_FRIEND", friend)
	var ok_enemy: bool = _store.recolor_property(radar, "COL_ENEMY", enemy)
	if ok_friend and ok_enemy:
		radar.queue_redraw()
		return true
	_store.restore_all()
	_attach_overlay(radar, friend, enemy)
	return false

func uses_overlay() -> bool:
	return _overlay != null and is_instance_valid(_overlay)

func restore() -> void:
	_store.restore_all()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
```

- [ ] **Step 4: 实现迷雾安全兜底绘制**

兜底层使用 `mouse_filter=Control.MOUSE_FILTER_IGNORE`，只读取雷达原生 `_friends`、`_friend_vehicles`、`_friend_squads` 和 `_contacts`，坐标只调用原生 `_world_to_map()`。敌人条目必须来自 `_contacts`，不得从全量敌军数组补画。覆盖点与原标记中心一致，尺寸按探测截图对齐；`restore()` 断开绘制信号并释放覆盖层。

- [ ] **Step 5: 运行单元测试和局内截图验证**

Run: `python tools/run_tests.py`

Expected: 可写和只读路径均通过，恢复后颜色精确一致。

Run: `python tools/protected_integrity.py verify`

Expected: 退出码 `0`。局内截图分别保存为 `artifacts/radar-custom.jpg` 与 `artifacts/radar-restored.jpg`，自定义标记无重影，恢复截图与探测基线的颜色一致。

- [ ] **Step 6: 提交**

```bash
git add src/team_color_custom/radar_adapter.gd tests
git commit -m "feat: add reversible radar team recoloring"
```

---

### Task 6: 兵牌卡片独立样式换色

**Files:**
- Create: `src/team_color_custom/card_adapter.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Consumes: `targets.json.cards`、`SnapshotStore.recolor_stylebox()`、`recolor_theme_color()`、`recolor_property()`。
- Produces: `apply_card(card: Control, player_team: int, friend: Color, enemy: Color) -> bool`。
- Produces: `restore() -> void`。

- [ ] **Step 1: 写共享样式、队伍判断和恢复测试**

测试卡片带 `team` 属性及 `StyleBoxFlat.border_color`。分别设 `team=0`、`player_team=0` 和 `team=1`、`player_team=0`，断言使用友军色和敌军色；断言共享样式不变、卡片布局尺寸不变、恢复后原覆盖资源引用一致。

- [ ] **Step 2: 确认适配器缺失导致失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项明确指出 `card_adapter.gd` 不可加载。

- [ ] **Step 3: 按目标映射实现卡片适配器**

```gdscript
extends RefCounted

var _store = null
var _targets: Array = []

func _init(store_script, targets: Array) -> void:
	_store = store_script.new()
	_targets = targets

func apply_card(card: Control, player_team: int, friend: Color, enemy: Color) -> bool:
	if card == null or not is_instance_valid(card) or card.get_script() == null:
		return false
	var script_path := card.get_script().resource_path
	for target in _targets:
		if str(target["script"]) != script_path:
			continue
		var team := int(card.get(target["team_property"]))
		var color := friend if team == player_team else enemy
		var ok := true
		for rule in target["rules"]:
			match str(rule["kind"]):
				"stylebox":
					ok = _store.recolor_stylebox(card, rule["theme"], rule["field"], color) and ok
				"theme_color":
					ok = _store.recolor_theme_color(card, rule["theme"], color) and ok
				"property":
					ok = _store.recolor_property(card, rule["property"], color) and ok
		return ok
	return false

func restore() -> void:
	_store.restore_all()
```

- [ ] **Step 4: 验证测试、动态卡片和现有模组哈希**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`。新开卡片在节点监听或 0.5 秒补扫后换色，价格、兵种图标、按钮状态和布局不变。

Run: `python tools/protected_integrity.py verify`

Expected: 退出码 `0`，尤其 `default_limits.json`、Tier Unlock 列表和空投配置无变化。

- [ ] **Step 5: 提交**

```bash
git add src/team_color_custom/card_adapter.gd tests/test_runner.gd
git commit -m "feat: add reversible unit card team recoloring"
```

---

### Task 7: 头顶兵牌换色与可见性保护

**Files:**
- Create: `src/team_color_custom/marker_adapter.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Consumes: `targets.json.markers` 和三个快照接口。
- Produces: `apply_marker(marker: Control, player_team: int, friend: Color, enemy: Color) -> bool`。
- Produces: `restore() -> void`。

- [ ] **Step 1: 写敌我、可见性和其他模组隔离测试**

测试覆盖玩家为 `0` 和 `1` 两种队伍；`visible=false` 或原生迷雾属性为隐藏时返回 `false` 且不创建覆盖层；脚本路径属于 `defilade_unit_veterancy`、`field_radio_downed` 或 DefiladeSE 时直接跳过。

- [ ] **Step 2: 确认适配器缺失导致失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项明确指出 `marker_adapter.gd` 不可加载。

- [ ] **Step 3: 实现原生优先改色**

复用 Task 6 的规则执行方式，但在任何改色前检查目标映射中的可见性属性和节点 `is_visible_in_tree()`。仅当目标脚本精确匹配 `targets.json.markers` 时执行，不使用名称模糊匹配扩大范围。

- [ ] **Step 4: 实现只读兵牌的覆盖绘制**

覆盖层只读取原生已经生成的兵牌绘制项或可见单位数据；敌方单位必须通过原生 `fog_hid`／可见性检查。保留原生 `unit_markers`、`unit_marks_opacity`、选中、悬停、缩放和隐藏状态，不新增常显兵牌。

- [ ] **Step 5: 运行测试并核对截图**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`。保存 `artifacts/markers-custom.jpg`、`artifacts/markers-restored.jpg`；老兵星标和伤员标记样式不变，无迷雾中敌军、无重影、无鼠标拦截。

- [ ] **Step 6: 提交**

```bash
git add src/team_color_custom/marker_adapter.gd tests/test_runner.gd
git commit -m "feat: add fog-safe overhead marker recoloring"
```

---

### Task 8: 全中文 F9、预设同步和生命周期调度

**Files:**
- Modify: `src/team_color_custom/main.gd`
- Modify: `tests/test_runner.gd`

**Interfaces:**
- Consumes: 三个适配器的 `apply*`、`restore`，以及 `Palette`。
- Produces: 12 个注册设置：`enabled`、三个范围开关、`preset`、六项 RGB、`restore_action`。
- Produces: `apply_all() -> void`、`restore_all() -> void`、`_schedule_panel_refresh() -> void`。

- [ ] **Step 1: 写中文设置、预设回写和联机保护测试**

断言所有注册标签、描述和选项不含英文界面文案；选择青橙后六项 RGB 精确更新且预设保持青橙；模拟同步期间 RGB 回调不会把预设改为自定义；手动改一项 RGB 后预设为自定义；`is_online_mp=true` 时三个适配器均收到恢复调用且不收到应用调用。

- [ ] **Step 2: 确认完整控制器尚未实现而失败**

Run: `python tools/run_tests.py`

Expected: 退出码 `1`，失败项指出缺少设置注册或 `apply_all`。

- [ ] **Step 3: 注册设置并实现同步保护**

```gdscript
const DEFAULTS := {
	"enabled": true,
	"radar_enabled": true,
	"cards_enabled": true,
	"markers_enabled": true,
	"preset": "原版蓝红",
	"friend_r": 41, "friend_g": 97, "friend_b": 189,
	"enemy_r": 199, "enemy_g": 56, "enemy_b": 41,
}

var _syncing_preset := false
var _refresh_pending := false

func _on_preset_changed(value) -> void:
	var preset_name := str(value)
	if preset_name == "自定义" or _syncing_preset:
		apply_all()
		return
	_syncing_preset = true
	var colors: Dictionary = _palette.get_preset(preset_name)
	for side in ["friend", "enemy"]:
		var c: Color = colors[side]
		_api.set_setting(side + "_r", int(round(c.r * 255.0)))
		_api.set_setting(side + "_g", int(round(c.g * 255.0)))
		_api.set_setting(side + "_b", int(round(c.b * 255.0)))
	_syncing_preset = false
	apply_all()
	_schedule_panel_refresh()

func _on_channel_changed(_value) -> void:
	if not _syncing_preset and str(_api.get_setting("preset", "原版蓝红")) != "自定义":
		_syncing_preset = true
		_api.set_setting("preset", "自定义")
		_syncing_preset = false
	apply_all()
	_schedule_panel_refresh()
```

`_schedule_panel_refresh()` 在 RGB 连续变化时使用 0.6 秒防抖；只在等待结束后调用 SE 菜单的延迟刷新，不在拖动过程中重建滑块。

- [ ] **Step 4: 实现调度、恢复和卸载**

`apply_all()` 在 `enabled=false`、不在图形 HUD 进程或 `is_online_mp()` 时调用 `restore_all()` 并返回。分类关闭只恢复对应适配器。`_mod_unload()` 调用全量恢复、取消待执行刷新、移除快捷控件并停止处理；对局结束同样恢复，防止节点复用残留。

- [ ] **Step 5: 验证 F9 和完整单元测试**

Run: `python tools/run_tests.py`

Expected: 退出码 `0`。F9 截图 `artifacts/f9-zh.jpg` 中模组名、12 项设置、预设选项和提示均为中文；预设后滑条同步，RGB 拖动无控件丢失。

- [ ] **Step 6: 提交**

```bash
git add src/team_color_custom/main.gd tests/test_runner.gd
git commit -m "feat: add Chinese F9 controls and lifecycle scheduling"
```

---

### Task 9: 完整验收、中文说明和安装包

**Files:**
- Create: `docs/使用说明.md`
- Create: `tools/package.py`
- Create: `artifacts/acceptance.md`
- Create: `dist/team_color_custom-0.1.0.zip`
- Modify: `src/team_color_custom/mod.json`

**Interfaces:**
- Produces: 压缩包根目录为 `team_color_custom/`，包含 `mod.json`、全部运行 GDScript、`targets.json` 和 `使用说明.md`，不含测试、日志、`.workspace-managed` 或绝对工作区路径。

- [ ] **Step 1: 执行功能与恢复矩阵**

逐项保存截图和测试记录：三类标识 × 原版蓝红／青橙／蓝黄／自定义 RGB；三个分类开关；总开关；模组卸载；SE 热重载；对局结束与重开；蓝方和红方；重启后配置保留。

Expected: 所有修改项在关闭后等于修改前快照；覆盖层和监听器不累积；生产、点击、兵种限制和空投行为不变。

- [ ] **Step 2: 执行联机与兼容性保护验证**

使用模拟联机单元测试确认自动恢复，不进入公开匹配做破坏性测试。核对老兵、伤员、PLA 自建元素不被误改，无迷雾信息增加。

Run: `python tools/protected_integrity.py verify`

Expected: 退出码 `0`，受保护源码和其他模组配置完全一致。

- [ ] **Step 3: 写中文使用说明和实际验收记录**

`docs/使用说明.md` 包含安装路径、F9 操作、三种预设、自定义 RGB、分类开关、关闭恢复和卸载方法。`artifacts/acceptance.md` 只记录实际执行的项目；模拟联机明确标为“模拟测试”，未实测的公开联机不得写“已通过”。

- [ ] **Step 4: 构建并检查离线安装包**

`tools/package.py` 使用 `zipfile` 按固定文件清单打包，将 `docs/使用说明.md` 写入包内 `team_color_custom/使用说明.md`，并在打包前检查所有运行脚本不含 `TEAM_COLOR_TEST_RUNNER` 以外的测试路径依赖。

Run: `python tools/package.py`

Expected: `dist/team_color_custom-0.1.0.zip` 可解压，清单只含运行所需文件；从压缩包另解压到工作区临时目录后，JSON 和 GDScript 编译检查通过。

- [ ] **Step 5: 最终复核并提交**

再次确认无用户游戏进程，保存最终配置备份和哈希验证结果。

```bash
git add src tests tools docs
git commit -m "release: team color custom 0.1.0"
git status --short
```

Expected: 工作区无未提交源码改动；最终回复提供压缩包、中文设置入口、已实测项目和任何明确的未实测边界。
