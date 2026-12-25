<div align="center">
  <img src="icon.svg" width="96" height="96" alt="godot-game-prototype Logo" />
  <h1>godot-game-prototype</h1>

<p align="center">
  <img src="docs/cover.png" alt="godot-game-prototype cover" width="800" />
</p>
  <p><strong>Godot 4 3D 开放世界动作原型：程序化地形、角色骨骼动画与敌人 AI 实验</strong></p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases"><img src="https://img.shields.io/github/v/release/wangchaozhi/godot-game-prototype?color=007aff&label=Release" alt="Release" /></a>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/stargazers"><img src="https://img.shields.io/github/stars/wangchaozhi/godot-game-prototype?style=flat&color=f59e0b" alt="Stars" /></a>
  </p>

  <p>
**简体中文** | [English](README.en.md) | [日本語](README.ja.md)
  </p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases/latest">下载最新版</a>
  </p>
</div>

---

基于 **Godot 4.7**（Forward Plus + Jolt Physics）构建的 3D 游戏原型，用于实验角色动画接入、程序化开放世界地形流式加载、昼夜大气与近战战斗。

## 核心特性

- **程序化开放世界地形（`scripts/terrain.gd`）** —— 围绕玩家流式加载/卸载 `64m` 区块，由多层 `FastNoiseLite` 噪声（大陆 + 丘陵 + 山脉）生成，支持按种子确定性散布树木与岩石，以及基于高度的沙地/草地/岩石/雪地生物群系
- **3D 角色动画控制器（`scripts/player.gd`）** —— 集成 KayKit Adventurers `Knight.glb` 骨骼模型，映射待机（`Idle`）、行走（`Walking_A`）、冲刺（`Running_A`）、起跳/滞空/落地（`Jump_Start` / `Jump_Idle` / `Jump_Land`）与游泳动画，支持移动、冲刺、跳跃、游泳和带辅助锁定的近战攻击
- **敌人 AI 与动态刷怪（`scripts/enemy.gd`、`scripts/main.gd`）** —— 包含史莱姆（`Slime`）、哥布林（`Goblin`）、幽灵火（`Wisp`）三种敌人，具备 `IDLE` / `CHASE` / `ATTACK` / `RECOVER` / `RETURN_HOME` 状态机与围绕玩家的动态生成逻辑
- **动态昼夜与水下氛围** —— 实时昼夜天空与雾效过渡，潜入水面（`WATER_LEVEL`）以下自动切换水下雾效
- **程序化音效（`scripts/sfx.gd`）** —— 纯代码合成 `AudioStreamWAV` 脚步声与交互音效，无需外部音频文件
- **HUD 界面（`scripts/hud.gd`）** —— 实时生命条、状态信息显示与死亡结算面板

## 操作说明

| 按键 | 功能 |
| --- | --- |
| `W` / `A` / `S` / `D` 或方向键 | 移动 |
| `Shift` | 冲刺 |
| `Space` | 跳跃 |
| 鼠标移动 | 视角旋转 |
| 鼠标左键 | 近战攻击 |
| `Esc` | 切换鼠标捕获 |

## 目录结构

```text
scenes/
  main.tscn          主 3D 世界场景
  player.tscn        玩家角色与碰撞配置（Knight.glb）
  enemy.tscn         敌人场景
scripts/
  main.gd            昼夜循环、雾效与敌人生成
  terrain.gd         程序化区块流式地形生成
  player.gd          角色移动、动画驱动与战斗
  enemy.gd           敌人属性与 AI 状态机
  hud.gd             血条、实时信息与死亡界面
  sfx.gd             程序化 WAV 音效合成
assets/
  characters/player/ KayKit Knight 模型、贴图与许可文件
docs/
  character_animation_assets.md  角色与动画资产替换指南
```

## 快速开始

1. 安装 **Godot 4.7**（Standard / Forward Plus）。
2. 克隆本仓库并在 Godot 编辑器中导入 `project.godot`。
3. 按 **F5**（或点击 **运行**）启动主场景 `res://scenes/main.tscn`。

如需替换或扩展角色模型与动画片段，请参阅 [docs/character_animation_assets.md](docs/character_animation_assets.md)。

## CI 与发布

推送 Git Tag 后会自动触发 `.github/workflows/godot-ci.yml`，在 Godot 4.7 无头环境下验证项目并导出 **Windows**、**Linux**、**Web** 构建包，自动发布至 GitHub Releases。
