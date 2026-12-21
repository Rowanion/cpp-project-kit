# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

"""Readable display of common Qt 6 types in gdb.

Shows text instead of internal pointers for QString, QByteArray, QStringView and
QLatin1StringView, elements for QList (QStringList, QVector), and values for QPoint(F),
QSize(F), QRect(F).

Load: source <repo>/kit/debugging/qt6_gdb.py
(.vscode/launch.json does this for the gdb configuration.)
"""

import gdb
import gdb.printing

MAX_CHARS = 1000


def _number(value):
    # Newer Qt wraps the int members of QPoint, QSize and QRect in a Representation type.
    if value.type.strip_typedefs().code == gdb.TYPE_CODE_STRUCT:
        value = value["m_i"]
    if value.type.strip_typedefs().code == gdb.TYPE_CODE_FLT:
        return "%g" % float(value)
    return str(int(value))


def _read(address, length, char_size):
    if length <= 0 or int(address) == 0:
        return b""
    try:
        return gdb.selected_inferior().read_memory(int(address), min(length, MAX_CHARS) * char_size).tobytes()
    except gdb.MemoryError:
        return b""


def _suffix(length):
    return "..." if length > MAX_CHARS else ""


class Utf16Printer:
    """QString (d.ptr, d.size) and QStringView (m_data, m_size)."""

    def __init__(self, val):
        if val.type.strip_typedefs().tag == "QString":
            self.ptr, self.size = val["d"]["ptr"], int(val["d"]["size"])
        else:
            self.ptr, self.size = val["m_data"], int(val["m_size"])

    def to_string(self):
        return _read(self.ptr, self.size, 2).decode("utf-16-le", "replace") + _suffix(self.size)

    def display_hint(self):
        return "string"


class Latin1Printer:
    """QLatin1StringView (m_data, m_size)."""

    def __init__(self, val):
        self.ptr, self.size = val["m_data"], int(val["m_size"])

    def to_string(self):
        return _read(self.ptr, self.size, 1).decode("latin-1") + _suffix(self.size)

    def display_hint(self):
        return "string"


class QByteArrayPrinter:
    def __init__(self, val):
        self.ptr, self.size = val["d"]["ptr"], int(val["d"]["size"])

    def to_string(self):
        data = _read(self.ptr, self.size, 1)
        return '"' + data.decode("latin-1").encode("unicode_escape").decode("ascii").replace('"', '\\"') \
            + _suffix(self.size) + '"'


class QListPrinter:
    def __init__(self, val):
        self.ptr, self.size = val["d"]["ptr"], max(0, int(val["d"]["size"]))

    def to_string(self):
        return "size=%d" % self.size

    def children(self):
        for index in range(min(self.size, MAX_CHARS)):
            yield "[%d]" % index, (self.ptr + index).dereference()

    def display_hint(self):
        return "array"


class QPointPrinter:
    def __init__(self, val):
        self.val = val

    def to_string(self):
        return "(%s, %s)" % (_number(self.val["xp"]), _number(self.val["yp"]))


class QSizePrinter:
    def __init__(self, val):
        self.val = val

    def to_string(self):
        return "%s x %s" % (_number(self.val["wd"]), _number(self.val["ht"]))


class QRectPrinter:
    def __init__(self, val):
        self.val = val

    def to_string(self):
        x1, y1, x2, y2 = (int(_number(self.val[name])) for name in ("x1", "y1", "x2", "y2"))
        return "(%d, %d) %d x %d" % (x1, y1, x2 - x1 + 1, y2 - y1 + 1)


class QRectFPrinter:
    def __init__(self, val):
        self.val = val

    def to_string(self):
        get = lambda name: _number(self.val[name])
        return "(%s, %s) %s x %s" % (get("xp"), get("yp"), get("w"), get("h"))


def _build_printer():
    printer = gdb.printing.RegexpCollectionPrettyPrinter("qt6")
    printer.add_printer("QString", "^QString$", Utf16Printer)
    printer.add_printer("QStringView", "^QStringView$", Utf16Printer)
    printer.add_printer("QLatin1StringView", "^QLatin1String(View)?$", Latin1Printer)
    printer.add_printer("QByteArray", "^QByteArray$", QByteArrayPrinter)
    printer.add_printer("QList", "^QList<.*>$", QListPrinter)
    printer.add_printer("QPoint", "^QPointF?$", QPointPrinter)
    printer.add_printer("QSize", "^QSizeF?$", QSizePrinter)
    printer.add_printer("QRect", "^QRect$", QRectPrinter)
    printer.add_printer("QRectF", "^QRectF$", QRectFPrinter)
    return printer


gdb.printing.register_pretty_printer(gdb.current_objfile(), _build_printer(), replace=True)
