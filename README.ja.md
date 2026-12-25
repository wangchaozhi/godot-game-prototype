<div align="center">
  <img src="icon.svg" width="96" height="96" alt="godot-game-prototype Logo" />
  <h1>godot-game-prototype</h1>

<p align="center">
  <img src="docs/cover.png" alt="godot-game-prototype cover" width="800" />
</p>
  <p><strong>プロシージャル地形・キャラクターアニメーション・敵 AI を検証する Godot 4 3D アクションプロトタイプ</strong></p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases"><img src="https://img.shields.io/github/v/release/wangchaozhi/godot-game-prototype?color=007aff&label=Release" alt="Release" /></a>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/stargazers"><img src="https://img.shields.io/github/stars/wangchaozhi/godot-game-prototype?style=flat&color=f59e0b" alt="Stars" /></a>
  </p>

  <p>
[简体中文](README.md) | [English](README.en.md) | **日本語**
  </p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases/latest">最新版をダウンロード</a>
  </p>
</div>

---

**Godot 4.7**（Forward Plus + Jolt Physics）で構築した 3D ゲームプロトタイプです。キャラクターアニメーション、プロシージャルオープンワールド地形のストリーミング、昼夜サイクル、近接戦闘を実験しています。

## 主な機能

- **プロシージャルオープンワールド地形（`scripts/terrain.gd`）** — プレイヤー周囲の `64m` チャンクを動的にロード／アンロード。多層 `FastNoiseLite`（大陸・丘陵・山脈）による高さ生成、シードに基づく決定論的な木・岩の配置、高度に応じたバイオーム（砂・草・岩・雪）
- **3D キャラクターコントローラー（`scripts/player.gd`）** — KayKit Adventurers の `Knight.glb` モデルを使用し、`Idle` / `Walking_A` / `Running_A` / `Jump_Start` / `Jump_Idle` / `Jump_Land` および水中フォールバックの各アニメーションを状態駆動。歩行・ダッシュ・ジャンプ・水泳・ターゲットロック付き近接攻撃に対応
- **敵 AI とスポーン（`scripts/enemy.gd` / `scripts/main.gd`）** — `Slime`、`Goblin`、`Wisp` の 3 種類の敵を実装。`IDLE` / `CHASE` / `ATTACK` / `RECOVER` / `RETURN_HOME` のステートマシンとプレイヤー周囲への動的スポーン
- **ダイナミックな環境表現** — 連続的な昼夜サイクルによる空とフォグの変化、水面（`WATER_LEVEL`）以下での水中フォグ切替
- **プロシージャル効果音（`scripts/sfx.gd`）** — 外部音声ファイル不要で `AudioStreamWAV` の足音や効果音をリアルタイム合成
- **HUD（`scripts/hud.gd`）** — 体力バー、座標・時刻表示、死亡時のリザルトオーバーレイ

## 操作方法

| 入力 | アクション |
| --- | --- |
| `W` / `A` / `S` / `D` または矢印キー | 移動 |
| `Shift` | ダッシュ |
| `Space` | ジャンプ |
| マウス移動 | カメラ回転 |
| 左クリック | 近接攻撃 |
| `Esc` | マウスキャプチャ切替 |

## プロジェクト構成

```text
scenes/
  main.tscn          メイン 3D ワールドシーン
  player.tscn        プレイヤーリグとコリジョン設定（Knight.glb）
  enemy.tscn         敵シーン
scripts/
  main.gd            昼夜サイクル、フォグ、敵スポーナー
  terrain.gd         プロシージャルチャンク地形ジェネレーター
  player.gd          移動、アニメーション制御、戦闘ロジック
  enemy.gd           敵ステータスと AI ステートマシン
  hud.gd             体力バー、情報表示、死亡画面
  sfx.gd             プロシージャル WAV 効果音ライブラリ
assets/
  characters/player/ KayKit Knight モデル、テクスチャ、ライセンス
docs/
  character_animation_assets.md  キャラクター・アニメーション差し替えガイド
```

## はじめに

1. **Godot 4.7**（Standard / Forward Plus）をインストールします。
2. リポジトリをクローンし、Godot エディタで `project.godot` を開きます。
3. **F5**（または **実行**）を押して `res://scenes/main.tscn` を起動します。

キャラクターモデルやアニメーションの差し替え手順は [docs/character_animation_assets.md](docs/character_animation_assets.md) を参照してください。

## CI とリリース

Git タグをプッシュすると `.github/workflows/godot-ci.yml` が実行され、Godot 4.7 のヘッドレス環境で検証後、**Windows** / **Linux** / **Web** 向けビルドをエクスポートして GitHub Releases に公開します。
