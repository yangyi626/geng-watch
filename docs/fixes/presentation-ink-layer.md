# 背景前方的墨色图层

`WatchPresentation._draw()` 绘制底部墨色渐变、菜单暗角及旧版场景鼓槌，但两张全屏图片是默认画在父节点前方的子节点，遮住了这些自绘内容。

两张背景图现均设置 `show_behind_parent = true`，使父节点自绘在它们前方。背景图之间的前后交换及交叉淡化仍沿用原路径；界面文字属于更高层的独立控件。

已对照 Godot 官方 `4.7-stable/doc/classes/CanvasItem.xml` 中 `show_behind_parent` 的声明，并静态核查两张图片的构造和切换。按用户既有指令未运行 Godot 或自动测试；底部文字、题名暗角、旧版鼓槌及背景交叉淡化的实际显示仍待运行验证。
