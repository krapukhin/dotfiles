from curses import window

from visidata import BaseSheet, vd


_RUSSIAN_KEYS = str.maketrans(
    "ёйцукенгшщзхъфывапролджэячсмитьбю"
    "ЁЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ",
    "`qwertyuiop[]asdfghjkl;'zxcvbnm,."
    '~QWERTYUIOP{}ASDFGHJKL:"ZXCVBNM<>',
)

def _read_sheet_command(scr: window, sheet: BaseSheet | None = None) -> str:
    key = _read_visidata_key(scr, sheet)
    # Поиск и редактирование читают ввод отдельно, без листа в аргументах.
    if sheet is not None and scr is vd.scrFull and len(key) == 1:
        return key.translate(_RUSSIAN_KEYS)
    return key


if vd.getkeystroke.__name__ != _read_sheet_command.__name__:
    _read_visidata_key = vd.getkeystroke
    vd.getkeystroke = _read_sheet_command
