# Godot 4.7 构建与分发

当前运行时为 **Godot 4.7 stable Standard / GDScript / 2D / GL Compatibility**。不是 .NET 工程，不需要 Node.js、npm 或 Three.js。Web 版由同一个 Godot 工程导出 WebAssembly 和加载脚本。

## 引擎与模板

从 [Godot 官方 4.7 stable 发布页](https://github.com/godotengine/godot-builds/releases/tag/4.7-stable)安装编辑器和相同版本的导出模板。模板版本为 `4.7.stable`。

本次验证的编辑器输出：`4.7.stable.official.5b4e0cb0f`。官方 Linux 编辑器 ZIP 的 SHA256 为 `0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c`；模板 TPZ 的 SHA256 为 `9714459dc071907c0f3d5f17d608faf69e7cda21331fc5d39c4503ffa4e99eec`。

用编辑器打开根目录 `project.godot`，完成导入后按 F5。场景入口为 `scenes/main.tscn`。

## 验证

以下命令在仓库根目录执行；将 `GENG_GODOT` 设为已安装的 Godot 4.7 可执行文件：

```sh
export GENG_GODOT=/path/to/Godot_v4.7-stable_linux.x86_64
"$GENG_GODOT" --version
python3 scripts/verify_release.py
"$GENG_GODOT" --headless --editor --import --path .
"$GENG_GODOT" --headless --path . --script res://tests/godot/director_rules.gd
XDG_DATA_HOME="$PWD/.local/geng-godot-test-godot47" "$GENG_GODOT" --headless --path . --script res://tests/godot/director_integration.gd
python3 -m unittest discover -s tests -p 'test_*.py'
```

交互测试使用独立的用户数据目录，不覆盖玩家存档。发布前还要实际启动 Linux 与 Web 导出包，验证画面、输入、声音与制作声明；规则测试不代替实际播放。

## 导出与打包

先提交要发布的代码，保持工作区干净，再运行：

```sh
GENG_GODOT=/path/to/Godot_v4.7-stable_linux.x86_64 bash scripts/export_godot.sh
python3 scripts/package_godot.py
```

脚本拒绝使用其他引擎版本，写入对应提交及引擎版本，先完成导入并记录导入后元数据，再依次导出 Linux x86_64、Windows x86_64 和单线程 Web。输出在 `builds/linux`、`builds/windows`、`builds/web`；ZIP 默认在工作区 `deliverables/geng-watch-godot47`。

导入过程可能为已提交的脚本、shader和图片生成未跟踪的`.gd.uid`、`.gdshader.uid`或`.import`旁文件。发布检查只允许与已提交资源严格配对、内容结构合法且不是符号链接的这些旁文件；所有已跟踪文件的暂存/工作区改动、普通未跟踪文件仍会被拒绝。导入结束时将允许的旁文件路径及SHA-256写进忽略的`data/build_info.json`；导出到打包之间若文件集合或内容再改变，打包会拒绝，需重新从该提交导出。

Web 本地启动脚本使用 Python 3 提供 HTTP 服务。Godot 的 WebAssembly、JavaScript 加载器是 Godot 导出内容；它们不依赖 Three.js。Web 音频需要首次用户交互；浏览器须支持 WebGL 2 / WebAssembly。

## 许可与对应源码

- 项目代码：AGPL-3.0-only，全文为根目录 `LICENSE`。
- 团队原创及有权再授权素材：CC BY 4.0，范围为 `ASSET_LICENSE.md` 与 `data/asset_licenses.json`。
- 第三方录音、字体、Godot 引擎保留原许可与必要署名，见 `AUDIO_CREDITS.md`、`NOTICE.md` 和 `LICENSES/`。
- 历史 MIT 许可只说明早期版本，不改变本版本的 AGPL 许可。

每个运行包附带可独立阅读的许可文本、逐文件素材清单和 `SOURCE_VERSION.json`。同目录提供由该确切 Git 提交及本次导入旁文件共同构成的完整源码 ZIP、`release.json` 及 `SHA256SUMS.txt`。旁文件纳入源码ZIP并与其余源码一起登记在`SOURCE_FILES.json`，不会只让运行包依赖本机未登记的UID。游戏制作页可打开对应提交的源码页面。分发运行包时，应一并提供对应源码 ZIP 及本构建说明；不要只链接随时变化的 main 分支。

源码 ZIP 不需要 Git 历史也能导出：保留其中的 `SOURCE_VERSION.json` 与 `SOURCE_FILES.json`，安装官方引擎及模板后运行同一个导出命令；工具先校验源码快照（包括已记录的导入旁文件）再记录原提交。已入快照的文件内容改变仍会被拒绝；只有为快照内资源合法配对的新生成旁文件可以被记录，普通额外源码不允许混入。若要修改代码后发布新版本，请先建立 Git 仓库并提交修改。重新制作全部分发 ZIP 的打包命令需要 Git 工作区。

源包不包含 `.env`、密钥、缓存、个人授权记录或历史视频；已交付历史视频另行保留。

## 剧情录制工具

Godot 4.7 官方 release 模板不提供编辑器的 `--script` 选项。自动化完整路线录制应向 `scripts/render_director_v7.py` 传入 `--godot /path/to/Godot4.7-editor`（或 `GENG_GODOT`）；工具用该版本引擎加载运行包的嵌入资源，再运行外部录制脚本。未提供支持脚本的引擎时会立即报错，避免空跑整夜。原生发布包本身正常双击游玩，不需要编辑器。
