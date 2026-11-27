import 'package:correai_app/core/async_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final fail in [false, true]) {
    testWidgets(
      'refresh with failure $fail keeps typed data and presents errors',
      (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AsyncView<(int, List<int>)>(
                load: () async {
                  calls++;
                  if (fail && calls == 2) throw Exception('Load failed');
                  return (calls, [calls]);
                },
                builder: (_, data, refresh) => Column(
                  children: [
                    Text('Value ${data.$1}'),
                    FilledButton(
                      onPressed: refresh,
                      child: const Text('Refresh'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Value 1'), findsOneWidget);
        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (fail) {
          expect(find.textContaining('Load failed'), findsOneWidget);
          await tester.tap(find.text('Tentar novamente'));
          await tester.pumpAndSettle();
          expect(find.text('Value 3'), findsOneWidget);
        } else {
          expect(find.text('Value 2'), findsOneWidget);
        }
      },
    );
  }
}
