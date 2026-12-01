# Dungeon Engine for Godot 4

**Dungeon Engine** is a standalone, high-performance 2D grid map generator and renderer for Godot 4. 
It is designed to handle massive maps with zero-lag rendering, procedural dungeon generation, and seamless 2.5D projection swapping.

> **A generic, legend-driven, 2.5D-ready grid engine.** 
> *(一个通用、图例驱动、兼容 2.5D 的 Godot 4 网格地图生成与渲染引擎)*

[![Godot Engine](https://img.shields.io/badge/Godot-4.7%2B-blue.svg)](https://godotengine.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

---

![Dungeon Engine Demo](docs/screenshots/demo.png)

## ✨ Features / 核心特性

- **🚀 Chunk-based Culling Rendering**: Only draws the tiles within the camera viewport, ensuring 60 FPS even on 1000x1000+ maps. (基于 Chunk 的视口裁剪渲染，超大尺寸地图也能满帧运行)
- **🗺️ Procedural Generation**: Built-in Room-Corridor generation, Poisson Disk Sampling, and BFS connectivity validation. (内置房间生成、泊松盘撒点、BFS 连通性检测)
- **🏷️ Legend-Driven (No Magic Numbers)**: Pass a semantic dictionary (`{"wall": 7, "floor": 3}`) to generate maps. No more hardcoded tile IDs. (图例驱动，告别硬编码魔数)
- **📐 2.5D Ready**: The rendering layer is completely decoupled from the projection layer via `DrawCommand`. Swap to an isometric view by simply subclassing the `Projector2D`. (渲染与投影完全解耦，子类化投影器即可无缝切换 2.5D 斜视角)
- **🔌 Zero Dependencies**: Completely standalone. No external scripts, no hardcoded asset paths. (零依赖，纯独立插件)

---

## 🛠️ Quick Start / 快速开始

### 1. Installation / 安装
1. Copy the `addons/dungeon_engine/` folder into your Godot project's `addons/` directory. (将 `addons/dungeon_engine/` 复制到你的项目目录下)
2. Enable it in **Project -> Project Settings -> Plugins**. (在项目设置 -> 插件中启用)

### 2. Inject Atlas & Generate Map / 注入图集与生成地图
```gdscript
const DungeonEngine := preload("res://addons/dungeon_engine/src/dungeon_engine.gd")
const MapGenerator := preload("res://addons/dungeon_engine/src/map_generator.gd")
const TileAtlas := preload("res://addons/dungeon_engine/src/tile_atlas.gd")

var engine = DungeonEngine.new()
var gen = MapGenerator.new()

# 1. Set up Atlas (16x16 pixel tiles)
var atlas = TileAtlas.new()
atlas.setup_from_path("res://path/to/your_atlas.png", 16)
engine.set_tile_atlas(atlas)

# 2. Define semantic Legend (No more magic numbers!)
var legend = {"wall": 7, "floor": 3, "water": 11}

# 3. Generate a 40x30 dungeon with 6 rooms
var grid = gen.generate_dungeon(40, 30, randi(), {"room_count": 6}, legend)

# 4. Feed to engine
engine.set_grid(grid)
add_child(engine)
engine.center_on(Vector2(100, 100))

📚 Documentation / 详细文档
For advanced features such as custom projections (2.5D), generation algorithms, and the Legend workflow, please refer to:

👉 docs/USER_GUIDE.md - Hands-on guide and API reference.
👉 ARCHITECTURE.md - How the Chunk culling and DrawCommand pipeline work.

🧪 Testing / 测试与演示
Demo Scene: Run addons/dungeon_engine/demo/demo_scene.tscn to see the engine in action with keyboard controls.

Headless Runner: Run Godot --path . -s addons/dungeon_engine/demo/demo_runner.gd -- --out=res://_dungeon_out to generate and screenshot maps programmatically. (Requires a display environment, cannot use --headless)

Unit Tests: 21/21 tests passed using GUT. Run via Godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://addons/dungeon_engine/tests -gexit.

📄 License / 许可协议
This project is licensed under the MIT License. See the LICENSE file for details.
(本项目采用 MIT 协议开源，详情请参阅 LICENSE 文件。)