import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_calculator/main.dart';

void main() {
  testWidgets('calculator opens', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 500));

    // 显示区为 0
    expect(find.text('0'), findsWidgets);
    // 基础模式按钮存在
    expect(find.text('AC'), findsOneWidget);
    expect(find.bySemanticsLabel('⌫'), findsOneWidget);
    expect(find.text('÷'), findsOneWidget);
  });
}
