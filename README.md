# Defilade 敌我颜色自定义

基于 **DefiladeSE 1.4.0（API 5）** 的原生敌我标识配色模组。当前重点覆盖小地图、兵牌卡片、头顶兵牌及逐玩家配色，提供全中文 F9 和可视化色板。

![3V3 玩家配色面板](docs/images/player-panel-six.jpg)

## 当前可用功能

- **暂停稳定**：本模组固定在原生 UI 更新后处理，暂停和继续时不再交替跳色。
- **逐玩家识别**：通过原生身份色区分玩家，而不是只按双方阵营粗分。
- **动态玩家面板**：按本局实际玩家生成，已实测 3V3 显示“3 对 3”和六行玩家。
- **可视化选色**：每位玩家独立一行、当前颜色预览、24 个直观色块。
- **独立应用**：单个玩家换色不影响其他玩家的原生身份色。
- **精确恢复**：支持恢复本局默认配色和全部恢复原版颜色。
- **联机保护**：检测到联机时停止应用并恢复。
- **配置保存**：玩家覆盖色保存到 `user://team_color_custom/player_colors.json`。

## 尚未完成

- 雷达目前仍是我方／敌方两组颜色，尚未逐玩家区分。
- 原版兵模臂章材质同步尚未实现。
- PLA 不在当前支持范围内，不修改 PLA 或其文件。
- 安装包尚未发布，**目前没有可安装发布版本**。

## 运行环境

- Defilade `0.1.283`
- DefiladeSE Release 13（内部版本 `1.4.0`，API `5`）

## 已验证示例

- 连续两轮暂停／继续，颜色帧保持一致。
- 3V3 原生身份：我方蓝／黄／绿，敌方品红／白／橙。
- 敌方 2 独立改为紫色、友军 2 独立改为青色，其他玩家不受影响。
- 恢复后六位玩家回到各自原生身份色。
- 499 个受保护文件及其他模组配置未发生变化。

![逐玩家独立选色](docs/images/player-panel-custom.jpg)

## 项目结构

- `src/team_color_custom/`：模组清单和 GDScript 源码
- `tests/`：游戏内单元测试、夹具和只读挂点探测
- `tools/`：安全部署、测试、受保护文件校验工具
- `docs/`：设计、计划、当前状态和验收截图
- `artifacts/`：本地测试证据，不上传
- `dist/`：本地安装包，不上传

## 开发检查

```bash
python tools/run_tests.py
python tools/protected_integrity.py snapshot
python tools/protected_integrity.py verify
```

`run_tests.py` 会拒绝在已有游戏进程运行时部署或测试。受保护校验排除本模组自身配置及易变日志。

## 文档

- [当前状态与验收记录](docs/STATUS.md)
- [设计说明](docs/superpowers/specs/2027-01-02-team-color-custom-design.md)
- [实施计划](docs/superpowers/plans/2027-01-02-team-color-custom.md)

## 分支管理

- `main`：公开基线。
- `feature/team-color-custom`：当前经过测试的功能开发分支。
- 开发工作区使用独立 Git worktree，不直接在主分支上改功能。
