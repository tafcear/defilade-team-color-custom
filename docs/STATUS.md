# 当前状态与验收记录

更新日期：2027-01-02

## 当前分支

- 开发分支：`feature/team-color-custom`
- 公开仓库：https://github.com/tafcear/defilade-team-color-custom
- 评审：[PR #1](https://github.com/tafcear/defilade-team-color-custom/pull/1)，未合并。
- 模组版本：开发中，尚未发布安装包。

## 已完成

### 稳定刷新

- 主控制器使用 `process_priority = 1000`，在原生 UI 更新后统一处理。
- 使用 `PROCESS_MODE_ALWAYS`，暂停和继续共用同一处理顺序。
- 连续两轮暂停／继续后，采集到的颜色帧未出现交替变色。

### 原生逐玩家身份

- 3V3 比赛配置包含六个席位。
- 实测原生身份色：我方蓝、黄、绿，敌方品红、白、橙。
- 同一身份色下有多组单位，可据此归并为一个玩家。
- `mine=true` 用于标记本地玩家，其他友军和敌方保持各自身份。

### 可视化玩家面板

- F9 精简为 5 项设置：总开关、雷达范围、兵牌范围、打开面板、恢复原版。
- 面板位于 F9 之上（`layer = 140`）。
- 24 个直观色块，玩家逐行显示名称、席位和当前颜色预览。
- 关闭迷雾后，3V3 标题正确显示“3 对 3”，六位玩家全部出现。
- 实测敌方 2 改为紫色、友军 2 改为青色，其他玩家不受影响。
- 恢复本局默认配色后，六位玩家恢复各自原生身份色。

### 配置与恢复

- 玩家覆盖色保存到 `user://team_color_custom/player_colors.json`。
- 无覆盖配置时直接走原生恢复路径，不强行把雷达蓝套到其他控件上。
- 模拟联机测试会停止应用并恢复。
- 499 个受保护文件及其他模组配置均未发生变化。

## 尚未完成

- 雷达仍使用我方／敌方两组颜色，尚未逐玩家区分。
- 原版兵模臂章材质同步尚未实现。
- PLA 不在支持范围内，不修改 PLA 或其文件。
- 尚未制作安装包。
- 两张实测截图尚待通过支持二进制的通道上传；README 暂不显示失效图片链接。

## 验收证据

- `docs/images/player-panel-six.jpg`：3 对 3 六玩家面板。
- `docs/images/player-panel-custom.jpg`：敌方 2 紫色、友军 2 青色的独立预览。
- 本地 `artifacts/` 保存暂停帧、实测日志和其他截图，不进入公开仓库。

## 项目维护约定

- 功能开发在独立 worktree 和 `feature/team-color-custom` 分支完成。
- 未完成的探测代码不得进入提交。
- 每个功能提交前运行 `python tools/run_tests.py`。
- 安装或实测前后运行 `python tools/protected_integrity.py verify`，不得破坏其他模组。
