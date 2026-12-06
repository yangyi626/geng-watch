# 报警图层枚举修正（#74）

#72新增图层误用了不存在的TextureRect.STRETCH_KEEP_ASPECT_COVER，导致DirectorView解析失败并阻塞主场景。改为Godot4.7支持的STRETCH_KEEP_ASPECT_COVERED，与项目原有watch_presentation.gd中的同类背景一致，保留按比例覆盖窗口的意图。

这是上一轮改动引入的启动回归。按用户持续的“别做测试，直接合并”要求，本次只核对了Issue提供的Godot4.7实际枚举证据、既有有效调用及差异，未运行引擎、主场景加载或导入测试；不将静态修正称为实际启动验收。
