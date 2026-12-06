# A–D 独立修复：finished-checkpoint

该修复的触发与执行依据见 `docs/tasks/abcd-20261206/A.md` 与 `EXECUTION.md`。通关后须同时清除主存档和备份，拒接不清旧档。

回归：`tests/godot/ending_checkpoint.gd`；在隔离 XDG_DATA_HOME 下用 Godot 4.7 headless 运行。
