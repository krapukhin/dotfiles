# Dotfiles

Мои настройки для разработки на Ubuntu и macOS. У каждого инструмента свой конфиг. Общего установщика нет.

| Инструмент | Что внутри |
|---|---|
| [Pi](pi/README.md) | Инструкции, навыки, эксперты, защита Git и синхронизация между машинами |
| [Neovim](nvim/README.md) | Редактор для Python в терминале на Ubuntu, темы и горячие клавиши |
| [Vim](vim/.vimrc) | Системный буфер обмена, история отмены, русская раскладка и [шпаргалка](vim/vimrc_cheatsheet.md) |
| [VS Code](vscode/settings.json) | Python с `.venv` проекта, Jupyter, Ruff, Vim, Git и Remote SSH |
| [Cursor](cursor/settings.json) | Remote SSH и работа с Jupyter Notebook |
| [VisiData](visidata/config.py) | Управление таблицами в русской раскладке |
| [Zsh](zsh/.zshrc) | Oh My Zsh, Powerlevel10k, Git и подсветка синтаксиса |

Для Pi нужен соседний клон `krapukhin-skills`. Сначала проверь изменения командой `./pi/sync-pi --check`. [Подключение скиллов, обновление настроек и откат](pi/README.md#синхронизация). [Разрешения на commit и push](pi/README.md#как-разрешить-commit-и-push) задаются отдельно в каждом клоне.
