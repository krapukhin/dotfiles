vim.keymap.set('n', 'K', 'i<CR><Esc>')

vim.api.nvim_create_autocmd('TextYankPost', {
  group = vim.api.nvim_create_augroup('SystemClipboardYank', { clear = true }),
  callback = function()
    if vim.v.event.operator == 'y' and vim.v.event.regname == '' and vim.fn.has('clipboard') == 1 then
      vim.fn.setreg('+', vim.v.event.regcontents, vim.v.event.regtype)
    end
  end,
})

-- VS Code управляет своим интерфейсом, подсветкой и языковыми серверами.
if vim.g.vscode then return end

local config_file = debug.getinfo(1, 'S').source:sub(2)
local config_dir = vim.fs.dirname(vim.uv.fs_realpath(config_file) or config_file)
dofile(vim.fs.joinpath(config_dir, 'habits.lua'))

vim.g.mapleader = ' '
vim.o.number = true
vim.o.signcolumn = 'yes'
vim.o.termguicolors = true
vim.o.splitbelow = true
vim.o.splitright = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.undofile = true
vim.o.expandtab = true
vim.o.shiftwidth = 4
vim.o.softtabstop = -1
vim.o.tabstop = 4
vim.o.autoread = true
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter' }, { command = 'checktime' })
-- Основные цвета Default High Contrast Light и One Dark Modern из VS Code.
local palettes = {
  light = {
    bg = '#ffffff', fg = '#292929', panel = '#f2f2f2', selection = '#cce4ff',
    search = '#ffd680', muted = '#515151', keyword = '#0f4a85', control = '#b5200d',
    str = '#0f4a85', func = '#5e2cbc', type = '#185e73', number = '#096d48', id = '#001080',
  },
  dark = {
    bg = '#282c34', fg = '#abb2bf', panel = '#21252b', selection = '#404959',
    search = '#42557b', muted = '#7d8594', keyword = '#c792ea', control = '#c792ea',
    str = '#98c379', func = '#61afef', type = '#dbb979', number = '#ebb07a', id = '#e06c75',
  },
}

-- gsettings из Conda может вернуть значение по умолчанию вместо настройки GNOME.
local gsettings = '/usr/bin/gsettings'
local active_theme
local function sync_system_theme()
  local mode = active_theme or 'light'
  if vim.fn.executable(gsettings) == 1 then
    local result = vim.system({ gsettings, 'get', 'org.gnome.desktop.interface', 'color-scheme' },
      { text = true }):wait(300)
    if result.code == 0 then
      mode = vim.trim(result.stdout) == "'prefer-dark'" and 'dark' or 'light'
    end
  end
  if mode == active_theme then return end
  active_theme = mode
  vim.o.background = mode
  vim.cmd.colorscheme('default')

  local p = palettes[mode]
  local groups = {
    Normal = { fg = p.fg, bg = p.bg },
    NormalFloat = { fg = p.fg, bg = p.panel },
    Pmenu = { fg = p.fg, bg = p.panel },
    PmenuSel = { fg = p.fg, bg = p.selection },
    StatusLine = { fg = p.fg, bg = p.panel },
    Visual = { bg = p.selection },
    Search = { fg = p.fg, bg = p.search },
    LineNr = { fg = p.muted },
    Comment = { fg = p.muted, italic = true },
    Statement = { fg = p.keyword },
    Conditional = { fg = p.control },
    Repeat = { fg = p.control },
    String = { fg = p.str },
    Function = { fg = p.func },
    Type = { fg = p.type },
    Number = { fg = p.number },
    Identifier = { fg = p.id },
    ['@type.builtin'] = { link = 'Type' },
  }
  for group, attrs in pairs(groups) do vim.api.nvim_set_hl(0, group, attrs) end
end

sync_system_theme()
vim.api.nvim_create_autocmd({ 'FocusGained', 'VimResume' }, {
  group = vim.api.nvim_create_augroup('SystemTheme', { clear = true }),
  callback = sync_system_theme,
})

