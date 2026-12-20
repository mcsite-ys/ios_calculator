import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:ios_calculator/button_value.dart';
import 'package:ios_calculator/sync/sync_config.dart';
import 'package:ios_calculator/sync/web_socket_sync_client.dart';
import 'package:ios_calculator/ui_icons.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _HistoryItem {
  _HistoryItem(this.expression, this.result);
  final String expression;
  final String result;
}

class _Currency {
  const _Currency(this.code, this.name, this.perCny);
  final String code;
  final String name;
  final double perCny;
}

const _currencies = <_Currency>[
  _Currency('CNY', '人民币', 1),
  _Currency('EUR', '欧元', 0.1398),
  _Currency('USD', '美元', 0.1410),
  _Currency('GBP', '英镑', 0.1055),
  _Currency('JPY', '日元', 21.35),
  _Currency('HKD', '港币', 1.096),
  _Currency('KRW', '韩元', 197.2),
  _Currency('AUD', '澳大利亚元', 0.216),
  _Currency('CAD', '加拿大元', 0.196),
  _Currency('SGD', '新加坡元', 0.183),
];

class _CalculatorScreenState extends State<CalculatorScreen> {
  static const _orange = Color(0xFFFF9100);
  static const _functionGray = Color(0xFF5D5D5D);
  static const _digitGray = Color(0xFF333333);
  static const _topCircle = Color(0xFF131313);

  String _mode = '基础';
  bool _conversion = false;
  bool _menuOpen = false;

  final List<_HistoryItem> _history = [];

  /// Expression entered so far, using display symbols.
  String _expression = '';
  /// Number currently shown / being edited.
  String _entry = '0';
  bool _startNewEntry = true;
  bool _afterEquals = false;
  String? _activeOperator;
  double _memory = 0;
  bool _second = false;
  bool _radians = false;

  String _fromCurrency = 'CNY';
  String _toCurrency = 'EUR';
  bool _editingTop = true;

