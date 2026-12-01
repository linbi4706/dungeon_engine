@tool
extends EditorPlugin

## Dungeon Engine 插件入口。
## 本插件是纯运行时库（不提供编辑器面板/导入器），启用/停用只做资源注册。
## 主要使用方式：在场景里直接 instance DungeonEngine 节点（或代码 new()），
## 不依赖本插件是否在编辑器里勾选启用 —— 核心脚本都在 res://addons/dungeon_engine/src/ 下。

func _enter_tree() -> void:
	pass

func _exit_tree() -> void:
	pass
