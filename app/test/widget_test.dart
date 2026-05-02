import 'package:flutter_test/flutter_test.dart';

import 'package:todo_app/main.dart';

void main() {
  testWidgets('App renders Todo list screen', (WidgetTester tester) async {
    await tester.pumpWidget(const TodoApp());
    expect(find.text('Todo'), findsOneWidget);
    expect(find.text('0 items left'), findsOneWidget);
  });
}
