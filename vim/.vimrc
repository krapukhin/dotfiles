" Комментарии в Vimscript начинаются с символа `"`.

" Если вы откроете этот файл в Vim, он будет подсвечен синтаксисом.

" Vim основан на Vi. Установка `nocompatible` отключает режим совместимости с Vi
" и включает полезные возможности Vim. Эта опция не обязательна для файла
" '~/.vimrc', потому что Vim автоматически переходит в режим nocompatible, если
" этот файл найден. Но мы включаем ее здесь на случай, если этот конфиг будет
" загружен как-то иначе (например, сохранён как `foo` и затем открыт через
" `vim -u foo`).
set nocompatible

" Включить подсветку синтаксиса.
syntax on

" Отключить стандартное стартовое сообщение Vim.
set shortmess+=I

" Показывать номера строк.
set number

" Включить относительную нумерацию строк. Это значит, что текущая строка
" показывает свой настоящий номер, а все остальные — относительный номер
" относительно текущей. Это удобно для навигации с помощью {count}k или {count}j.
set relativenumber

" Всегда показывать статусную строку внизу, даже если открыт всего один
" буфер/окно.
set laststatus=2

" По умолчанию клавиша backspace работает неочевидно. Например,
" нельзя удалять символы перед точкой вставки, заданной через 'i'.
" Этот параметр делает backspace более логичной — можно удалять что угодно.
set backspace=indent,eol,start

" По умолчанию, Vim не позволяет скрыть буфер с несохранёнными изменениями.
" Это предотвращает случайное потерю изменений при выходе (например, через :qa!).
" Мы считаем удобным разрешить скрытые буферы. Дополнительно — см. :help hidden
set hidden

" Поиск становится нечувствительным к регистру, если все символы в поиске —
" строчные. Если есть заглавная буква — регистр учитывается. Это упрощает поиск.
set ignorecase
set smartcase

" Отображать результаты поиска при наборе, не дожидаясь Enter.
set incsearch

" Отключить ненужные/раздражающие стандартные бинды.
nmap Q <Nop> " В normal mode Q включает Ex-режим. Почти никогда не нужно.

" Отключить звуковой сигнал (bell), так как он раздражает.
set noerrorbells visualbell t_vb=

" Включить поддержку мыши. Лучше не привыкать к этому, но иногда бывает удобно.
set mouse+=a

" Использовать пробелы вместо табуляции
set expandtab
" Размер отступа — 4 пробела (или 2, если предпочитаете)
set shiftwidth=4
set tabstop=4
set softtabstop=4
" Умные отступы
set autoindent
set smartindent

" Сохранять историю изменений в файл, чтобы можно было откатить
" изменения даже после закрытия и повторного открытия файла
set undofile
set undodir=~/.vim/undodir
" Создать директорию, если её нет (выполнить в терминале: mkdir -p ~/.vim/undodir)
" Копировать в системный буфер обмена (чтобы вставлять в другие приложения)
" set clipboard=unnamedplus  " Linux
set clipboard=unnamed     " macOS (если unnamedplus не работает)

" Подсвечивать результаты поиска
set hlsearch
" Быстро убрать подсветку поиска (двойное нажатие на пробел)
nnoremap <silent> <Space><Space> :nohlsearch<CR>

" Подсвечивать текущую строку
set cursorline
" Показывать несколько строк вокруг курсора при скролле
set scrolloff=5
" Показывать колонку курсора (опционально, может мешать)
" set cursorcolumn

" Автоматически перечитывать файл, если он изменился извне
set autoread
" Проверять изменения при переключении буферов
au FocusGained,BufEnter * :silent! !

" Показывать автодополнение в командной строке
set wildmenu
set wildmode=longest:full,full
" Показывать частичные команды в статусной строке
set showcmd

" Переносить длинные строки по словам (не разрывать слова)
set wrap
set linebreak
" Не переносить слова посередине
set nolist  " list показывает все символы, включая пробелы

" Leader key — пробел (очень удобно)
let mapleader = " "

" Быстрое сохранение
nnoremap <leader>w :w<CR>
" Быстрый выход
nnoremap <leader>q :q<CR>
" Сохранить и выйти
nnoremap <leader>x :wq<CR>

" Переключение между буферами
nnoremap <leader>bn :bnext<CR>
nnoremap <leader>bp :bprev<CR>
nnoremap <leader>bd :bdelete<CR>

" Перемещение между окнами (с русской раскладкой)
nnoremap <C-р> <C-w>h
nnoremap <C-о> <C-w>j
nnoremap <C-л> <C-w>k
nnoremap <C-д> <C-w>l

" Вставка без форматирования (полезно при копировании из других мест)
nnoremap <leader>p :set paste<CR>p:set nopaste<CR>

" Показывать совпадения при поиске в реальном времени
set showmatch
set matchtime=2

" Улучшенная работа с файлами
set encoding=utf-8
set fileencoding=utf-8
set fileencodings=utf-8

" Время ожидания для комбинаций клавиш (уменьшить для более быстрого отклика)
set timeoutlen=500

" Попытка отучить себя использовать стрелки для перемещения.
" Это не единственная вредная привычка — например, постоянно держать h/j/k/l
" вместо более эффективных команд — тоже вредно. Стрелки можно “отучить” через .vimrc, 
" другие привычки — сложнее.
" Делаем это в normal mode...
" nnoremap <Left>  :echoe "Используй h"<CR>
" nnoremap <Right> :echoe "Используй l"<CR>
" nnoremap <Up>    :echoe "Используй k"<CR>
" nnoremap <Down>  :echoe "Используй j"<CR>
" ...и в insert mode
" inoremap <Left>  <ESC>:echoe "Используй h"<CR>
" inoremap <Right> <ESC>:echoe "Используй l"<CR>
" inoremap <Up>    <ESC>:echoe "Используй k"<CR>
" inoremap <Down>  <ESC>:echoe "Используй j"<CR>

set keymap=russian-jcukenwin
set iminsert=0
set imsearch=0
highlight lCursor guifg=NONE guibg=Cyan

" Выход из режима вставки по jj или оо
inoremap jj <Esc>
inoremap оо <Esc>

" Русские клавиши в normal mode для навигации
nnoremap р h
nnoremap о j
nnoremap л k
nnoremap д l

" Русские клавиши для входа в режим вставки
nnoremap ш i
nnoremap Ш I
nnoremap щ o
nnoremap Щ O
nnoremap ф a
nnoremap Ф A

" Русские клавиши для редактирования
nnoremap в d
nnoremap н y
nnoremap з p
nnoremap З P
nnoremap г u
nnoremap ч x
nnoremap Ч X
nnoremap с c
nnoremap к r

" Русские клавиши для перемещения по словам
nnoremap ц w
nnoremap Ц W
nnoremap и b
nnoremap И B
nnoremap у e
nnoremap У E

" Русские клавиши для поиска
nnoremap а f
nnoremap А F
nnoremap ы s
nnoremap м v
nnoremap М V
nnoremap п g
nnoremap т n
nnoremap Т N
nnoremap ь m

" Русские клавиши в visual mode
vnoremap р h
vnoremap о j
vnoremap л k
vnoremap д l
vnoremap в d
vnoremap н y
vnoremap з p
vnoremap ч x
vnoremap с c
vnoremap ц w
vnoremap и b
vnoremap у e
vnoremap п g
vnoremap м v
vnoremap М V
