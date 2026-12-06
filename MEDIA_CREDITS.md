# 图片、影片与叙事素材许可

团队原创及有权再授权的素材采用 **CC BY 4.0**。

署名：**望秦社 / Geng contributors —《更 · The Night Watch》**。

图片、程序生成纹理、对白文本、叙事文本、团队制作的游戏演示及宣传片中属于团队的原创部分，按 [ASSET_LICENSE.md](ASSET_LICENSE.md) 授权。素材逐文件许可见 [data/asset_licenses.json](data/asset_licenses.json)。

作品包含的第三方录音、字体及软件组件继续采用其原许可；整合、剪辑或音频处理不改变其原许可及署名义务。相关声明随游戏一起提供，见 [AUDIO_CREDITS.md](AUDIO_CREDITS.md)、`LICENSES/` 和 `vendor/THREE-LICENSE.txt`。

## Gemini49 街景与剪影

2026-12-06按用户Spec B生成五张1280×720明代海防街景底图及十张独立PNG剪影。使用MiniMax `image-01`；东码头、豆腐坊底图中的人物经 `MiniMax-H3-Image` 定向编辑移除，角色只在独立图层中出现。提示词、参数、来源引用与SHA256见 `data/media/gemini49_production.json`、`data/media/gemini49_assets.json` 和 `scripts/refine_gemini49_art.py`。人物层去除底色、保留暗部笔触并裁切为透明贴图，底图作游戏画幅裁切。署名：望秦社 / Geng contributors；成品按CC BY 4.0提供，原三张守夜插画继续使用。
