import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/ui/cheerful_art.dart';
import '../../../core/ui/field_page_frame.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/paper_card.dart';
import '../../navigation/field_page_dependencies.dart';
import '../../navigation/field_routes.dart';
import '../../pages/field_customer_detail_page.dart';
import '../../pages/field_customer_list_page.dart';
import 'customer_detail_controller.dart';
import 'customer_import.dart';
import 'customer_import_page.dart';
import 'customer_list_controller.dart';
import 'customer_models.dart';
import 'customer_repository.dart';
import 'widgets/customer_form_fields.dart';
import 'widgets/customer_user_access_section.dart';

bool isCustomerAccessDenied(Object error) =>
    error is AppFailure && error.kind == FailureKind.forbidden;

class CustomerRepositoryScope extends InheritedWidget {
  const CustomerRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final CustomerRepository? repository;

  static CustomerRepository? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CustomerRepositoryScope>()
      ?.repository;

  @override
  bool updateShouldNotify(CustomerRepositoryScope oldWidget) =>
      !identical(repository, oldWidget.repository);
}

class CustomerUnavailablePage extends StatelessWidget {
  const CustomerUnavailablePage({super.key});

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    artMotif: CheerfulMotif.portrait,
    header: PageHeader(
      contextLabel: '客户',
      showBack: true,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(FieldRoutes.profile);
        }
      },
    ),
    child: const Center(child: Text('暂时无法读取客户资料')),
  );
}

class CustomerDirectoryRoute extends StatefulWidget {
  const CustomerDirectoryRoute({
    super.key,
    required this.repository,
    required this.isFounder,
    this.pickImportFile = openCustomerImportFile,
    this.parseImportFile = parseCustomerImportInBackground,
    this.sessionUserId,
  });

  final CustomerRepository repository;
  final bool isFounder;
  final Future<XFile?> Function() pickImportFile;
  final Future<List<CustomerImportRow>> Function(Uint8List) parseImportFile;
  final String? sessionUserId;

  @override
  State<CustomerDirectoryRoute> createState() => _CustomerDirectoryRouteState();
}

class _CustomerDirectoryRouteState extends State<CustomerDirectoryRoute> {
  DialogRoute<void>? _importRoute;
  late final _founder = ValueNotifier(widget.isFounder);
  late final _controller = customerListController(
    widget.repository,
    isAccessDenied: isCustomerAccessDenied,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_controller.loadNext());
  }

  @override
  void didUpdateWidget(CustomerDirectoryRoute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionUserId != widget.sessionUserId) {
      _scheduleImportRouteRemoval();
    }
    if (oldWidget.isFounder == widget.isFounder) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _founder.value = widget.isFounder;
    });
  }

  Widget _founderOnly(Widget child) => ValueListenableBuilder<bool>(
    valueListenable: _founder,
    child: child,
    builder: (context, allowed, child) => allowed
        ? child!
        : AlertDialog(
            content: const Text('客户维护权限已失效'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('返回'),
              ),
            ],
          ),
  );

  @override
  Widget build(BuildContext context) => FieldCustomerListPage(
    controller: _controller,
    onOpenCustomer: (id) => context.push(FieldRoutes.customerDetailPath(id)),
    onCreateCustomer: widget.isFounder ? _createCustomer : null,
    onImportCustomers: widget.isFounder ? _openImport : null,
  );

  Future<void> _createCustomer() async {
    final created = await showDialog<CustomerView>(
      context: context,
      builder: (_) =>
          _founderOnly(_CreateCustomerDialog(repository: widget.repository)),
    );
    if (!mounted || created == null) return;
    _controller.reset();
    await _controller.loadNext();
  }

  Future<void> _openImport() async {
    if (_importRoute != null) return;
    final route = DialogRoute<void>(
      context: context,
      builder: (_) => _founderOnly(
        CustomerImportPage(
          pickFile: widget.pickImportFile,
          parseFile: widget.parseImportFile,
          gateway: widget.repository is CustomerImportGateway
              ? widget.repository as CustomerImportGateway
              : null,
          onImported: () {
            if (!mounted) return;
            _controller.reset();
            unawaited(_controller.loadNext());
          },
        ),
      ),
    );
    _importRoute = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      if (identical(_importRoute, route)) _importRoute = null;
    }
  }

  void _scheduleImportRouteRemoval() {
    final route = _importRoute;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }

  @override
  void dispose() {
    _scheduleImportRouteRemoval();
    _controller.dispose();
    _founder.dispose();
    super.dispose();
  }
}

class _CreateCustomerDialog extends StatefulWidget {
  const _CreateCustomerDialog({required this.repository});

  final CustomerRepository repository;

  @override
  State<_CreateCustomerDialog> createState() => _CreateCustomerDialogState();
}

class _CreateCustomerDialogState extends State<_CreateCustomerDialog> {
  final _form = GlobalKey<FormState>();
  static const CustomerInput _initial = (
    name: '',
    customerType: CustomerType.ordinary,
    contactName: null,
    contactPhone: null,
    address: null,
    notes: null,
    membershipExpiresOn: null,
    benefitsReturnedAmount: null,
    activityParticipationCount: 0,
    noWinCount: 0,
  );
  CustomerInput _input = _initial;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_saving || _form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final created = await widget.repository.createCustomer(_input);
      if (mounted) Navigator.of(context).pop(created);
    } catch (failure) {
      if (!mounted) return;
      if (isCustomerAccessDenied(failure)) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('新建客户'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomerFormFields(
          initial: _initial,
          formKey: _form,
          enabled: !_saving,
          onChanged: (value) => _input = value,
        ),
        if (_failed) const Text('客户保存失败，请重试'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(onPressed: _saving ? null : _save, child: const Text('保存')),
    ],
  );
}

class CustomerDetailRoute extends StatefulWidget {
  const CustomerDetailRoute({
    super.key,
    required this.repository,
    required this.customerId,
    required this.isFounder,
    this.liaisonId,
  });

  final CustomerRepository repository;
  final int customerId;
  final bool isFounder;
  final int? liaisonId;

  @override
  State<CustomerDetailRoute> createState() => _CustomerDetailRouteState();
}

class _CustomerDetailRouteState extends State<CustomerDetailRoute> {
  late final _controller = CustomerDetailController(
    widget.repository,
    isAccessDenied: isCustomerAccessDenied,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CustomerDetailRoute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.customerId != widget.customerId ||
        oldWidget.isFounder != widget.isFounder ||
        oldWidget.liaisonId != widget.liaisonId) {
      _load();
    }
  }

  void _load() => unawaited(
    _controller.open(widget.customerId, isFounder: widget.isFounder),
  );

  @override
  Widget build(BuildContext context) => FieldCustomerDetailPage(
    controller: _controller,
    liaisonId: widget.liaisonId,
    buildManagement: (controller) => Column(
      key: ValueKey(controller.customerId),
      children: [
        const SizedBox(height: 12),
        CheerfulPanel(
          style: CheerfulPanelStyle.aiPortrait,
          child: PaperCard(
            child: Material(
              type: MaterialType.transparency,
              child: CustomerUserAccessSection(
                customer: controller,
                directory: FieldPageDependencies.of(context).assigneeDirectory,
              ),
            ),
          ),
        ),
      ],
    ),
    onBack: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(FieldRoutes.profile);
      }
    },
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
