import 'package:flutter/material.dart';

import '../../core/ui/cheerful_art.dart';
import '../../core/ui/field_page_frame.dart';
import '../../core/ui/page_header.dart';
import '../../core/ui/paper_icon.dart';
import '../../core/ui/paper_card.dart';
import '../features/customer/customer_list_controller.dart';
import '../features/customer/customer_models.dart';

/// Customer directory overlay. The caller supplies the current session's
/// controller and keeps it alive while a customer detail is on top.
class FieldCustomerListPage extends StatelessWidget {
  const FieldCustomerListPage({
    super.key,
    required this.controller,
    required this.onOpenCustomer,
    this.onCreateCustomer,
    this.onManageMemberships,
  });

  final CustomerPagedController<CustomerView> controller;
  final ValueChanged<int> onOpenCustomer;
  final VoidCallback? onCreateCustomer;
  final VoidCallback? onManageMemberships;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => FieldPageFrame(
        artMotif: CheerfulMotif.portrait,
        header: PageHeader(
          contextLabel: '客户',
          showBack: Navigator.of(context).canPop(),
          actions: [
            if (onManageMemberships != null)
              HeaderAction(
                glyph: PaperGlyph.person,
                semanticLabel: '会员',
                tooltip: '会员目录',
                onPressed: onManageMemberships,
                label: '会员',
              ),
            if (onCreateCustomer != null)
              HeaderAction(
                glyph: PaperGlyph.plus,
                semanticLabel: '新建客户',
                tooltip: '新建客户',
                onPressed: onCreateCustomer,
              ),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: '搜索客户名称',
                  prefixIcon: const Icon(Icons.search),
                  errorText: controller.keywordError,
                ),
                onSubmitted: controller.search,
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: controller.items.length + 1,
                itemBuilder: (context, index) {
                  if (index == controller.items.length) {
                    return _footer();
                  }
                  final customer = controller.items[index];
                  final phone = customer.contact?.value?.contactPhone;
                  return Padding(
                    key: ValueKey(customer.id),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: PaperCard(
                      padding: EdgeInsets.zero,
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          title: Text(customer.name),
                          subtitle: Text(
                            [
                              customer.type == CustomerType.enterprise
                                  ? '企业'
                                  : '普通',
                              if (phone != null && phone.isNotEmpty) phone,
                            ].join(' · '),
                          ),
                          trailing: const PaperIcon(PaperGlyph.chevronRight),
                          onTap: () => onOpenCustomer(customer.id),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer() {
    if (controller.busy) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (controller.error != null) {
      return Center(
        child: TextButton(
          onPressed: controller.loadNext,
          child: const Text('客户读取失败，重试'),
        ),
      );
    }
    if (controller.hasMore) {
      return Center(
        child: TextButton(
          onPressed: controller.loadNext,
          child: Text('加载更多（共 ${controller.total} 位客户）'),
        ),
      );
    }
    return controller.items.isEmpty
        ? const Center(child: Text('暂无客户'))
        : const SizedBox.shrink();
  }
}
