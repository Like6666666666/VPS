import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:link_collector/models.dart';
import 'package:link_collector/state/app_state.dart';
import 'package:link_collector/ui/home_page.dart';

void main() {
  testWidgets('首页渲染与链接卡片显示', (tester) async {
    final state = AppState();
    state.data = AppData(links: [
      LinkItem(
        id: '1',
        url: 'https://www.bilibili.com/video/BV1xx411c7mD',
        platform: 'bilibili',
        title: '测试链接标题',
        category: '默认',
        tags: const ['测试'],
        note: '备注内容',
        thumbUrl: '',
        favorite: false,
        status: 'active',
        videoType: '影视',
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ),
    ]);
    await tester.pumpWidget(MaterialApp(home: HomePage(state: state)));
    await tester.pumpAndSettle();

    expect(find.text('VPS · 链接收集器'), findsOneWidget);
    expect(find.text('测试链接标题'), findsOneWidget);
    expect(find.text('Bilibili'), findsWidgets);
    expect(find.text('影视'), findsOneWidget);
    // 笔记默认收起，点击笔记按钮后从卡片下方滑出展开
    expect(find.widgetWithText(TextField, '备注内容'), findsNothing);
    await tester.tap(find.byIcon(Icons.sticky_note_2_outlined).first);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '备注内容'), findsOneWidget);
  });
}
