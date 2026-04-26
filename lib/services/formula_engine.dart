import '../models/sheet_data.dart';

class FormulaEngine {
  static String compute(String raw, Map<String, CellData> cells) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    if (!value.startsWith('=')) return value;
    final formula = value.substring(1).trim();
    try {
      final result = _eval(formula, cells, <String>{});
      return _formatNumber(result);
    } catch (_) {
      return '#FORMULA';
    }
  }

  static dynamic _eval(
    String expr,
    Map<String, CellData> cells,
    Set<String> visiting,
  ) {
    final fn = RegExp(r'^([A-Z]+)\((.*)\)$').firstMatch(expr.trim());
    if (fn != null) {
      final name = fn.group(1)!;
      final args = fn.group(2)!;
      switch (name) {
        case 'SUM':
          return _sum(_resolveRangeOrArgs(args, cells, visiting));
        case 'AVERAGE':
          final list = _resolveRangeOrArgs(args, cells, visiting);
          if (list.isEmpty) return 0;
          return _sum(list) / list.length;
        case 'COUNT':
          return _resolveRangeOrArgs(args, cells, visiting)
              .where((v) => v != null && v.toString().isNotEmpty)
              .length;
        case 'MAX':
          final values = _resolveRangeOrArgs(args, cells, visiting)
              .map(_asNum)
              .where((v) => v != null)
              .cast<num>()
              .toList();
          if (values.isEmpty) return 0;
          return values.reduce((a, b) => a > b ? a : b);
        case 'MIN':
          final values = _resolveRangeOrArgs(args, cells, visiting)
              .map(_asNum)
              .where((v) => v != null)
              .cast<num>()
              .toList();
          if (values.isEmpty) return 0;
          return values.reduce((a, b) => a < b ? a : b);
        case 'IF':
          final parts = _splitTopLevelCommas(args);
          if (parts.length < 2) return '';
          final cond = _eval(parts[0], cells, visiting);
          final truthy = (cond is num && cond != 0) || cond == true;
          if (truthy) {
            return _eval(parts[1], cells, visiting);
          } else if (parts.length >= 3) {
            return _eval(parts[2], cells, visiting);
          }
          return '';
      }
    }

    // String literal
    if (expr.startsWith('"') && expr.endsWith('"') && expr.length >= 2) {
      return expr.substring(1, expr.length - 1);
    }

    // Concatenation with &
    if (_containsTopLevel(expr, '&')) {
      final parts = _splitTopLevel(expr, '&');
      final buf = StringBuffer();
      for (final p in parts) {
        final v = _eval(p.trim(), cells, visiting);
        buf.write(v?.toString() ?? '');
      }
      return buf.toString();
    }

    // Comparison
    for (final op in ['<=', '>=', '<>', '=', '<', '>']) {
      if (_containsTopLevel(expr, op)) {
        final parts = _splitTopLevel(expr, op);
        if (parts.length == 2) {
          final l = _eval(parts[0].trim(), cells, visiting);
          final r = _eval(parts[1].trim(), cells, visiting);
          return _compare(l, r, op);
        }
      }
    }

    // Arithmetic
    return _arith(expr, cells, visiting);
  }

  static dynamic _arith(
    String expr,
    Map<String, CellData> cells,
    Set<String> visiting,
  ) {
    expr = expr.replaceAll(' ', '');
    if (expr.isEmpty) return 0;

    // Try parse as number
    final asNum = num.tryParse(expr);
    if (asNum != null) return asNum;

    // Handle parentheses
    if (expr.startsWith('(') && _matchesClose(expr, 0) == expr.length - 1) {
      return _arith(expr.substring(1, expr.length - 1), cells, visiting);
    }

    // + and - (lowest precedence)
    var idx = _findTopLevelOp(expr, ['+', '-']);
    if (idx > 0) {
      final left = _arith(expr.substring(0, idx), cells, visiting);
      final right = _arith(expr.substring(idx + 1), cells, visiting);
      final l = _asNum(left) ?? 0;
      final r = _asNum(right) ?? 0;
      return expr[idx] == '+' ? l + r : l - r;
    }

    // * and /
    idx = _findTopLevelOp(expr, ['*', '/']);
    if (idx > 0) {
      final left = _arith(expr.substring(0, idx), cells, visiting);
      final right = _arith(expr.substring(idx + 1), cells, visiting);
      final l = _asNum(left) ?? 0;
      final r = _asNum(right) ?? 0;
      if (expr[idx] == '/' && r == 0) return '#DIV/0';
      return expr[idx] == '*' ? l * r : l / r;
    }

    // Cell reference
    if (RegExp(r'^[A-Z]+\d+$').hasMatch(expr)) {
      final addr = CellAddress.parse(expr);
      if (addr == null) return 0;
      if (visiting.contains(addr.key)) return 0;
      visiting = {...visiting, addr.key};
      final cell = cells[addr.key];
      if (cell == null) return 0;
      final raw = cell.rawValue.trim();
      if (raw.startsWith('=')) {
        return _eval(raw.substring(1), cells, visiting);
      }
      return num.tryParse(raw) ?? raw;
    }

    // String literal
    if (expr.startsWith('"') && expr.endsWith('"')) {
      return expr.substring(1, expr.length - 1);
    }

    return 0;
  }

  static int _findTopLevelOp(String expr, List<String> ops) {
    var depth = 0;
    var inString = false;
    for (var i = expr.length - 1; i >= 0; i--) {
      final ch = expr[i];
      if (ch == '"') inString = !inString;
      if (inString) continue;
      if (ch == ')') depth++;
      if (ch == '(') depth--;
      if (depth != 0) continue;
      if (i == 0) continue;
      // Skip unary +/- (preceded by operator or start)
      if (ops.contains(ch)) {
        final prev = expr[i - 1];
        if (RegExp(r'[+\-*/(]').hasMatch(prev)) continue;
        return i;
      }
    }
    return -1;
  }

  static int _matchesClose(String expr, int openIdx) {
    var depth = 0;
    for (var i = openIdx; i < expr.length; i++) {
      if (expr[i] == '(') depth++;
      if (expr[i] == ')') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static bool _containsTopLevel(String expr, String op) {
    var depth = 0;
    var inString = false;
    var i = 0;
    while (i < expr.length) {
      final ch = expr[i];
      if (ch == '"') inString = !inString;
      if (!inString) {
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (depth == 0 &&
            i + op.length <= expr.length &&
            expr.substring(i, i + op.length) == op) {
          return true;
        }
      }
      i++;
    }
    return false;
  }

  static List<String> _splitTopLevel(String expr, String op) {
    final parts = <String>[];
    var depth = 0;
    var inString = false;
    var start = 0;
    var i = 0;
    while (i < expr.length) {
      final ch = expr[i];
      if (ch == '"') inString = !inString;
      if (!inString) {
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (depth == 0 &&
            i + op.length <= expr.length &&
            expr.substring(i, i + op.length) == op) {
          parts.add(expr.substring(start, i));
          start = i + op.length;
          i = start;
          continue;
        }
      }
      i++;
    }
    parts.add(expr.substring(start));
    return parts;
  }

  static List<String> _splitTopLevelCommas(String args) {
    return _splitTopLevel(args, ',');
  }

  static List<dynamic> _resolveRangeOrArgs(
    String args,
    Map<String, CellData> cells,
    Set<String> visiting,
  ) {
    final parts = _splitTopLevelCommas(args);
    final results = <dynamic>[];
    for (final p in parts) {
      final s = p.trim();
      // Range like A1:A5
      final rangeMatch = RegExp(r'^([A-Z]+\d+):([A-Z]+\d+)$').firstMatch(s);
      if (rangeMatch != null) {
        final start = CellAddress.parse(rangeMatch.group(1)!);
        final end = CellAddress.parse(rangeMatch.group(2)!);
        if (start == null || end == null) continue;
        final r1 = start.row < end.row ? start.row : end.row;
        final r2 = start.row > end.row ? start.row : end.row;
        final c1 = start.col < end.col ? start.col : end.col;
        final c2 = start.col > end.col ? start.col : end.col;
        for (var r = r1; r <= r2; r++) {
          for (var c = c1; c <= c2; c++) {
            final addr = CellAddress(r, c);
            final cell = cells[addr.key];
            if (cell == null) continue;
            final raw = cell.rawValue.trim();
            if (raw.startsWith('=')) {
              try {
                results.add(_eval(raw.substring(1), cells, visiting));
              } catch (_) {}
            } else {
              results.add(num.tryParse(raw) ?? raw);
            }
          }
        }
      } else {
        results.add(_eval(s, cells, visiting));
      }
    }
    return results;
  }

  static num _sum(List<dynamic> list) {
    num total = 0;
    for (final v in list) {
      final n = _asNum(v);
      if (n != null) total += n;
    }
    return total;
  }

  static num? _asNum(dynamic v) {
    if (v is num) return v;
    if (v is String) return num.tryParse(v);
    return null;
  }

  static bool _compare(dynamic l, dynamic r, String op) {
    final ln = _asNum(l);
    final rn = _asNum(r);
    if (ln != null && rn != null) {
      switch (op) {
        case '<':
          return ln < rn;
        case '>':
          return ln > rn;
        case '<=':
          return ln <= rn;
        case '>=':
          return ln >= rn;
        case '=':
          return ln == rn;
        case '<>':
          return ln != rn;
      }
    }
    final ls = l?.toString() ?? '';
    final rs = r?.toString() ?? '';
    switch (op) {
      case '=':
        return ls == rs;
      case '<>':
        return ls != rs;
    }
    return false;
  }

  static String _formatNumber(dynamic value) {
    if (value == null) return '';
    if (value is num) {
      if (value == value.toInt()) return value.toInt().toString();
      return value.toStringAsFixed(2);
    }
    if (value is bool) return value ? 'TRUE' : 'FALSE';
    return value.toString();
  }

  static String formatDisplay(String raw, String numberFormat,
      Map<String, CellData> cells) {
    final computed = compute(raw, cells);
    if (computed.isEmpty) return '';
    if (computed.startsWith('#')) return computed;
    final asNum = num.tryParse(computed);
    if (asNum == null) return computed;
    switch (numberFormat) {
      case 'number':
        return _withCommas(asNum.toStringAsFixed(2));
      case 'currency':
        return '₹${_withCommas(asNum.toStringAsFixed(2))}';
      case 'percent':
        return '${(asNum * 100).toStringAsFixed(0)}%';
      case 'date':
        return computed;
      case 'text':
        return computed;
      default:
        return computed;
    }
  }

  static String _withCommas(String numStr) {
    final parts = numStr.split('.');
    final intPart = parts[0];
    final decimal = parts.length > 1 ? '.${parts[1]}' : '';
    final reg = RegExp(r'\B(?=(\d{3})+(?!\d))');
    return intPart.replaceAllMapped(reg, (m) => ',') + decimal;
  }
}
