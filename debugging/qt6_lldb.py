# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

"""Readable display of common Qt 6 types in lldb (and CodeLLDB in VSCode).

Shows text instead of internal pointers for QString, QByteArray, QStringView and
QLatin1StringView, elements for QList (QStringList, QVector), and values for QPoint(F),
QSize(F), QRect(F).

Load: command script import <repo>/kit/debugging/qt6_lldb.py
(.vscode/launch.json does this for the lldb configuration.)
"""

import lldb

MAX_CHARS = 1000


def _number(value):
    # Newer Qt wraps the int members of QPoint, QSize and QRect in a Representation type.
    inner = value.GetChildMemberWithName("m_i")
    value = inner if inner.IsValid() else value
    if value.GetType().GetBasicType() in (lldb.eBasicTypeFloat, lldb.eBasicTypeDouble):
        return "%g" % float(value.GetValue())
    return str(value.GetValueAsSigned())


def _read(valobj, address, length, char_size):
    if length <= 0 or address == 0:
        return b""
    error = lldb.SBError()
    data = valobj.GetProcess().ReadMemory(address, min(length, MAX_CHARS) * char_size, error)
    return data if error.Success() else b""


def _quote(text, length):
    suffix = "..." if length > MAX_CHARS else ""
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + suffix + '"'


def _utf16(valobj, ptr_name, size_name, holder=None):
    holder = holder if holder is not None else valobj
    length = holder.GetChildMemberWithName(size_name).GetValueAsSigned()
    address = holder.GetChildMemberWithName(ptr_name).GetValueAsUnsigned()
    return _quote(_read(valobj, address, length, 2).decode("utf-16-le", "replace"), length)


def qstring_summary(valobj, internal_dict):
    return _utf16(valobj, "ptr", "size", valobj.GetChildMemberWithName("d"))


def qstringview_summary(valobj, internal_dict):
    return _utf16(valobj, "m_data", "m_size")


def qbytearray_summary(valobj, internal_dict):
    d = valobj.GetChildMemberWithName("d")
    length = d.GetChildMemberWithName("size").GetValueAsSigned()
    data = _read(valobj, d.GetChildMemberWithName("ptr").GetValueAsUnsigned(), length, 1)
    # unicode_escape already escapes backslashes and control characters; only quotes remain.
    text = data.decode("latin-1").encode("unicode_escape").decode("ascii").replace('"', '\\"')
    return '"' + text + ("..." if length > MAX_CHARS else "") + '"'


def qlatin1stringview_summary(valobj, internal_dict):
    length = valobj.GetChildMemberWithName("m_size").GetValueAsSigned()
    data = _read(valobj, valobj.GetChildMemberWithName("m_data").GetValueAsUnsigned(), length, 1)
    return _quote(data.decode("latin-1"), length)


def qpoint_summary(valobj, internal_dict):
    return "(%s, %s)" % (_number(valobj.GetChildMemberWithName("xp")),
                         _number(valobj.GetChildMemberWithName("yp")))


def qsize_summary(valobj, internal_dict):
    return "%s x %s" % (_number(valobj.GetChildMemberWithName("wd")),
                        _number(valobj.GetChildMemberWithName("ht")))


def qrect_summary(valobj, internal_dict):
    def member(name):
        child = valobj.GetChildMemberWithName(name)
        inner = child.GetChildMemberWithName("m_i")
        return (inner if inner.IsValid() else child).GetValueAsSigned()
    x1, y1, x2, y2 = member("x1"), member("y1"), member("x2"), member("y2")
    return "(%d, %d) %d x %d" % (x1, y1, x2 - x1 + 1, y2 - y1 + 1)


def qrectf_summary(valobj, internal_dict):
    get = lambda name: _number(valobj.GetChildMemberWithName(name))
    return "(%s, %s) %s x %s" % (get("xp"), get("yp"), get("w"), get("h"))


def qlist_summary(valobj, internal_dict):
    return "size=%d" % valobj.GetNonSyntheticValue().GetChildMemberWithName("d") \
        .GetChildMemberWithName("size").GetValueAsSigned()


class QListProvider:
    """Shows the elements of a QList as [0], [1], ..."""

    def __init__(self, valobj, internal_dict):
        self.valobj = valobj
        self.update()

    def update(self):
        d = self.valobj.GetChildMemberWithName("d")
        self.size = max(0, d.GetChildMemberWithName("size").GetValueAsSigned())
        self.ptr = d.GetChildMemberWithName("ptr")
        self.element_type = self.ptr.GetType().GetPointeeType()
        return False

    def num_children(self):
        return min(self.size, MAX_CHARS)

    def get_child_index(self, name):
        try:
            return int(name.lstrip("[").rstrip("]"))
        except ValueError:
            return -1

    def get_child_at_index(self, index):
        if index < 0 or index >= self.num_children():
            return None
        address = self.ptr.GetValueAsUnsigned() + index * self.element_type.GetByteSize()
        return self.valobj.CreateValueFromAddress("[%d]" % index, address, self.element_type)

    def has_children(self):
        return True


def __lldb_init_module(debugger, internal_dict):
    module = __name__
    summaries = {
        "QString": "qstring_summary",
        "QByteArray": "qbytearray_summary",
        "QStringView": "qstringview_summary",
        "QLatin1StringView": "qlatin1stringview_summary",
        "QLatin1String": "qlatin1stringview_summary",
        "QPoint": "qpoint_summary",
        "QPointF": "qpoint_summary",
        "QSize": "qsize_summary",
        "QSizeF": "qsize_summary",
        "QRect": "qrect_summary",
        "QRectF": "qrectf_summary",
    }
    for type_name, function in summaries.items():
        debugger.HandleCommand('type summary add -w qt6 -F %s.%s "%s"' % (module, function, type_name))
    debugger.HandleCommand('type synthetic add -w qt6 -x "^QList<.+>$" -l %s.QListProvider' % module)
    debugger.HandleCommand('type summary add -w qt6 -e -x "^QList<.+>$" -F %s.qlist_summary' % module)
    debugger.HandleCommand("type category enable qt6")
