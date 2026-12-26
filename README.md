# First Take

Пошаговая тактическая головоломка в 3D. Игрок планирует схватку целиком, смотрит её в движении и может исправить отдельный шаг после поражения.

[Дизайн-документ](docs/game-design.md)

## Запуск

1. Установите Godot 4.8 и Git LFS. Один раз выполните `git lfs install`.
2. Клонируйте репозиторий командой `git clone https://github.com/qwers451/first-take.git`.
3. Импортируйте `project.godot` в Godot и нажмите F5.

Сейчас в стартовой сцене есть площадка, свет и камера. Боевая система пока в разработке.

## Разработка

- В проект включён [Godot MCP 0.6.1](https://github.com/tomyud1/godot-mcp) с [лицензией MIT](addons/godot_mcp/LICENSE). Плагин подключается к локальному серверу на порту 6505. Его можно отключить в настройках проекта.
- Для создания моделей можно использовать [Sculta](https://github.com/wrong-nebula/sculta) и [Blender](https://www.blender.org/) с [MCP for Blender](https://github.com/ahujasid/mcp-for-blender). Серверы MCP настраиваются локально у каждого разработчика.
- Git LFS отслеживает файлы GLB, BLEND, FBX, WAV и EXR.
