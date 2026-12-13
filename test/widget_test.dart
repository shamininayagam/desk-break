import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desk_break/ui/src/theme/app_theme.dart';
import 'package:desk_break/views/home/home_screen.dart';

void main() {
  testWidgets('HomeScreen renders circuits and exercises', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DeskBreak'), findsOneWidget);
    expect(find.text('Deep Work Focus Block'), findsOneWidget);
    expect(find.text('2-Minute Guided Circuits'), findsOneWidget);
    expect(find.text('Undo 2h of Hunching'), findsOneWidget);
  });
}
