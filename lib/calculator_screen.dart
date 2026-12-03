import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:ios_calculator/button_value.dart';
import 'package:ios_calculator/sync/sync_config.dart';
import 'package:ios_calculator/sync/web_socket_sync_client.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

String number1 = '';
String operand = '';
String number2 = '';

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _mode = '基础';
  final List<String> _history = [];
  final List<String> _notes = [];
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _convController = TextEditingController(text: '1');
  String _convType = '长度';
  String _fromUnit = '米';
  String _toUnit = '公里';
  final Map<String, List<String>> _units = {
    '长度': ['米', '公里', '厘米', '英里', '英尺'],
    '重量': ['公斤', '克', '磅', '盎司'],
    '温度': ['摄氏', '华氏', '开尔文'],
  };
  WebSocketSyncClient? _syncClient;
  SyncStatus _syncStatus = SyncStatus.connecting;
  bool _overwrite = false;
  String? _pendingRemote;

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
          if (_mode == '基础' || _mode == '科学') {
            _applyRemoteValue(value);
          } else {
            _pendingRemote = value;
          }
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
    final cleaned = value.trim();
    if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(cleaned)) return;
    if (!mounted) return;
    setState(() {
      number1 = cleaned;
      operand = '';
      number2 = '';
      _overwrite = true;
      _syncStatus = SyncStatus.connected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenSized = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 10),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(context),
              Expanded(
                child: SingleChildScrollView(
                  reverse: true,
                  child: Container(
                    alignment: Alignment.bottomRight,
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      '$number1$operand$number2'.isEmpty
                          ? '0'
                          : '$number1$operand$number2',
                      style: const TextStyle(
                        fontSize: 80,
                        fontWeight: FontWeight.w300,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ),
              ),
              if (_mode == '数学笔记')
                Expanded(flex: 2, child: _buildNotesPage())
              else if (_mode == '转换')
                Expanded(flex: 2, child: _buildConvertPage())
              else ...[
                if (_mode == '科学')
                  Wrap(
                    children: Btn.scientificValues
                        .map(
                          (value) => SizedBox(
                            width: screenSized.width / 4,
                            height: 56,
                            child: buildbutton(value, scientific: true),
                          ),
                        )
                        .toList(),
                  ),
                Wrap(
                  children: Btn.buttonValues
                      .map(
                        (value) => SizedBox(
                          width: screenSized.width / 4,
                          height: screenSized.width / 5,
                          child: buildbutton(value),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _topIconButton({required Widget icon, required VoidCallback onPressed}) {
    return IconButton(
      icon: icon,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF121214),
        foregroundColor: Colors.white,
        fixedSize: const Size(44, 44),
        minimumSize: const Size(44, 44),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      onPressed: onPressed,
    );
  }

  Widget _modeGlyph(String m) {
    const style = TextStyle(color: Colors.white, fontSize: 17, height: 1.1);
    switch (m) {
      case '基础':
        return const SizedBox(
          width: 30,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('±', style: style),
              Text('×÷', style: style),
            ],
          ),
        );
      case '科学':
        return const SizedBox(
          width: 30,
          child: Text('f(x)', style: TextStyle(color: Colors.white, fontSize: 15, fontStyle: FontStyle.italic)),
        );
      case '数学笔记':
        return const SizedBox(
          width: 30,
          child: Text('✳x', style: style),
        );
      case '转换':
        return const SizedBox(
          width: 30,
          child: Text('⇄', style: style),
        );
      default:
        return const SizedBox(width: 30);
    }
  }

  Widget _buildNotesPage() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '输入笔记',
                    hintStyle: const TextStyle(color: Colors.white54),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white70),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: TextButton(
                  onPressed: () {
                  final text = _noteController.text.trim();
                  if (text.isEmpty) return;
                  setState(() {
                    _notes.insert(0, text);
                    _noteController.clear();
                  });
                },
                style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                child: const Text('添加'),
              ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _notes.isEmpty
                ? const Center(child: Text('暂无笔记', style: TextStyle(color: Colors.white54)))
                : ListView.separated(
                    itemCount: _notes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2C2C2E),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(_notes[index], style: const TextStyle(color: Colors.white))),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.white70),
                            onPressed: () => setState(() => _notes.removeAt(index)),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  double _convertValue(double value) {
    if (_convType == '温度') {
      double celsius;
      switch (_fromUnit) {
        case '华氏': celsius = (value - 32) * 5 / 9; break;
        case '开尔文': celsius = value - 273.15; break;
        default: celsius = value;
      }
      switch (_toUnit) {
        case '华氏': return celsius * 9 / 5 + 32;
        case '开尔文': return celsius + 273.15;
        default: return celsius;
      }
    }
    const factors = {'米': 1.0, '公里': 1000.0, '厘米': 0.01, '英里': 1609.344, '英尺': 0.3048, '公斤': 1.0, '克': 0.001, '磅': 0.45359237, '盎司': 0.028349523125};
    return value * (factors[_fromUnit] ?? 1) / (factors[_toUnit] ?? 1);
  }

  Widget _unitDropdown(String value, ValueChanged<String> onChanged) {
    return DropdownButton<String>(
      value: value,
      dropdownColor: const Color(0xFF1C1C1E),
      style: const TextStyle(color: Colors.white, fontSize: 16),
      items: [
        for (final u in _units[_convType]!) DropdownMenuItem(value: u, child: Text(u)),
      ],
      onChanged: (v) { if (v != null) onChanged(v); },
    );
  }

  Widget _buildConvertPage() {
    final input = double.tryParse(_convController.text) ?? 0;
    final output = _convertValue(input).toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(18)),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final t in ['长度', '重量', '温度'])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() { _convType = t; _fromUnit = _units[t]![0]; _toUnit = _units[t]![1]; }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(color: _convType == t ? Colors.white.withValues(alpha: 0.22) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('从', style: TextStyle(color: Colors.white54)),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _convController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: const TextStyle(color: Colors.white, fontSize: 28),
                        decoration: const InputDecoration(hintText: '0', hintStyle: TextStyle(color: Colors.white38), border: InputBorder.none),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    _unitDropdown(_fromUnit, (v) => setState(() => _fromUnit = v)),
                  ],
                ),
                const Divider(color: Colors.white12),
                const Text('到', style: TextStyle(color: Colors.white54)),
                Row(
                  children: [
                    Expanded(child: Text(output, style: const TextStyle(color: Colors.white, fontSize: 28))),
                    _unitDropdown(_toUnit, (v) => setState(() => _toUnit = v)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white24)),
              child: TextButton.icon(
                onPressed: () => setState(() { final t = _fromUnit; _fromUnit = _toUnit; _toUnit = t; }),
                icon: const Icon(Icons.swap_vert, size: 18),
                label: const Text('交换'),
                style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _topIconButton(icon: const _ClockIcon(), onPressed: _showHistory),
          Theme(
            data: Theme.of(context).copyWith(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
            ),
            child: PopupMenuButton<String>(
            initialValue: _mode,
            icon: Stack(
              alignment: Alignment.center,
              children: [
                const _CalcGridIcon(),
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _syncStatus == SyncStatus.connected
                          ? const Color(0xFF30D158)
                          : _syncStatus == SyncStatus.error
                              ? const Color(0xFFFF453A)
                              : const Color(0xFF8E8E93),
                    ),
                  ),
                ),
              ],
            ),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF121214),
              foregroundColor: Colors.white,
              fixedSize: const Size(44, 44),
              minimumSize: const Size(44, 44),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            color: const Color(0xFF1C1C1E),
            elevation: 8,
            offset: const Offset(0, -44),
            position: PopupMenuPosition.under,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            onSelected: (value) {
              if (value == '基础' || value == '科学') {
                setState(() {
                  _mode = value;
                  final pending = _pendingRemote;
                  if (pending != null) {
                    _pendingRemote = null;
                    _applyRemoteValue(pending);
                  }
                });
              } else {
                setState(() => _mode = value);
              }
            },
            itemBuilder: (context) => [
              for (final m in ['基础', '科学', '数学笔记'])
                PopupMenuItem(
                  value: m,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: _mode == m
                            ? const Icon(Icons.check, size: 18, color: Colors.white)
                            : null,
                      ),
                      _modeGlyph(m),
                      const SizedBox(width: 12),
                      Text(m, style: const TextStyle(color: Colors.white, fontSize: 16)),
                    ],
                  ),
                ),
              const PopupMenuDivider(height: 1, indent: 12, endIndent: 12),
              PopupMenuItem(
                value: '转换',
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    const SizedBox(width: 24),
                    _modeGlyph('转换'),
                    const SizedBox(width: 12),
                    const Text('转换', style: TextStyle(color: Colors.white, fontSize: 16)),
                  ],
                ),
              ),
            ],
          ),
          ),
        ],
      ),
    );
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.grey.shade900,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: _history.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('暂无历史', style: TextStyle(color: Colors.white70)),
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount: _history.length,
                separatorBuilder: (_, __) => const Divider(color: Colors.white12),
                itemBuilder: (context, index) => ListTile(
                  title: Text(_history[index], style: const TextStyle(color: Colors.white)),
                  onTap: () {
                    setState(() {
                      number1 = _history[index].split('=').last.trim();
                      operand = '';
                      number2 = '';
                    });
                    Navigator.pop(context);
                  },
                ),
              ),
      ),
    );
  }

  void deleteTheCharc() {
    setState(() {
      if (number2.isNotEmpty) {
        number2 = number2.substring(0, number2.length - 1);
      } else if (operand.isNotEmpty) {
        operand = '';
      } else if (number1.isNotEmpty) {
        number1 = number1.substring(0, number1.length - 1);
      }
    });
  }

  void onBtnTap(String value) {
    if (value == Btn.backspace) {
      deleteTheCharc();
      return;
    }
    if (value == Btn.clr) {
      clearAll();
      return;
    }
    if (value == Btn.plusOrMinus) {
      toggleSign();
      return;
    }
    if (value == Btn.percent) {
      convertToPercent();
      return;
    }
    if (value == Btn.calculate) {
      calculate();
      return;
    }
    if (Btn.scientificValues.contains(value)) {
      applyScientific(value);
      return;
    }
    positioningValues(value);
  }

  void applyScientific(String value) {
    final target = number2.isNotEmpty ? number2 : number1;
    if (target.isEmpty) {
      if (value == 'π') {
        setState(() => number1 = math.pi.toStringAsFixed(5));
      }
      return;
    }
    final x = double.tryParse(target) ?? 0;
    double r;
    switch (value) {
      case 'sin':
        r = math.sin(x * math.pi / 180);
        break;
      case 'cos':
        r = math.cos(x * math.pi / 180);
        break;
      case 'tan':
        r = math.tan(x * math.pi / 180);
        break;
      case '√':
        r = x < 0 ? 0 : math.sqrt(x);
        break;
      case 'x²':
        r = x * x;
        break;
      case 'π':
        r = math.pi;
        break;
      default:
        return;
    }
    setState(() {
      if (number2.isNotEmpty) number2 = r.toStringAsFixed(6);
      else number1 = r.toStringAsFixed(6);
    });
  }

  void calculate() {
    if (number1.isEmpty || operand.isEmpty || number2.isEmpty) return;
    final double num1 = double.parse(number1);
    final double num2 = double.parse(number2);
    dynamic result;
    switch (operand) {
      case Btn.add:
        result = num1 + num2;
        break;
      case Btn.subtract:
        result = num1 - num2;
        break;
      case Btn.multiply:
        result = num1 * num2;
        break;
      case Btn.divide:
        result = number2 == '0' ? "can't divide by 0" : num1 / num2;
        break;
    }
    final expr = '$number1$operand$number2 = $result';
    setState(() {
      number1 = '$result';
      if (number1.endsWith('.0')) {
        number1 = number1.substring(0, number1.length - 2);
      }
      operand = '';
      number2 = '';
      _history.insert(0, expr);
    });
  }

  void convertToPercent() {
    if (number1.isNotEmpty && number2.isNotEmpty) {
      calculate();
    }
    if (operand.isEmpty) {
      if (number1.isNotEmpty) {
        final number = double.parse(number1);
        setState(() => number1 = '${number / 100}');
      }
    } else {
      if (number2.isNotEmpty) {
        final number = double.parse(number2);
        setState(() => number2 = '${number / 100}');
      }
    }
  }

  void toggleSign() {
    setState(() {
      if (operand.isEmpty && number1.isNotEmpty) {
        number1 = number1.startsWith('-') ? number1.substring(1) : '-$number1';
      } else if (number2.isNotEmpty) {
        number2 = number2.startsWith('-') ? number2.substring(1) : '-$number2';
      }
    });
  }

  void clearAll() {
    setState(() {
      number1 = '';
      operand = '';
      number2 = '';
    });
  }

  void positioningValues(String value) {
    if (value != Btn.dot && int.tryParse(value) == null) {
      if (operand.isNotEmpty && number2.isNotEmpty) {
        calculate();
        operand = value;
      } else {
        operand = value;
      }
    } else {
      if (operand.isEmpty) {
        if (_overwrite) {
          number1 = '';
          _overwrite = false;
        }
        if (value == Btn.dot && number1.contains(Btn.dot)) return;
        number1 += value;
      } else {
        if (value == Btn.dot && number2.contains(Btn.dot)) return;
        number2 += value;
      }
    }
    setState(() {});
  }


  Widget buildbutton(String value, {bool scientific = false}) {
    final isFunc = [
      Btn.backspace,
      Btn.clr,
      Btn.percent,
      Btn.plusOrMinus,
    ].contains(value);
    final isOp = [
      Btn.divide,
      Btn.multiply,
      Btn.subtract,
      Btn.add,
      Btn.calculate,
    ].contains(value);
    final Color bg = scientific
        ? Colors.white.withValues(alpha: 0.2)
        : isFunc
            ? const Color.fromARGB(200, 165, 165, 165)
            : isOp
                ? const Color.fromARGB(255, 255, 159, 10)
                : const Color.fromARGB(200, 51, 51, 51);
    return Padding(
      padding: const EdgeInsets.all(4.0),
      child: Material(
        color: bg,
        clipBehavior: Clip.hardEdge,
        shape: const CircleBorder(side: BorderSide(color: Colors.transparent)),
        child: InkWell(
          onTap: () => onBtnTap(value),
          child: Center(
            child: Text(
              value,
              style: TextStyle(
                fontSize: scientific ? 18 : (value.length > 1 ? 24 : 30),
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClockIcon extends StatelessWidget {
  const _ClockIcon();
  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 24, height: 24, child: CustomPaint(painter: _ClockPainter()));
  }
}

class _ClockPainter extends CustomPainter {
  const _ClockPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1.5;
    final paint = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.8..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint);
    canvas.drawLine(center, Offset(center.dx, center.dy - radius * 0.6), paint);
    canvas.drawLine(center, Offset(center.dx - radius * 0.6, center.dy), paint);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CalcGridIcon extends StatelessWidget {
  const _CalcGridIcon();
  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 24, height: 24, child: CustomPaint(painter: _CalcGridPainter()));
  }
}

class _CalcGridPainter extends CustomPainter {
  const _CalcGridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.4;
    final fill = Paint()..color = Colors.white;
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(2.5, 2, size.width - 5, size.height - 4), const Radius.circular(4));
    canvas.drawRRect(rect, stroke);
    // top display: small filled bar
    final display = RRect.fromRectAndRadius(Rect.fromLTWH(6, 5, size.width - 12, 3.5), const Radius.circular(1));
    canvas.drawRRect(display, fill);
    // 3x3 small squares
    const xs = [7.0, 12.0, 17.0];
    const ys = [12.0, 16.0, 20.0];
    for (final y in ys) {
      for (final x in xs) {
        canvas.drawRect(Rect.fromLTWH(x - 1, y - 1, 2, 2), fill);
      }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

