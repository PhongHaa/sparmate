import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/apple/grouped.dart';
import '../../core/widgets/apple/large_title.dart';
import 'legal_documents.dart';

/// Mở trang chính sách. Mở được cả khi chưa đăng nhập (từ màn đăng ký).
void openLegal(BuildContext context, String slug) => context.push('/legal/$slug');

/// Trang đọc một văn bản chính sách: tóm tắt nhanh ở đầu, nội dung chia mục, liên kết sang văn bản khác ở cuối.
class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key, required this.slug});
  final String slug;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  final _scroll = ScrollController();

  /// Tên văn bản chỉ hiện trên thanh điều hướng khi tiêu đề lớn đã cuộn khỏi màn hình (như iOS).
  final _showTitle = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _showTitle.value = _scroll.offset > 140);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _showTitle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = LegalDoc.bySlug(widget.slug);
    final bg = context.resolve(AppColors.groupedBackground);
    return Scaffold(
      backgroundColor: bg,
      appBar: CupertinoNavigationBar(
        transitionBetweenRoutes: false,
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
        middle: ValueListenableBuilder(
          valueListenable: _showTitle,
          builder: (_, show, child) =>
              AnimatedOpacity(opacity: show || doc == null ? 1 : 0, duration: AppMotion.fast, child: child),
          child: Text(doc?.title ?? 'Chính sách'),
        ),
        // Mở thẳng bằng đường dẫn (web) thì không có trang để quay lại.
        leading: context.canPop()
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => context.go('/'),
                child: Text('Đóng', style: context.text.bodyLarge!.copyWith(color: context.resolve(AppColors.accent))),
              ),
      ),
      body: doc == null
          ? const EmptyState(
              icon: CupertinoIcons.doc_text_search,
              title: 'Không tìm thấy trang',
              message: 'Văn bản này không tồn tại hoặc đã được đổi tên.',
            )
          : SelectionArea(
              child: _LegalBody(doc: doc, controller: _scroll),
            ),
    );
  }
}

class _LegalBody extends StatelessWidget {
  const _LegalBody({required this.doc, required this.controller});
  final LegalDoc doc;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final secondary = context.resolve(AppColors.secondaryLabel);
    final others = LegalDoc.all.where((d) => d.slug != doc.slug).toList();

    return ListView(
      controller: controller,
      padding: EdgeInsets.only(top: AppSpace.lg, bottom: MediaQuery.paddingOf(context).bottom + AppSpace.xxxl),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Đầu trang: biểu tượng, tên văn bản, ngày hiệu lực.
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, AppSpace.sm, 20, AppSpace.xl),
                  child: Column(
                    children: [
                      IconTile(icon: doc.icon, color: doc.color, size: 56),
                      const SizedBox(height: AppSpace.md),
                      Text(doc.title, textAlign: TextAlign.center, style: context.text.headlineMedium),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        'Hiệu lực từ ${LegalInfo.effectiveDate}',
                        style: context.text.bodySmall!.copyWith(color: secondary),
                      ),
                    ],
                  ),
                ),

                GroupedSection(
                  header: 'Tóm tắt',
                  separatorInset: 50,
                  children: [
                    for (final line in doc.summary)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                CupertinoIcons.checkmark_circle_fill,
                                size: 20,
                                color: context.resolve(doc.color),
                              ),
                            ),
                            const SizedBox(width: AppSpace.md + 2),
                            Expanded(child: Text(line, style: context.text.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                ),

                // Nội dung chính: một khối thẻ liền, đọc như văn bản.
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  decoration: BoxDecoration(
                    color: context.resolve(AppColors.card),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < doc.sections.length; i++) ...[
                        if (i > 0) Container(height: 0.5, color: context.resolve(AppColors.separator)),
                        _SectionView(section: doc.sections[i], accent: doc.color),
                      ],
                    ],
                  ),
                ),

                GroupedSection(
                  header: 'Văn bản liên quan',
                  separatorInset: 58,
                  children: [
                    for (final d in others)
                      GroupedRow(
                        icon: d.icon,
                        iconColor: d.color,
                        title: d.title,
                        chevron: true,
                        onTap: () => context.pushReplacement('/legal/${d.slug}'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionView extends StatelessWidget {
  const _SectionView({required this.section, required this.accent});
  final LegalSection section;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final body = context.text.bodyMedium!.copyWith(height: 1.5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(section.heading, style: context.text.titleMedium),
          for (final b in section.blocks) ...[
            const SizedBox(height: AppSpace.sm + 2),
            switch (b) {
              LegalParagraph(:final text) => Text(text, style: body),
              LegalBullets(:final items) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.xs + 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Chấm tròn canh giữa dòng đầu (cỡ chữ 15, line-height 1.5).
                          Padding(
                            padding: const EdgeInsets.only(top: 9, right: 10, left: 2),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(color: context.resolve(accent), shape: BoxShape.circle),
                            ),
                          ),
                          Expanded(child: Text(item, style: body)),
                        ],
                      ),
                    ),
                ],
              ),
              LegalCallout(:final text, :final icon) => Container(
                padding: const EdgeInsets.all(AppSpace.md + 2),
                decoration: BoxDecoration(
                  color: context.resolve(accent).withValues(alpha: context.isDark ? 0.18 : 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(icon, size: 18, color: context.resolve(accent)),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Text(text, style: body.copyWith(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            },
          ],
        ],
      ),
    );
  }
}
