# Defilade 敌我颜色自定义

基于 DefiladeSE 1.4.0 的敌我标识配色模组，目标覆盖小地图、兵牌卡片和头顶兵牌。

## 目标功能

- 全中文 F9 设置界面
- 敌我双方独立 RGB 自定义
- 原版蓝红、青橙高辨识、蓝黄高对比一键预设
- 三类标识独立开关
- 关闭、卸载和热重载时按快照精确恢复
- 联机自动停用，不增加战争迷雾信息

## 当前状态

项目已初始化，设计和实施计划已经完成，功能正在开发中。**目前没有可安装发布版本。**

## 运行环境

- Defilade `0.1.283`
- DefiladeSE Release 13（内部版本 `1.4.0`，API `5`）

## 项目结构

- `src/team_color_custom/`：模组源码
- `tests/`：自动测试与只读挂点探测
- `tools/`：部署、完整性校验和打包工具
- `docs/`：设计、计划和中文使用说明
- `artifacts/`：本地测试证据，不上传
- `dist/`：本地安装包，不上传

详细设计见 `docs/superpowers/specs/2027-01-02-team-color-custom-design.md`，实施计划见 `docs/superpowers/plans/2027-01-02-team-color-custom.md`。
