local dir = vim.fn.stdpath('state') .. '/habits'
local path = dir .. '/sessions-v1.jsonl'
local window_ms = 750
local patterns = {
  vertical = {
    min = 6, title = 'Построчное движение (j/k)',
    tip = 'Листай по полэкрана через Ctrl+d / Ctrl+u. Если знаешь расстояние, используй 8j или 8k.',
  },
  horizontal = {
    min = 6, title = 'Движение по символам (h/l)',
    tip = 'Прыгай по словам через w / b. Если видишь нужный символ, попробуй f{символ} или F{символ}.',
  },
  edge = {
    min = 3, title = 'Повторные переходы к краю строки (0/^/$)',
    tip = 'Одного нажатия достаточно. Если цель – дописать текст у края, попробуй I или A.',
  },
}
local keys = {
  j = 'j', ['о'] = 'j', k = 'k', ['л'] = 'k',
  h = 'h', ['р'] = 'h', l = 'l', ['д'] = 'l',
  ['0'] = '0', ['^'] = '^', ['$'] = '$',
}
local groups = { j = 'vertical', k = 'vertical', h = 'horizontal', l = 'horizontal',
  ['0'] = 'edge', ['^'] = 'edge', ['$'] = 'edge' }

local days, run = {}, nil

local function finish_run()
  if not run then return end
  local group = groups[run.key]
  if run.length >= patterns[group].min then
    local day = days[run.day]
    local stats = day[group] or { runs = 0, longest = 0 }
    stats.runs = stats.runs + 1
    stats.longest = math.max(stats.longest, run.length)
    day[group] = stats
  end
  run = nil
end

local function record_key(_, typed)
  local key = keys[typed]
  if not key or vim.fn.mode(1) ~= 'n' or vim.v.count > 0 then
    finish_run()
    return
  end

  local day = os.date('%Y-%m-%d')
  local now = vim.uv.hrtime() / 1e6
  if run and (run.key ~= key or run.day ~= day or now - run.last > window_ms) then
    finish_run()
  end
  days[day] = days[day] or {}
  run = run or { key = key, day = day, length = 0 }
  run.last = now
  run.length = run.length + 1
end

local function save_session()
  finish_run()
  if next(days) == nil then return end
  vim.fn.mkdir(dir, 'p', 448)
  local fd, err = vim.uv.fs_open(path, 'a', 384)
  if not fd then
    vim.notify('VimHabits: не удалось открыть журнал: ' .. err, vim.log.levels.WARN)
    return
  end
  local line = vim.json.encode(days) .. '\n'
  local written = vim.uv.fs_write(fd, line, -1)
  vim.uv.fs_close(fd)
  if written ~= #line then vim.notify('VimHabits: запись не сохранилась целиком', vim.log.levels.WARN) end
end

local function show_report()
  finish_run()
  local today = os.date('*t')
  today.day = today.day - 6
  today.hour = 12
  local since = os.date('%Y-%m-%d', os.time(today))
  local until_day = os.date('%Y-%m-%d')
  local totals, sessions = {}, 0

  local function add_session(session)
    local seen = false
    for day, entries in pairs(session) do
      if type(day) == 'string' and day >= since and day <= until_day and type(entries) == 'table' then
        seen = true
        for name, stats in pairs(entries) do
          if patterns[name] and type(stats) == 'table'
              and type(stats.runs) == 'number' and type(stats.longest) == 'number' then
            local total = totals[name] or { runs = 0, longest = 0 }
            total.runs = total.runs + stats.runs
            total.longest = math.max(total.longest, stats.longest)
            totals[name] = total
          end
        end
      end
    end
    if seen then sessions = sessions + 1 end
  end

  if vim.fn.filereadable(path) == 1 then
    for _, line in ipairs(vim.fn.readfile(path)) do
      local ok, session = pcall(vim.json.decode, line)
      if ok and type(session) == 'table' then add_session(session) end
    end
  end
  add_session(days)

  local lines = { ('VimHabits: %s – %s. Сессий с наблюдениями: %d.'):format(since, until_day, sessions) }
  local ranked = vim.tbl_keys(totals)
  table.sort(ranked, function(a, b)
    if totals[a].runs == totals[b].runs then return a < b end
    return totals[a].runs > totals[b].runs
  end)
  for _, name in ipairs(ranked) do
    local pattern, stats = patterns[name], totals[name]
    lines[#lines + 1] = ('%s: %d серий, максимум %d подряд. %s')
      :format(pattern.title, stats.runs, stats.longest, pattern.tip)
  end
  if #ranked == 0 then lines[#lines + 1] = 'Длинных серий пока нет.' end
  vim.api.nvim_echo({ { table.concat(lines, '\n') } }, false, {})
end

vim.api.nvim_create_user_command('VimHabits', show_report, { desc = 'Привычки навигации за семь дней' })
if vim.env.NVIM_HABITS ~= '0' then
  vim.on_key(record_key, vim.api.nvim_create_namespace('NavigationHabits'))
  local group = vim.api.nvim_create_augroup('NavigationHabits', { clear = true })
  vim.api.nvim_create_autocmd({ 'BufLeave', 'WinLeave', 'FocusLost' }, { group = group, callback = finish_run })
  vim.api.nvim_create_autocmd('VimLeavePre', { group = group, callback = save_session })
end
