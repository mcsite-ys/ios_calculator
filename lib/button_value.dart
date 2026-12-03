class Btn {
  static const String backspace = '⌫';
  static const String clr = 'AC';
  static const String plusOrMinus = '+/-';
  static const String percent = '%';
  static const String divide = '÷';
  static const String multiply = '×';
  static const String subtract = '−';
  static const String add = '+';
  static const String calculate = '=';
  static const String no1 = '1';
  static const String no2 = '2';
  static const String no3 = '3';
  static const String no4 = '4';
  static const String no5 = '5';
  static const String no6 = '6';
  static const String no7 = '7';
  static const String no8 = '8';
  static const String no9 = '9';
  static const String zero = '0';
  static const String dot = '.';

  // iOS 26 基础模式：第一排 ⌫ AC % ÷，最后一排 +/- 0 . =
  static const List<String> buttonValues = [
    backspace,
    clr,
    percent,
    divide,
    no7,
    no8,
    no9,
    multiply,
    no4,
    no5,
    no6,
    subtract,
    no1,
    no2,
    no3,
    add,
    plusOrMinus,
    zero,
    dot,
    calculate,
  ];

  // 科学模式额外一行
  static const List<String> scientificValues = ['sin', 'cos', 'tan', '√', 'x²', 'π'];
}