  WebSocketSyncClient? _syncClient;
  SyncStatus _syncStatus = SyncStatus.connecting;
  SyncStatus get syncStatus => _syncStatus;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final name in const [
      'clock',
      'calculator',
      'backspace',
      'menu_basic',
      'menu_scientific',
      'menu_notes',
      'menu_convert',
      'check',
      'swap',
      'unit_chevron',
      'plus_minus',
    ]) {
      precacheImage(AssetImage('assets/ui/$name.png'), context);
    }
  }

  @override
  void initState() {
    super.initState();
    _syncClient = WebSocketSyncClient(
      wsUrl: SyncConfig.wsUrl,
      apiToken: SyncConfig.apiToken,
      room: SyncConfig.room,
      onEvent: (status, value, version) {
        if (!mounted) return;
        if (value != null) {
          _applyRemoteValue(value);
        } else {
          setState(() => _syncStatus = status);
        }
      },
    )..start();
  }

  @override
  void dispose() {
    _syncClient?.stop();
    super.dispose();
  }

  void _applyRemoteValue(String value) {
    final cleaned = value.trim().replaceAll(',', '');
    if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(cleaned)) return;
    if (!mounted) return;
    setState(() {
      _entry = _trimNumber(cleaned);
      _expression = '';
      _activeOperator = null;
      _startNewEntry = true;
      _afterEquals = true;
      _syncStatus = SyncStatus.connected;
    });
  }

  // ---------------------------------------------------------------------------
  // Number formatting
  // ---------------------------------------------------------------------------

  String _trimNumber(String value) {
    if (value.contains('.') && !value.contains('e') && !value.contains('E')) {
      // keep as entered if it came from typing; remote values can drop .0
    }
    if (value.endsWith('.0')) return value.substring(0, value.length - 2);
    return value;
  }

  String _formatNumber(String raw) {
    if (raw.isEmpty) return '0';
    if (raw == '错误' || raw == 'Error') return raw;
    var s = raw;
    var sign = '';
    if (s.startsWith('-')) {
      sign = '-';
      s = s.substring(1);
    }
    if (s.contains('e') || s.contains('E')) {
      return '$sign${s.replaceAll('E', 'e')}';
    }
    final parts = s.split('.');
    var intPart = parts[0].isEmpty ? '0' : parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
      buf.write(intPart[i]);
    }
    var out = '$sign$buf';
    if (parts.length > 1) out += '.${parts[1]}';
    return out;
  }

  String _formatResult(double value) {
    if (value.isNaN || value.isInfinite) return '错误';
    if (value == 0) return '0';
    final abs = value.abs();
    if (abs >= 1e12 || abs < 1e-9) {
      var s = value.toStringAsExponential(8);
      s = s.replaceFirst(RegExp(r'\.?0+e'), 'e');
      return s.replaceAll('e+', 'e');
    }
    var s = value.toStringAsPrecision(12);
    if (s.contains('e')) return s;
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
    }
    if (s == '-0') s = '0';
    return s;
  }

  String _groupExpression(String expr) {
    return expr.replaceAllMapped(RegExp(r'\d+(\.\d+)?'), (m) => _formatNumber(m.group(0)!));
  }

  // ---------------------------------------------------------------------------
  // Expression evaluation
  // ---------------------------------------------------------------------------

  double? _evaluate(String input) {
    try {
      final parser = _Parser(_tokenize(input));
      final value = parser.parse();
      if (!parser.done) return null;
      return value;
    } catch (_) {
      return null;
    }
  }

  List<String> _tokenize(String input) {
    final tokens = <String>[];
    var i = 0;
    while (i < input.length) {
      final c = input[i];
      if (c == ' ') {
        i++;
        continue;
      }
      if (RegExp(r'[0-9.]').hasMatch(c)) {
        final start = i;
        while (i < input.length && RegExp(r'[0-9.]').hasMatch(input[i])) {
          i++;
        }
        if (i < input.length && (input[i] == 'e' || input[i] == 'E')) {
          i++;
          if (i < input.length && (input[i] == '+' || input[i] == '-')) i++;
          while (i < input.length && RegExp(r'[0-9]').hasMatch(input[i])) {
            i++;
          }
        }
        tokens.add(input.substring(start, i));
        continue;
      }
      tokens.add(c);
      i++;
    }
    // Insert implicit multiplication: number followed by '(', or ')' followed by number or '('.
    final out = <String>[];
    for (var k = 0; k < tokens.length; k++) {
      if (out.isNotEmpty) {
        final prev = out.last;
        final cur = tokens[k];
        final prevEndsValue = RegExp(r'^[0-9.]').hasMatch(prev) || prev == ')' || prev == 'π' || prev == 'e';
        final curStartsValue = RegExp(r'^[0-9.]').hasMatch(cur) || cur == '(' || cur == 'π' || cur == 'e';
        if (prevEndsValue && curStartsValue) out.add('×');
      }
      out.add(tokens[k]);
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // Input handling
  // ---------------------------------------------------------------------------

  bool get _hasInput =>
      _entry != '0' || _expression.isNotEmpty || _entry.startsWith('-');

  String get _clearLabel => _hasInput && !_afterEquals ? 'C' : (_entry != '0' ? 'C' : 'AC');

  void _inputDigit(String d) {
    if (_afterEquals) {
      _expression = '';
      _afterEquals = false;
    }
    if (_startNewEntry || _entry == '0') {
      _entry = d == '.' ? '0.' : d;
      _startNewEntry = false;
    } else {
      if (d == '.' && _entry.contains('.')) return;
      final digits = _entry.replaceAll(RegExp(r'[^0-9]'), '');
      if (d != '.' && digits.length >= 9 && !_entry.contains('e')) return;
      _entry += d;
    }
    _activeOperator = null;
  }

  void _inputOperator(String op) {
    _afterEquals = false;
    if (_expression.isNotEmpty && _startNewEntry && _endsWithOperator(_expression)) {
      _expression = _expression.substring(0, _expression.length - 1) + op;
    } else {
      if (_expression.endsWith('(')) {
        _expression += op;
      } else {
        _expression += _entry + op;
      }
      _startNewEntry = true;
    }
    _activeOperator = op;
  }

  bool _endsWithOperator(String s) {
    if (s.isEmpty) return false;
    return '÷×−+^√'.contains(s[s.length - 1]);
  }

  void _equals() {
    var expr = _expression;
    if (!_startNewEntry || expr.isEmpty || !_endsWithOperator(expr)) {
      if (!(expr.endsWith(')') && _startNewEntry)) {
        expr += _entry;
      }
    } else if (_endsWithOperator(expr)) {
      expr = expr.substring(0, expr.length - 1);
    }
    // close unmatched parentheses
    final opens = '('.allMatches(expr).length;
    final closes = ')'.allMatches(expr).length;
    if (opens > closes) expr += ')' * (opens - closes);

    if (expr.isEmpty) return;
    final value = _evaluate(expr);
    final result = value == null ? '错误' : _formatResult(value);
    if (_expression.isNotEmpty || expr != _entry) {
      _history.insert(0, _HistoryItem(_groupExpression(expr), _formatNumber(result)));
      if (_history.length > 100) _history.removeLast();
    }
    _entry = result;
    _expression = '';
    _startNewEntry = true;
    _afterEquals = true;
    _activeOperator = null;
  }

  void _clear() {
    if (_clearLabel == 'C' && (_entry != '0' || !_startNewEntry)) {
      _entry = '0';
      _startNewEntry = true;
      return;
    }
    _entry = '0';
    _expression = '';
    _startNewEntry = true;
    _afterEquals = false;
    _activeOperator = null;
  }

  void _backspace() {
    if (_startNewEntry && !_afterEquals && _expression.isNotEmpty) {
      return;
    }
    _afterEquals = false;
    if (_entry.length <= 1 || (_entry.length == 2 && _entry.startsWith('-'))) {
      _entry = '0';
      _startNewEntry = true;
    } else {
      _entry = _entry.substring(0, _entry.length - 1);
    }
  }

  void _toggleSign() {
    if (_entry == '0' || _entry == '错误') return;
    _entry = _entry.startsWith('-') ? _entry.substring(1) : '-$_entry';
  }

  void _percent() {
    final v = double.tryParse(_entry);
    if (v == null) return;
    _entry = _formatResult(v / 100);
    _startNewEntry = true;
  }

  void _setEntryResult(double value) {
    _entry = _formatResult(value);
    _startNewEntry = true;
  }

  double get _entryValue => double.tryParse(_entry) ?? 0;

  double _angle(double x) => _radians ? x : x * math.pi / 180;
  double _fromAngle(double x) => _radians ? x : x * 180 / math.pi;

  double _factorial(double x) {
    if (x < 0 || x != x.roundToDouble() || x > 170) return double.nan;
    var r = 1.0;
    for (var i = 2; i <= x; i++) {
      r *= i;
    }
    return r;
  }

  void _scientific(String key) {
    switch (key) {
      case '(':
        if (_afterEquals) {
          _expression = '';
          _afterEquals = false;
        }
        if (!_startNewEntry && _entry != '0') {
          _expression += '$_entry×(';
        } else {
          if (_expression.isNotEmpty &&
              (RegExp(r'[0-9)]$').hasMatch(_expression))) {
            _expression += '×';
          }
          _expression += '(';
        }
        _entry = '0';
        _startNewEntry = true;
        return;
      case ')':
        final opens = '('.allMatches(_expression).length;
        final closes = ')'.allMatches(_expression).length;
        if (opens > closes) {
          if (!_startNewEntry || _expression.endsWith('(') == false) {
            if (!_startNewEntry) _expression += _entry;
          }
          _expression += ')';
          _startNewEntry = true;
        }
        return;
      case 'mc':
        _memory = 0;
        return;
      case 'm+':
        _memory += _entryValue;
        _startNewEntry = true;
        return;
      case 'm-':
        _memory -= _entryValue;
        _startNewEntry = true;
        return;
      case 'mr':
        _entry = _formatResult(_memory);
        _startNewEntry = true;
        _afterEquals = false;
        return;
      case '2nd':
        _second = !_second;
        return;
      case 'Rad':
      case 'Deg':
        _radians = !_radians;
        return;
      case 'xʸ':
        _inputOperator('^');
        return;
      case 'ʸ√x':
        _inputOperator('√');
        return;
      case 'EE':
        if (!_entry.contains('e') && _entry != '错误') {
          if (_startNewEntry) _entry = '0';
          _entry += 'e';
          _startNewEntry = false;
        }
        return;
      case 'Rand':
        _entry = _formatResult(math.Random().nextDouble());
        _startNewEntry = true;
        return;
      case 'π':
        _entry = _formatResult(math.pi);
        _startNewEntry = true;
        _afterEquals = false;
        return;
      case 'e':
        _entry = _formatResult(math.e);
        _startNewEntry = true;
        _afterEquals = false;
        return;
    }

    final x = _entryValue;
    double r;
    switch (key) {
      case 'x²':
        r = x * x;
        break;
      case 'x³':
        r = x * x * x;
        break;
      case 'eˣ':
        r = math.exp(x);
        break;
      case '10ˣ':
        r = math.pow(10, x).toDouble();
        break;
      case '1/x':
        r = x == 0 ? double.nan : 1 / x;
        break;
      case '²√x':
        r = x < 0 ? double.nan : math.sqrt(x);
        break;
      case '³√x':
        r = x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();
        break;
      case 'ln':
        r = _second ? math.exp(x) : (x <= 0 ? double.nan : math.log(x));
        break;
      case 'log₁₀':
        r = _second ? math.pow(10, x).toDouble() : (x <= 0 ? double.nan : math.log(x) / math.ln10);
        break;
      case 'x!':
        r = _factorial(x);
        break;
      case 'sin':
        r = _second ? _fromAngle(math.asin(x)) : math.sin(_angle(x));
        break;
      case 'cos':
        r = _second ? _fromAngle(math.acos(x)) : math.cos(_angle(x));
        break;
      case 'tan':
        r = _second ? _fromAngle(math.atan(x)) : math.tan(_angle(x));
        break;
      case 'sinh':
        r = _second ? _asinh(x) : (math.exp(x) - math.exp(-x)) / 2;
        break;
      case 'cosh':
        r = _second ? _acosh(x) : (math.exp(x) + math.exp(-x)) / 2;
        break;
      case 'tanh':
        if (_second) {
          r = x.abs() >= 1 ? double.nan : 0.5 * math.log((1 + x) / (1 - x));
        } else {
          final ep = math.exp(x);
          final en = math.exp(-x);
          r = (ep - en) / (ep + en);
        }
        break;
      default:
        return;
    }
    // Clean floating point noise such as sin(180°).
    if (r.abs() < 1e-12) r = 0;
    _setEntryResult(r);
    _afterEquals = false;
  }

  double _asinh(double x) => math.log(x + math.sqrt(x * x + 1));
  double _acosh(double x) => x < 1 ? double.nan : math.log(x + math.sqrt(x * x - 1));

  void onBtnTap(String value) {
    setState(() {
      if (value == Btn.backspace) {
        _backspace();
      } else if (value == Btn.clr || value == 'C' || value == 'AC') {
        _clear();
      } else if (value == Btn.plusOrMinus) {
        _toggleSign();
      } else if (value == Btn.percent) {
        _percent();
      } else if (value == Btn.calculate) {
        _equals();
      } else if ([Btn.divide, Btn.multiply, Btn.subtract, Btn.add].contains(value)) {
        _inputOperator(value);
      } else if (RegExp(r'^[0-9.]$').hasMatch(value)) {
        _inputDigit(value);
      } else {
        _scientific(value);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Conversion
  // ---------------------------------------------------------------------------

  _Currency _currency(String code) =>
      _currencies.firstWhere((c) => c.code == code, orElse: () => _currencies.first);

  double _convert(double value, String from, String to) {
    final inCny = value / _currency(from).perCny;
    return inCny * _currency(to).perCny;
  }

  String get _topConversionText {
    final v = double.tryParse(_entry);
    if (v == null) return _formatNumber(_entry);
    if (_editingTop) return _formatNumber(_entry);
    return _formatNumber(_formatResult(_convert(v, _toCurrency, _fromCurrency)));
  }

  String get _bottomConversionText {
    final v = double.tryParse(_entry);
    if (v == null) return _formatNumber(_entry);
    if (_editingTop) {
      return _formatNumber(_formatResult(_convert(v, _fromCurrency, _toCurrency)));
    }
    return _formatNumber(_entry);
  }

  void _swapCurrencies() {
    setState(() {
      final t = _fromCurrency;
      _fromCurrency = _toCurrency;
      _toCurrency = t;
    });
  }

  Future<void> _pickCurrency(bool top) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      isScrollControlled: true,
      builder: (context) {
        final current = top ? _fromCurrency : _toCurrency;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: MediaQuery.of(context).size.height * 0.56,
              color: const Color(0xE62C2C2E),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 38,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 14, 6),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text('货币', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
                        ),
                        _circleClose(() => Navigator.pop(context)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      itemCount: _currencies.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: Colors.white.withValues(alpha: 0.12)),
                      itemBuilder: (context, i) {
                        final c = _currencies[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => Navigator.pop(context, c.code),
                          leading: SizedBox(
                            width: 22,
                            child: c.code == current
                                ? const MenuCheckIcon(size: 20)
                                : null,
                          ),
                          title: Text(c.code, style: const TextStyle(color: Colors.white, fontSize: 18)),
                          subtitle: Text(c.name, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (top) {
        _fromCurrency = selected;
      } else {
        _toCurrency = selected;
      }
    });
  }

  Widget _circleClose(VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const CloseIcon(size: 18),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final padding = MediaQuery.of(context).padding;
          return Stack(
            children: [
              Positioned.fill(child: _buildBody(size, padding)),
              if (_menuOpen) ...[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _menuOpen = false),
                  ),
                ),
                _buildMenu(size, padding),
              ],
            ],
          );
        },
      ),
    );
  }

  double _topButtonSize(double width) => width * 48 / 471;

  Widget _buildBody(Size size, EdgeInsets padding) {
    final width = size.width;
    final scientific = _mode == '科学';
    final topSize = _topButtonSize(width);
    final side = width * 17 / 471;

    // Customer screenshot: last button ends 67 px above the bottom of a 1024 px image.
    final bottomGap = math.max(size.height * 67 / 1024, padding.bottom + 12);
    final topInset = padding.top;
    // Customer top icon begins about 66/1024 down the screen.
    final topGap = math.max(0.0, size.height * 66 / 1024 - topInset);

    return Padding(
      padding: EdgeInsets.only(top: topInset),
      child: Column(
        children: [
          SizedBox(height: topGap),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: width * 21 / 471),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _topButton(
                  size: topSize,
                  onTap: _showHistory,
                  child: HistoryClockIcon(size: topSize * 0.50, color: const Color(0xFFE6E6E6)),
                ),
                _topButton(
                  size: topSize,
                  onTap: () => setState(() => _menuOpen = !_menuOpen),
                  child: Transform.translate(
                    offset: Offset(topSize * 0.035, 0),
                    child: ModeCalculatorIcon(size: topSize * 0.72, color: const Color(0xFFE6E6E6)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _conversion
                ? _buildConversionDisplay(width)
                : Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: side,
                        right: width * 20 / 471,
                        bottom: size.height * (scientific ? 0.010 : 0.015),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          _formatNumber(_entry),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: width * (scientific ? 56 : 76) / 471,
                            fontWeight: FontWeight.w300,
                            color: Colors.white,
                            height: 1.05,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          if (scientific) _buildScientificKeys(width),
          _buildKeypad(width, scientific: scientific),
          SizedBox(height: bottomGap),
        ],
      ),
    );
  }

  Widget _topButton({required double size, required VoidCallback onTap, required Widget child}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _topCircle,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.06), width: 0.6),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }

  Widget _buildConversionDisplay(double width) {
    final topActive = _editingTop;
    Widget row(String value, String code, bool active, bool top) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          if (_editingTop != top) {
            // Continue editing the value currently shown on the selected row.
            final shown = top ? _topConversionText : _bottomConversionText;
            _entry = shown.replaceAll(',', '');
            _editingTop = top;
            _startNewEntry = true;
          }
        }),
        child: Padding(
          padding: EdgeInsets.only(right: width * 20 / 471),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: width * 60 / 471,
                      fontWeight: FontWeight.w300,
                      color: active ? Colors.white : const Color(0xFF8E8E93),
                      height: 1.05,
                    ),
                  ),
                ),
              ),
              SizedBox(width: width * 6 / 471),
              GestureDetector(
                onTap: () => _pickCurrency(top),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        code,
                        style: TextStyle(
                          fontSize: width * 22 / 471,
                          color: const Color(0xFF8E8E93),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(width: 3),
                      UnitChevronIcon(size: width * 13 / 471),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: width * 8 / 471),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Transform.translate(
            offset: Offset(0, width * 6 / 471),
            child: row(_topConversionText, _fromCurrency, topActive, true),
          ),
          SizedBox(height: 0),
          SizedBox(
            height: width * 27 / 471,
            child: Row(
              children: [
                SizedBox(width: width * 12 / 471),
                GestureDetector(
                  onTap: _swapCurrencies,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: SwapVerticalIcon(size: width * 27 / 471),
                  ),
                ),
                SizedBox(width: width * 8 / 471),
                Expanded(
                  child: Container(height: 1, color: const Color(0xFF3A3A3C)),
                ),
                SizedBox(width: width * 18 / 471),
              ],
            ),
          ),
          SizedBox(height: width * 4 / 471),
          row(_bottomConversionText, _toCurrency, !topActive, false),
        ],
      ),
    );
  }

  Widget _buildKeypad(double width, {required bool scientific}) {
    final side = width * 17 / 471;
    final gap = width * 8 / 471;
    final buttonW = (width - side * 2 - gap * 3) / 4;
    final buttonH = scientific ? width * 52 / 471 : width * 97 / 471;
    final rowGap = scientific ? width * 8 / 471 : width * 8 / 471;
    final rows = <List<String>>[
      [Btn.backspace, _clearLabel, Btn.percent, Btn.divide],
      [Btn.no7, Btn.no8, Btn.no9, Btn.multiply],
      [Btn.no4, Btn.no5, Btn.no6, Btn.subtract],
      [Btn.no1, Btn.no2, Btn.no3, Btn.add],
      [Btn.plusOrMinus, Btn.zero, Btn.dot, Btn.calculate],
    ];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Column(
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) SizedBox(height: rowGap),
            Row(
              children: [
                for (var c = 0; c < rows[r].length; c++) ...[
                  if (c > 0) SizedBox(width: gap),
                  _key(
                    rows[r][c],
                    width: buttonW,
                    height: buttonH,
                    pill: scientific,
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  static const _scientificRows = <List<String>>[
    ['(', ')', 'mc', 'm+', 'm-', 'mr'],
    ['2nd', 'x²', 'x³', 'xʸ', 'eˣ', '10ˣ'],
    ['1/x', '²√x', '³√x', 'ʸ√x', 'ln', 'log₁₀'],
    ['x!', 'sin', 'cos', 'tan', 'e', 'EE'],
    ['Rand', 'sinh', 'cosh', 'tanh', 'π', 'Rad'],
  ];

  String _scientificLabel(String key) {
    if (key == 'Rad') return _radians ? 'Deg' : 'Rad';
    if (!_second) return key;
    switch (key) {
      case 'sin':
        return 'sin⁻¹';
      case 'cos':
        return 'cos⁻¹';
      case 'tan':
        return 'tan⁻¹';
      case 'sinh':
        return 'sinh⁻¹';
      case 'cosh':
        return 'cosh⁻¹';
      case 'tanh':
        return 'tanh⁻¹';
      case 'ln':
        return 'eˣ';
      case 'log₁₀':
        return '10ˣ';
    }
    return key;
  }

  Widget _buildScientificKeys(double width) {
    final side = width * 17 / 471;
    final gap = width * 9 / 471;
    final buttonW = (width - side * 2 - gap * 5) / 6;
    final buttonH = width * 52 / 471;
    return Padding(
      padding: EdgeInsets.only(left: side, right: side, bottom: width * 9 / 471),
      child: Column(
        children: [
          for (var r = 0; r < _scientificRows.length; r++) ...[
            if (r > 0) SizedBox(height: width * 8 / 471),
            Row(
              children: [
                for (var c = 0; c < 6; c++) ...[
                  if (c > 0) SizedBox(width: gap),
                  _scienceKey(_scientificRows[r][c], buttonW, buttonH),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _scienceKey(String key, double w, double h) {
    final selected = key == '2nd' && _second;
    final label = _scientificLabel(key);
    return GestureDetector(
      onTap: () => onBtnTap(key),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFD4D4D4) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _scienceText(label, h, selected ? Colors.black : Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _scienceText(String label, double h, Color color) {
    final base = h * 0.34;
    final style = TextStyle(color: color, fontSize: base, fontWeight: FontWeight.w400, height: 1);
    // Render superscripts and subscripts with smaller raised/lowered text.
    final match = RegExp(r'^(.*?)([²³ˣʸ⁻¹₁₀]+)$').firstMatch(label);
    if (label == '1/x') {
      return Text.rich(
        TextSpan(children: [
          TextSpan(text: '1', style: style),
          TextSpan(text: '/', style: style),
          TextSpan(text: 'x', style: style.copyWith(fontStyle: FontStyle.italic)),
        ]),
      );
    }
    if (label == '²√x' || label == '³√x' || label == 'ʸ√x') {
      const plain = {'²': '2', '³': '3', 'ʸ': 'y'};
      final sup = plain[label.substring(0, 1)]!;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: base * 0.02),
            child: Text(sup, style: style.copyWith(fontSize: base * 0.62, fontStyle: sup == 'y' ? FontStyle.italic : FontStyle.normal)),
          ),
          Text('√', style: style.copyWith(fontSize: base * 1.15)),
          Padding(
            padding: EdgeInsets.only(top: base * 0.25),
            child: Text('x', style: style.copyWith(fontSize: base * 0.82, fontStyle: FontStyle.italic)),
          ),
        ],
      );
    }
    if (label == 'log₁₀') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('log', style: style),
          Padding(
            padding: EdgeInsets.only(bottom: 0),
            child: Transform.translate(
              offset: Offset(0, base * 0.18),
              child: Text('10', style: style.copyWith(fontSize: base * 0.58)),
            ),
          ),
        ],
      );
    }
    if (match != null && match.group(1)!.isNotEmpty) {
      final head = match.group(1)!;
      const plain = {
        '²': '2',
        '³': '3',
        'ˣ': 'x',
        'ʸ': 'y',
        '⁻': '-',
        '¹': '1',
        '₁': '1',
        '₀': '0',
      };
      final tail = match.group(2)!.split('').map((c) => plain[c] ?? c).join();
      final italicHead = head == 'x' || head == 'e';
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(head, style: style.copyWith(fontStyle: italicHead ? FontStyle.italic : FontStyle.normal)),
          Text(tail, style: style.copyWith(fontSize: base * 0.62)),
        ],
      );
    }
    final italic = label == 'e' || label == 'x!';
    return Text(
      label,
      style: style.copyWith(
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontSize: label.length >= 4 ? base * 0.86 : base,
      ),
    );
  }

  Widget _key(String value, {required double width, required double height, required bool pill}) {
    final isOperator = [Btn.divide, Btn.multiply, Btn.subtract, Btn.add, Btn.calculate].contains(value);
    final isFunction = value == Btn.backspace || value == 'AC' || value == 'C' || value == Btn.percent;
    final active = isOperator && value == _activeOperator && value != Btn.calculate;

    Color bg;
    Color fg = Colors.white;
    if (active) {
      bg = Colors.white;
      fg = _orange;
    } else if (isOperator) {
      bg = _orange;
    } else if (isFunction) {
      bg = pill ? const Color(0xFF565656) : _functionGray;
    } else if (pill) {
      bg = const Color(0xFF292929);
    } else {
      bg = _digitGray;
    }

    Widget label;
    if (value == Btn.backspace) {
      label = Semantics(
        label: '⌫',
        child: BackspaceIcon(size: pill ? height * 0.58 : height * 0.44, color: fg),
      );
    } else if (value == Btn.plusOrMinus) {
      label = Semantics(
        label: '+/-',
        child: PlusMinusIcon(size: pill ? height * 0.56 : height * 0.40, color: fg),
      );
    } else {
      final double fontSize;
      if (pill) {
        fontSize = isOperator
            ? height * 0.62
            : (value.length > 1 ? height * 0.38 : height * 0.48);
      } else if (isOperator) {
        fontSize = height * 0.50;
      } else if (value == 'AC' || value == 'C') {
        fontSize = height * 0.40;
      } else if (value == Btn.percent) {
        fontSize = height * 0.42;
      } else if (value == '+/-') {
        fontSize = height * 0.36;
      } else {
        fontSize = height * 0.40;
      }
      label = Text(
        value,
        style: TextStyle(
          color: fg,
          fontSize: fontSize,
          fontWeight: FontWeight.w400,
          height: 1,
        ),
      );
    }

    return GestureDetector(
      onTap: () => onBtnTap(value),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(height / 2),
        ),
        alignment: Alignment.center,
        child: label,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Mode menu
  // ---------------------------------------------------------------------------

  Widget _buildMenu(Size size, EdgeInsets padding) {
    final width = size.width;
    final topInset = padding.top;
    final topGap = math.max(0.0, size.height * 66 / 1024 - topInset);
    final menuWidth = width * 268 / 471;
    final right = width * 18 / 471;
    final top = topInset + topGap;
    final rowH = width * 45 / 471;

    Widget item({
      required String title,
      required Widget icon,
      required bool checked,
      required VoidCallback onTap,
    }) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: rowH,
          child: Row(
            children: [
              SizedBox(width: width * 23 / 471),
              SizedBox(
                width: width * 14 / 471,
                child: checked
                    ? MenuCheckIcon(size: width * 13 / 471)
                    : null,
              ),
              SizedBox(width: width * 4 / 471),
              SizedBox(width: width * 45 / 471, child: Center(child: icon)),
              Text(
                title,
                style: TextStyle(color: Colors.white, fontSize: width * 18 / 471, fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
      );
    }

    void chooseMode(String mode) {
      setState(() {
        _mode = mode;
        _menuOpen = false;
      });
    }

    return Positioned(
      top: top,
      right: right,
      width: menuWidth,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width * 42 / 471),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xE6161616),
              borderRadius: BorderRadius.circular(width * 42 / 471),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 0.8),
            ),
            padding: EdgeInsets.symmetric(vertical: width * 8 / 471),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                item(
                  title: '基础',
                  icon: MenuBasicIcon(size: width * 19 / 471),
                  checked: _mode == '基础',
                  onTap: () => chooseMode('基础'),
                ),
                item(
                  title: '科学',
                  icon: MenuScientificIcon(size: width * 29 / 471),
                  checked: _mode == '科学',
                  onTap: () => chooseMode('科学'),
                ),
                item(
                  title: '数学笔记',
                  icon: MenuNotesIcon(size: width * 22 / 471),
                  checked: false,
                  // 只保留导航项，点击不做任何反应。
                  onTap: () {},
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: width * 22 / 471, vertical: width * 5 / 471),
                  child: Container(height: 0.7, color: Colors.white.withValues(alpha: 0.16)),
                ),
                item(
                  title: '转换',
                  icon: MenuConvertIcon(size: width * 43 / 471),
                  checked: _conversion,
                  onTap: () => setState(() {
                    _conversion = !_conversion;
                    _menuOpen = false;
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  void _showHistory() {
    var editing = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.15),
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final height = MediaQuery.of(context).size.height;
            final width = MediaQuery.of(context).size.width;
            return Padding(
              padding: EdgeInsets.only(
                left: width * 8 / 471,
                right: width * 8 / 471,
                bottom: width * 7 / 471,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(width * 38 / 471),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    height: height * (1024 - 483) / 1024 - width * 7 / 471,
                    decoration: BoxDecoration(
                      color: const Color(0xC4202022),
                      borderRadius: BorderRadius.circular(width * 38 / 471),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: width * 6 / 471),
                        Center(
                          child: Container(
                            width: width * 85 / 471,
                            height: width * 5 / 471,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(width * 39 / 471, width * 10 / 471, width * 22 / 471, 0),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => setSheetState(() => editing = !editing),
                                child: Text(
                                  editing ? '完成' : '编辑',
                                  style: TextStyle(color: Colors.white, fontSize: width * 18 / 471),
                                ),
                              ),
                              const Spacer(),
                              _circleClose(() => Navigator.pop(context)),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(width * 23 / 471, width * 42 / 471, width * 23 / 471, width * 12 / 471),
                          child: Text(
                            '今天',
                            style: TextStyle(color: const Color(0xFF98989D), fontSize: width * 18 / 471),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: width * 23 / 471),
                          child: Container(height: 0.7, color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        Expanded(
                          child: _history.isEmpty
                              ? Center(
                                  child: Text(
                                    '无历史记录',
                                    style: TextStyle(color: Colors.white38, fontSize: width * 18 / 471),
                                  ),
                                )
                              : ListView.builder(
                                  padding: EdgeInsets.symmetric(horizontal: width * 23 / 471),
                                  itemCount: _history.length,
                                  itemBuilder: (context, index) {
                                    final item = _history[index];
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        InkWell(
                                          onTap: editing
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _entry = item.result.replaceAll(',', '');
                                                    _expression = '';
                                                    _startNewEntry = true;
                                                    _afterEquals = true;
                                                    _activeOperator = null;
                                                  });
                                                  Navigator.pop(context);
                                                },
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(vertical: width * 18 / 471),
                                            child: Row(
                                              children: [
                                                if (editing)
                                                  GestureDetector(
                                                    onTap: () {
                                                      setState(() => _history.removeAt(index));
                                                      setSheetState(() {});
                                                    },
                                                    child: Container(
                                                      margin: const EdgeInsets.only(right: 12),
                                                      width: 24,
                                                      height: 24,
                                                      decoration: const BoxDecoration(color: Color(0xFFFF3B30), shape: BoxShape.circle),
                                                      child: const Icon(Icons.remove, color: Colors.white, size: 18),
                                                    ),
                                                  ),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        item.expression,
                                                        style: TextStyle(
                                                          color: const Color(0xFF98989D),
                                                          fontSize: width * 13 / 471,
                                                        ),
                                                      ),
                                                      SizedBox(height: width * 4 / 471),
                                                      Text(
                                                        item.result,
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize: width * 19 / 471,
                                                          fontWeight: FontWeight.w400,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Container(height: 0.7, color: Colors.white.withValues(alpha: 0.14)),
                                      ],
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _Parser {
  _Parser(this.tokens);
  final List<String> tokens;
  int pos = 0;

  bool get done => pos >= tokens.length;
  String? get peek => done ? null : tokens[pos];

  double parse() => _addSub();

  double _addSub() {
    var left = _mulDiv();
    while (peek == '+' || peek == '−' || peek == '-') {
      final op = tokens[pos++];
      final right = _mulDiv();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double _mulDiv() {
    var left = _power();
    while (peek == '×' || peek == '÷' || peek == '*' || peek == '/') {
      final op = tokens[pos++];
      final right = _power();
      left = (op == '×' || op == '*') ? left * right : left / right;
    }
    return left;
  }

  double _power() {
    final left = _unary();
    if (peek == '^') {
      pos++;
      return math.pow(left, _power()).toDouble();
    }
    if (peek == '√') {
      pos++;
      final root = _power();
      if (root == 0) return double.nan;
      if (left < 0 && root.roundToDouble() == root && root.toInt().isOdd) {
        return -math.pow(-left, 1 / root).toDouble();
      }
      return math.pow(left, 1 / root).toDouble();
    }
    return left;
  }

  double _unary() {
    if (peek == '−' || peek == '-') {
      pos++;
      return -_unary();
    }
    if (peek == '+') {
      pos++;
      return _unary();
    }
    return _primary();
  }

  double _primary() {
    final t = peek;
    if (t == null) throw const FormatException('unexpected end');
    if (t == '(') {
      pos++;
      final v = _addSub();
      if (peek == ')') pos++;
      return v;
    }
    if (t == 'π') {
      pos++;
      return math.pi;
    }
    if (t == 'e') {
      pos++;
      return math.e;
    }
    final v = double.tryParse(t);
    if (v == null) throw FormatException('unexpected $t');
    pos++;
    return v;
  }
}