-- Русская ЙЦУКЕН для команд, без перевода текста во вставке и поиске.
vim.o.langmap = table.concat({
  [=[йцукенгшщзхъ;qwertyuiop[]]=],
  [=[фывапролджэ;asdfghjkl\;']=],
  [=[ячсмитьбю;zxcvbnm\,.]=],
  [=[ЙЦУКЕНГШЩЗХЪ;QWERTYUIOP{}]=],
  [=[ФЫВАПРОЛДЖЭ;ASDFGHJKL:\"]=],
  [=[ЯЧСМИТЬБЮ;ZXCVBNM<>]=],
  'ё`,Ё~',
}, ',')
vim.o.langremap = false

-- langmap переводит команды, но не подбирает пользовательские привязки.
local function bilingual_map(mode, latin, cyrillic, rhs, opts)
  vim.keymap.set(mode, latin, rhs, opts)
  vim.keymap.set(mode, cyrillic, rhs, opts)
end

bilingual_map('i', 'jj', 'оо', '<Esc>')
vim.keymap.set('n', 'Л', 'i<CR><Esc>')
bilingual_map('n', '<leader>d', '<leader>в', 'dd', { desc = 'Удалить строку' })
vim.keymap.set('n', '<C-n>', '<cmd>nohlsearch<CR>', { desc = 'Снять подсветку поиска' })

if #vim.fn.globpath(vim.o.packpath, 'pack/*/opt/nvim-treesitter', false, true) > 0 then
  vim.cmd.packadd('nvim-treesitter')
  require('nvim-treesitter.configs').setup({
    highlight = { enable = true, disable = function(lang) return lang ~= 'python' end },
  })
end

local function project_root(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  return vim.fs.root(buf, { 'pyrightconfig.json', 'pyproject.toml', 'uv.lock', 'setup.py', 'setup.cfg' })
    or vim.fs.root(buf, '.git')
    or (name ~= '' and vim.fs.dirname(name))
    or vim.fn.getcwd()
end

if vim.fn.executable('rg') == 1 then
  function _G.FindProjectFile(query)
    local root = project_root(0)
    if query:sub(1, 1) == '/' then
      if vim.fn.filereadable(query) == 1 then return { query } end
      query = vim.fs.relpath(root, query) or query
    end
    local result = vim.system({ 'rg', '--files' }, { cwd = root, text = true }):wait()
    local files = vim.split(result.stdout or '', '\n', { trimempty = true })
    if query ~= '' then files = vim.fn.matchfuzzy(files, query) end
    return vim.tbl_map(function(file) return vim.fs.joinpath(root, file) end, files)
  end

  vim.o.findfunc = 'v:lua.FindProjectFile'
  bilingual_map('n', '<leader>f', '<leader>а', ':find ', { desc = 'Найти файл проекта' })
  bilingual_map('n', '<leader>/', '<leader>.', function()
    local root = project_root(0)
    vim.ui.input({ prompt = 'Текст в проекте: ' }, function(query)
      if not query or query == '' then return end
      vim.system({ 'rg', '--vimgrep', '--smart-case', '--fixed-strings', '--', query, root },
        { text = true }, vim.schedule_wrap(function(result)
          if result.code ~= 0 then
            vim.notify(result.code == 1 and 'Совпадений нет' or result.stderr)
            return
          end
          vim.fn.setqflist({}, ' ', {
            title = 'rg: ' .. query,
            lines = vim.split(result.stdout, '\n', { trimempty = true }),
            efm = '%f:%l:%c:%m',
          })
          vim.cmd.copen()
        end))
    end)
  end, { desc = 'Найти текст в проекте' })
end

vim.api.nvim_create_user_command('RuffFormat', function()
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  if vim.bo[buf].filetype ~= 'python' or file == '' then
    vim.notify('RuffFormat работает в именованном Python-буфере', vim.log.levels.WARN)
    return
  end
  if vim.fn.executable('ruff') ~= 1 then
    vim.notify('ruff не найден в PATH', vim.log.levels.ERROR)
    return
  end
  local input = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n'
  local result = vim.system({ 'ruff', 'format', '--stdin-filename', file, '-' },
    { cwd = project_root(buf), stdin = input, text = true }):wait()
  if result.code ~= 0 then
    vim.notify(result.stderr, vim.log.levels.ERROR)
  elseif result.stdout ~= input then
    local view = vim.fn.winsaveview()
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split((result.stdout:gsub('\n$', '')), '\n'))
    vim.fn.winrestview(view)
  end
end, { desc = 'Отформатировать Python-буфер без записи файла' })

if vim.fn.executable('basedpyright-langserver') == 1 then
  vim.diagnostic.config({ severity_sort = true, virtual_text = false })
  vim.lsp.config('basedpyright', {
    cmd = { 'basedpyright-langserver', '--stdio' },
    filetypes = { 'python' },
    root_dir = function(buf, on_dir) on_dir(project_root(buf)) end,
    settings = { basedpyright = { analysis = { typeCheckingMode = 'basic', diagnosticMode = 'openFilesOnly' } } },
    before_init = function(_, config)
      local python = vim.fs.joinpath(config.root_dir, '.venv', 'bin', 'python')
      if vim.fn.executable(python) == 1 then
        config.settings.python = { pythonPath = python }
      end
    end,
    on_attach = function(client, buf)
      local function map(latin, cyrillic, action, desc)
        bilingual_map('n', latin, cyrillic, action, { buffer = buf, desc = desc })
      end
      map('gd', 'пв', vim.lsp.buf.definition, 'Перейти к определению')
      map('grr', 'пкк', vim.lsp.buf.references, 'Найти использования')
      map('<leader>k', '<leader>л', vim.lsp.buf.hover, 'Показать справку о символе')
      map('<leader>e', '<leader>у', vim.diagnostic.open_float, 'Показать диагностику строки')
      vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
      vim.keymap.set('i', '<C-Space>', vim.lsp.completion.get, { buffer = buf, desc = 'Дополнить код' })
    end,
  })
  vim.lsp.enable('basedpyright')
end
