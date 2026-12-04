import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../widgets/jomla_toast.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../models/cart_item.dart';
import '../../services/document_forensics_service.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/map_location_picker.dart';
import 'order_confirmation_screen.dart';
import 'payment_pending_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late String _selectedCity;

  String _deliveryMethod = 'delivery'; // 'delivery' | 'pickup'
  String _paymentMethod = 'cod'; // 'cod' | 'cliq' | 'card'

  // CliQ transfer receipt
  Uint8List? _receiptBytes;
  String? _receiptFileName;

  // Optional Google Maps shop pin
  PickedMapLocation? _pickedLocation;

  // Discount coupon
  final _couponCtrl = TextEditingController();
  String? _appliedCouponCode;
  double _discountAmount = 0.000;
  bool _checkingCoupon = false;

  // Post-Dated Cheque agreement proposal + Anti-Forgery Verification
  DateTime _chequeDueDate = DateTime.now().add(const Duration(days: 30));
  String _chequeBank = SupabaseConfig.jordanBanks.first;
  final _chequeNumberCtrl = TextEditingController();
  final _chequeNotesCtrl = TextEditingController();
  ChequeInspectionResult? _chequeInspection;
  Map<String, dynamic>? _chequeAiRaw;
  bool _verifyingCheque = false;

  // Frozen cart snapshot during submission so clearCart() never flashes 0.000 JOD before navigation
  bool _isSubmitting = false;
  List<WholesalerCartGroup>? _frozenGroups;
  double? _frozenSubtotal;
  int? _frozenTotalPacks;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final profile = state.currentProfile;
    _phoneCtrl = TextEditingController(text: profile?.phone ?? '079');
    _addressCtrl = TextEditingController(text: profile?.addressDetails ?? '');
    _selectedCity = profile?.city ?? state.selectedGovernorate;
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _couponCtrl.dispose();
    _chequeNumberCtrl.dispose();
    _chequeNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickChequeDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _chequeDueDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _chequeDueDate = picked);
      _recheckChequeLocally();
    }
  }

  void _recheckChequeLocally() {
    if (_paymentMethod != 'cheque' || _receiptBytes == null) return;
    final res = DocumentForensicsService.inspectJordanianCheque(
      bytes: _receiptBytes!,
      expectedBankName: _chequeBank,
      expectedDueDate: _chequeDueDate,
      expectedChequeNumber: _chequeNumberCtrl.text.trim().isNotEmpty
          ? _chequeNumberCtrl.text.trim()
          : null,
      serverAiResult: _chequeAiRaw,
    );
    setState(() => _chequeInspection = res);
  }

  Future<void> _inspectUploadedCheque(Uint8List bytes) async {
    setState(() => _verifyingCheque = true);
    final aiRes = await context.read<AppState>().verifyDocumentViaAi(
          docType: 'cheque',
          bytes: bytes,
          expectedBank: _chequeBank,
          expectedDueDate: _chequeDueDate,
        );
    final res = DocumentForensicsService.inspectJordanianCheque(
      bytes: bytes,
      expectedBankName: _chequeBank,
      expectedDueDate: _chequeDueDate,
      expectedChequeNumber: _chequeNumberCtrl.text.trim().isNotEmpty
          ? _chequeNumberCtrl.text.trim()
          : null,
      serverAiResult: aiRes,
    );
    if (!mounted) return;
    setState(() {
      _chequeAiRaw = aiRes;
      _chequeInspection = res;
      _verifyingCheque = false;
      if (_chequeNumberCtrl.text.trim().isEmpty &&
          res.extractedChequeNumber != null &&
          res.extractedChequeNumber!.trim().isNotEmpty) {
        _chequeNumberCtrl.text = res.extractedChequeNumber!.trim();
      }
    });
    if (res.isRejected) {
      JomlaToast.error(context, res.summaryAr);
    } else if (res.isVerified) {
      JomlaToast.success(context, res.summaryAr);
    }
  }

  Future<void> _applyCoupon() async {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() => _checkingCoupon = true);
    final res = await context.read<AppState>().validateCouponForCart(code);
    if (!mounted) return;
    setState(() {
      _checkingCoupon = false;
      if (res.valid) {
        _appliedCouponCode = code;
        _discountAmount = res.discountAmount;
      } else {
        _appliedCouponCode = null;
        _discountAmount = 0.000;
      }
    });
    JomlaToast.show(
      context,
      res.message,
      type: res.valid ? JomlaToastType.success : JomlaToastType.error,
    );
  }

  Future<void> _pickReceipt() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 88);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _receiptBytes = bytes;
      _receiptFileName = file.name.isNotEmpty ? file.name : 'cliq_receipt.jpg';
      _chequeAiRaw = null;
      _chequeInspection = null;
    });
    if (_paymentMethod == 'cheque') {
      await _inspectUploadedCheque(bytes);
    }
  }

  Future<void> _openMapPicker() async {
    final result = await showDialog<PickedMapLocation>(
      context: context,
      builder: (_) => MapLocationPickerDialog(
        governorate: _selectedCity,
        initialLocation: _pickedLocation,
      ),
    );
    if (result != null && mounted) {
      setState(() => _pickedLocation = result);
    }
  }

  Future<void> _placeOrder(double shippingFee, bool codAllowed) async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    if (_paymentMethod == 'cod' && !codAllowed) {
      JomlaToast.show(context, 'الدفع عند الاستلام متاح فقط للطلبات الأقل من 500.000 د.أ. يرجى اختيار كليك أو البطاقة.', type: JomlaToastType.error);
      return;
    }

    if (_paymentMethod == 'cliq' && _receiptBytes == null) {
      JomlaToast.show(context, 'يرجى رفع صورة إيصال التحويل عبر كليك (CliQ) قبل إرسال الطلب.', type: JomlaToastType.warning);
      return;
    }

    if (_paymentMethod == 'cheque') {
      if (_receiptBytes == null) {
        JomlaToast.warning(
          context,
          'يرجى تصوير/رفع صورة الشيك البنكي للتحقق من أصالته وتطابق البنك وتاريخ الاستحقاق.',
        );
        return;
      }
      if (_chequeInspection?.isRejected == true) {
        JomlaToast.error(
          context,
          _chequeInspection!.summaryAr,
        );
        return;
      }
    }

    final state = context.read<AppState>();
    final snapshotGroups = List<WholesalerCartGroup>.from(state.cartGroups);
    final snapshotSubtotal = state.cartSubtotal;
    final snapshotTotalPacks =
        snapshotGroups.fold<int>(0, (sum, g) => sum + g.totalPacks);

    setState(() {
      _isSubmitting = true;
      _frozenGroups = snapshotGroups;
      _frozenSubtotal = snapshotSubtotal;
      _frozenTotalPacks = snapshotTotalPacks;
    });

    final createdOrder = await state.submitOrder(
      phone: _phoneCtrl.text.trim(),
      city: _selectedCity,
      address: _addressCtrl.text.trim(),
      deliveryMethod: _deliveryMethod,
      shippingFee: shippingFee,
      paymentMethod: _paymentMethod,
      receiptBytes: _receiptBytes,
      receiptFileName: _receiptFileName,
      shippingLat: _pickedLocation?.latitude,
      shippingLng: _pickedLocation?.longitude,
      shippingMapsUrl: _pickedLocation?.googleMapsUrl,
      chequeDueDate: _paymentMethod == 'cheque' ? _chequeDueDate : null,
      chequeBankName: _paymentMethod == 'cheque' ? _chequeBank : null,
      chequeNumber: _paymentMethod == 'cheque' &&
              _chequeNumberCtrl.text.trim().isNotEmpty
          ? _chequeNumberCtrl.text.trim()
          : null,
      chequeNotes: _paymentMethod == 'cheque' &&
              _chequeNotesCtrl.text.trim().isNotEmpty
          ? _chequeNotesCtrl.text.trim()
          : null,
      chequeVerificationStatus:
          _paymentMethod == 'cheque' ? _chequeInspection?.status : null,
      chequeVerificationScore:
          _paymentMethod == 'cheque' ? _chequeInspection?.score : null,
      chequeVerificationNotes:
          _paymentMethod == 'cheque' ? _chequeInspection?.summaryAr : null,
    );

    if (!mounted) return;
    if (createdOrder != null) {
      if (_paymentMethod == 'card') {
        final paymentUrl = await state.createMepsPaymentUrl(createdOrder.id);
        if (!mounted) return;
        if (paymentUrl == null) {
          // NEVER confirm an unpaid card order — cancel draft & restore stock
          await state.cancelUnpaidOrder(createdOrder.id);
          if (!mounted) return;
          setState(() {
            _isSubmitting = false;
            _frozenGroups = null;
            _frozenSubtotal = null;
            _frozenTotalPacks = null;
          });
          JomlaToast.show(context, state.statusMessage ??
                    'تعذر فتح بوابة الدفع PayTabs MEPS ولم يتم تأكيد الطلب.', type: JomlaToastType.error, duration: const Duration(seconds: 6));
          return;
        }

        // Open PayTabs MEPS payment page & hold user on PaymentPendingScreen
        // until payment_status == 'paid' is confirmed by backend webhook.
        await launchUrl(
          Uri.parse(paymentUrl),
          mode: LaunchMode.externalApplication,
        );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PaymentPendingScreen(
              order: createdOrder,
              paymentUrl: paymentUrl,
            ),
          ),
        );
        return;
      }

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(order: createdOrder),
        ),
      );
    } else {
      setState(() {
        _isSubmitting = false;
        _frozenGroups = null;
        _frozenSubtotal = null;
        _frozenTotalPacks = null;
      });
      JomlaToast.show(context, state.statusMessage ?? 'تعذر إتمام الطلب', type: JomlaToastType.error, duration: const Duration(seconds: 6));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final groups =
        _isSubmitting && _frozenGroups != null ? _frozenGroups! : state.cartGroups;
    final totalPacks = _isSubmitting && _frozenTotalPacks != null
        ? _frozenTotalPacks!
        : groups.fold<int>(0, (sum, g) => sum + g.totalPacks);
    final shippingFee = SupabaseConfig.calculateShippingFee(
      deliveryMethod: _deliveryMethod,
      governorate: _selectedCity,
      totalPacks: totalPacks,
    );
    final goodsSubtotal = _isSubmitting && _frozenSubtotal != null
        ? _frozenSubtotal!
        : state.cartSubtotal;
    final grandTotal = JodFormatter.round3(
      (goodsSubtotal + shippingFee - _discountAmount)
          .clamp(0.0, double.infinity),
    );
    final codAllowed = grandTotal < state.appSettings.codMaxAmount;
    final busy = _isSubmitting || state.isLoading;

    if (!codAllowed && _paymentMethod == 'cod') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _paymentMethod = 'cliq');
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('إتمام طلب الجملة (Checkout)')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // STEP 1: Retailer Contact & Shop Address
                    _StepHeader(
                      number: '1',
                      title: 'تأكيد بيانات المحل والعنوان',
                      icon: Icons.store_mall_directory_outlined,
                    ),
                    const SizedBox(height: 10),
                    JomlaCard(
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'رقم هاتف المحل / المستلم',
                              prefixIcon: Icon(Icons.phone_android_rounded),
                              suffixText: '+962 🇯🇴',
                            ),
                            validator: (v) => (v == null || v.trim().length < 9)
                                ? 'أدخل رقم هاتف أردني صحيح'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedCity,
                            decoration: const InputDecoration(
                              labelText: 'المحافظة',
                              prefixIcon: Icon(Icons.location_city_rounded),
                            ),
                            items: SupabaseConfig.jordanGovernorates
                                .map((c) =>
                                    DropdownMenuItem(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedCity = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _addressCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'عنوان المحل التفصيلي',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'يرجى إدخال عنوان المحل'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          // Google Maps Location Picker Card
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _pickedLocation != null
                                  ? JomlaColors.successSoft
                                  : JomlaColors.iceTint,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _pickedLocation != null
                                    ? JomlaColors.success
                                    : JomlaColors.border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _pickedLocation != null
                                          ? Icons.pin_drop_rounded
                                          : Icons.map_rounded,
                                      color: _pickedLocation != null
                                          ? JomlaColors.success
                                          : JomlaColors.oceanBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _pickedLocation != null
                                                ? 'تم تحديد موقع المحل عبر خرائط Google ✓'
                                                : 'تحديد موقع المحل عبر خرائط Google (اختياري)',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                              color: JomlaColors.navyDark,
                                            ),
                                          ),
                                          Text(
                                            _pickedLocation != null
                                                ? 'الإحداثيات: ${_pickedLocation!.coordsLabel}'
                                                : 'يساعد مندوب التوصيل على الوصول لمحلك بدقة عبر Google Maps',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: JomlaColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: _openMapPicker,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: JomlaColors.oceanBlue,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.add_location_alt_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _pickedLocation == null
                                            ? 'تحديد الموقع على الخريطة'
                                            : 'تعديل الموقع',
                                      ),
                                    ),
                                    if (_pickedLocation != null) ...[
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          launchUrl(
                                            Uri.parse(
                                                _pickedLocation!.googleMapsUrl),
                                            mode:
                                                LaunchMode.externalApplication,
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.open_in_new_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('معاينة في Google Maps'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () => setState(
                                            () => _pickedLocation = null),
                                        style: TextButton.styleFrom(
                                          foregroundColor: JomlaColors.danger,
                                        ),
                                        icon: const Icon(Icons.close_rounded,
                                            size: 16),
                                        label: const Text('إزالة'),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // STEP 2: Shipping Method
                    _StepHeader(
                      number: '2',
                      title: 'طريقة الشحن والتسليم',
                      icon: Icons.local_shipping_outlined,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _OptionTile(
                            selected: _deliveryMethod == 'delivery',
                            title: 'توصيل مجمّع للمحافظات',
                            subtitle:
                                'تجميع بضاعة كل المستودعات إلى $_selectedCity ($totalPacks وحدة)',
                            trailing: JodFormatter.format(
                              SupabaseConfig.calculateShippingFee(
                                deliveryMethod: 'delivery',
                                governorate: _selectedCity,
                                totalPacks: totalPacks,
                              ),
                            ),
                            icon: Icons.local_shipping_rounded,
                            onTap: () =>
                                setState(() => _deliveryMethod = 'delivery'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _OptionTile(
                            selected: _deliveryMethod == 'pickup',
                            title: 'استلام من المستودع مباشرة',
                            subtitle: 'استلام ذاتي من مستودعات التجار (Pickup)',
                            trailing: '0.000 د.أ (مجاني)',
                            icon: Icons.warehouse_rounded,
                            onTap: () =>
                                setState(() => _deliveryMethod = 'pickup'),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // STEP 3: Payment Methods
                    _StepHeader(
                      number: '3',
                      title: 'طريقة الدفع',
                      icon: Icons.payments_outlined,
                    ),
                    const SizedBox(height: 10),

                    // COD (< 500.000 JOD ONLY)
                    _PaymentOptionCard(
                      selected: _paymentMethod == 'cod',
                      enabled: codAllowed,
                      title: 'الدفع عند الاستلام (COD)',
                      subtitle: codAllowed
                          ? 'ادفع نقداً لمندوب التوصيل عند استلام البضاعة'
                          : 'غير متاح — الدفع عند الاستلام مفعّل فقط للطلبات الأقل من 500.000 د.أ',
                      icon: Icons.money_rounded,
                      onTap: () => setState(() => _paymentMethod = 'cod'),
                    ),
                    const SizedBox(height: 10),

                    // CliQ Instant Transfer
                    _PaymentOptionCard(
                      selected: _paymentMethod == 'cliq',
                      enabled: true,
                      title: 'تحويل فوري عبر كليك (CliQ)',
                      subtitle:
                          'حوّل على الاسم المستعار ${SupabaseConfig.cliqAlias} وارفع صورة الإيصال',
                      icon: Icons.account_balance_rounded,
                      onTap: () => setState(() => _paymentMethod = 'cliq'),
                      expandedContent: _paymentMethod == 'cliq'
                          ? Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: JomlaColors.iceTint,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'الاسم المستعار (CliQ Alias):',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    JomlaColors.textSecondary,
                                              ),
                                            ),
                                            Text(
                                              SupabaseConfig.cliqAlias,
                                              style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w900,
                                                color: JomlaColors.navyDark,
                                                letterSpacing: 1.2,
                                              ),
                                            ),
                                            Text(
                                              SupabaseConfig.cliqBankName,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color:
                                                    JomlaColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          Clipboard.setData(
                                            const ClipboardData(
                                              text: SupabaseConfig.cliqAlias,
                                            ),
                                          );
                                          JomlaToast.show(context, 'تم نسخ اسم كليك: JOMLAJO', type: JomlaToastType.info);
                                        },
                                        icon: const Icon(Icons.copy_rounded,
                                            size: 16),
                                        label: const Text('نسخ'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  if (_receiptBytes != null) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.memory(
                                        _receiptBytes!,
                                        height: 130,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'تم إرفاق الإيصال: ${_receiptFileName ?? "receipt.jpg"} ✓',
                                      style: const TextStyle(
                                        color: JomlaColors.success,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  ElevatedButton.icon(
                                    onPressed: _pickReceipt,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: JomlaColors.navyDark,
                                    ),
                                    icon: const Icon(Icons.receipt_long_rounded),
                                    label: Text(_receiptBytes == null
                                        ? 'رفع صورة إيصال كليك (إلزامي)'
                                        : 'تغيير صورة الإيصال'),
                                  ),
                                ],
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // Card (PayTabs Jordan / MEPS Hosted Checkout — PCI-DSS compliant)
                    _PaymentOptionCard(
                      selected: _paymentMethod == 'card',
                      enabled: true,
                      title: 'بطاقة ائتمانية / فيزا (PayTabs MEPS)',
                      subtitle:
                          'دفع إلكتروني آمن ومشفّر عبر بوابة PayTabs Jordan / MEPS',
                      icon: Icons.credit_card_rounded,
                      onTap: () => setState(() => _paymentMethod = 'card'),
                      expandedContent: _paymentMethod == 'card'
                          ? Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: JomlaColors.iceTint,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.verified_user_rounded,
                                      color: JomlaColors.oceanBlue),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'سيتم فتح صفحة الدفع الآمنة من PayTabs Jordan (MEPS) لإتمام الدفع ببطاقة Visa / Mastercard بدون حفظ أي بيانات بطاقة داخل التطبيق، وسيتم تأكيد طلبك تلقائياً فور نجاح الدفع.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: JomlaColors.navyDark,
                                        fontWeight: FontWeight.w600,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // Post-Dated Cheque (Mutual Agreement between Retailer & Wholesaler)
                    _PaymentOptionCard(
                      selected: _paymentMethod == 'cheque',
                      enabled: true,
                      title: 'شيك بنكي مؤجّل (باتفاق التاجر والعميل)',
                      subtitle:
                          'اقترح تاريخ استحقاق الشيك والبنك — يبدأ التجهيز فور موافقة التاجر وتُخصم العمولة بتاريخ الاستحقاق',
                      icon: Icons.fact_check_rounded,
                      onTap: () => setState(() => _paymentMethod = 'cheque'),
                      expandedContent: _paymentMethod == 'cheque'
                          ? Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: JomlaColors.iceTint,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'تفاصيل اتفاق الشيك المقترح للتاجر:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: JomlaColors.navyDark,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final days in [15, 30, 60, 90])
                                        ChoiceChip(
                                          label: Text('بعد $days يوم'),
                                          selected: _chequeDueDate
                                                  .difference(DateTime.now())
                                                  .inDays ==
                                              days,
                                          onSelected: (_) {
                                            setState(() {
                                              _chequeDueDate = DateTime.now()
                                                  .add(Duration(days: days));
                                            });
                                            _recheckChequeLocally();
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    onPressed: _pickChequeDueDate,
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.event_rounded,
                                        size: 18),
                                    label: Text(
                                      'تاريخ استحقاق الشيك: ${DateFormat('yyyy-MM-dd').format(_chequeDueDate)} (تغيير)',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  DropdownButtonFormField<String>(
                                    initialValue: _chequeBank,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'البنك المسحوب عليه الشيك',
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                    ),
                                    items: SupabaseConfig.jordanBanks
                                        .map((b) => DropdownMenuItem(
                                              value: b,
                                              child: Text(
                                                b,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ))
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _chequeBank = v);
                                        _recheckChequeLocally();
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _chequeNumberCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'رقم الشيك (اختياري الآن)',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _chequeNotesCtrl,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'ملاحظات الاتفاق للتاجر (اختياري)',
                                      hintText:
                                          'مثال: شيك باسم المستودع يُسلّم عند الاستلام',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    onPressed: _pickReceipt,
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.document_scanner_rounded,
                                        size: 18),
                                    label: Text(
                                      _receiptBytes == null
                                          ? 'رفع صورة الشيك للفحص الأمني (إلزامي)'
                                          : 'تم إرفاق وفحص الشيك ✓ (تغيير الصورة)',
                                    ),
                                  ),
                                  if (_verifyingCheque) ...[
                                    const SizedBox(height: 8),
                                    const Row(
                                      children: [
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'جاري فحص أصالة الشيك ومطابقة البنك والتاريخ وسطر MICR...',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (_chequeInspection != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: _chequeInspection!.isRejected
                                            ? JomlaColors.dangerSoft
                                            : _chequeInspection!.isVerified
                                                ? JomlaColors.successSoft
                                                : JomlaColors.warningSoft,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _chequeInspection!.isRejected
                                              ? JomlaColors.danger
                                              : _chequeInspection!.isVerified
                                                  ? JomlaColors.success
                                                  : JomlaColors.warning,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            '🛡️ فحص أصالة الشيك (${_chequeInspection!.score}%): ${_chequeInspection!.summaryAr}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: JomlaColors.navyDark,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          ..._chequeInspection!.checks.map(
                                            (c) => Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 2),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                    c.passed
                                                        ? Icons
                                                            .check_circle_rounded
                                                        : c.isWarning
                                                            ? Icons
                                                                .info_outline_rounded
                                                            : Icons
                                                                .cancel_rounded,
                                                    size: 14,
                                                    color: c.passed
                                                        ? JomlaColors.success
                                                        : c.isWarning
                                                            ? JomlaColors.warning
                                                            : JomlaColors.danger,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Expanded(
                                                    child: Text(
                                                      c.label,
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  const Text(
                                    'ملاحظة: يُرسل هذا العرض للتاجر للموافقة أو اقتراح تاريخ استحقاق بديل، ولا تُخصم عمولة المنصة إلا عند حلول تاريخ استحقاق الشيك المتفق عليه.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: JomlaColors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // Digital Wallets (Apple Pay / Google Pay) — rendered ONLY when enabled via env flags
                    // to comply with Apple App Store Guideline 2.1 (no broken/disabled placeholder buttons).
                    if (SupabaseConfig.enableApplePay ||
                        SupabaseConfig.enableGooglePay) ...[
                      const SizedBox(height: 10),
                      JomlaCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            if (SupabaseConfig.enableApplePay)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      setState(() => _paymentMethod = 'card'),
                                  icon: const Icon(Icons.apple, size: 20),
                                  label: const Text('Apple Pay'),
                                ),
                              ),
                            if (SupabaseConfig.enableApplePay &&
                                SupabaseConfig.enableGooglePay)
                              const SizedBox(width: 10),
                            if (SupabaseConfig.enableGooglePay)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      setState(() => _paymentMethod = 'card'),
                                  icon: const Icon(
                                      Icons.g_mobiledata_rounded,
                                      size: 24),
                                  label: const Text('Google Pay'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Discount Coupon Box
                    JomlaCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.local_offer_rounded,
                                  color: JomlaColors.oceanBlue, size: 19),
                              SizedBox(width: 8),
                              Text(
                                'لديك كود خصم؟',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _couponCtrl,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    hintText: 'أدخل كود الخصم (مثال: JOMLA15)',
                                    prefixIcon:
                                        Icon(Icons.confirmation_number_outlined),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: _checkingCoupon ? null : _applyCoupon,
                                child: _checkingCoupon
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('تطبيق'),
                              ),
                            ],
                          ),
                          if (_appliedCouponCode != null &&
                              _discountAmount > 0) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'كود $_appliedCouponCode فعّال: خصم -${JodFormatter.format(_discountAmount)} ✓',
                                    style: const TextStyle(
                                      color: JomlaColors.success,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _appliedCouponCode = null;
                                    _discountAmount = 0.000;
                                    _couponCtrl.clear();
                                  }),
                                  child: const Text('إزالة'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Order Splitting & Final Summary
                    JomlaCard(
                      color: JomlaColors.navyDark,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'ملخص تقسيم الطلب التلقائي على المستودعات',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...groups.map((g) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '• ${g.wholesalerName} (${g.items.length} أصناف)',
                                        style: const TextStyle(
                                          color: JomlaColors.iceBlue,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      JodFormatter.format(g.subtotal),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                          Divider(
                              color: Colors.white.withValues(alpha: 0.2),
                              height: 20),
                          _summaryLine('مجموع البضاعة',
                              JodFormatter.format(goodsSubtotal)),
                          const SizedBox(height: 4),
                          _summaryLine(
                              'أجرة التوصيل', JodFormatter.format(shippingFee)),
                          if (_discountAmount > 0) ...[
                            const SizedBox(height: 4),
                            _summaryLine(
                              'خصم الكوبون ($_appliedCouponCode)',
                              '- ${JodFormatter.format(_discountAmount)}',
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'الإجمالي الكلي للدفع',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                JodFormatter.format(grandTotal),
                                style: const TextStyle(
                                  color: JomlaColors.lightSky,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 22,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => _placeOrder(shippingFee, codAllowed),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: JomlaColors.skyBlue,
                                foregroundColor: JomlaColors.navyDark,
                                disabledBackgroundColor:
                                    JomlaColors.skyBlue.withValues(alpha: 0.78),
                                disabledForegroundColor: JomlaColors.navyDark,
                              ),
                              icon: busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: JomlaColors.navyDark,
                                      ),
                                    )
                                  : Icon(
                                      _paymentMethod == 'card'
                                          ? Icons.lock_rounded
                                          : Icons.check_circle_rounded,
                                    ),
                              label: Text(
                                busy
                                    ? 'جاري تأكيد وإرسال الطلب...'
                                    : _paymentMethod == 'card'
                                        ? 'الانتقال لبوابة الدفع الآمنة (MEPS)'
                                        : _paymentMethod == 'cliq'
                                            ? 'إرسال الطلب وإيصال كليك للمراجعة'
                                            : _paymentMethod == 'cheque'
                                                ? 'إرسال عرض الدفع بالشيك لموافقة التاجر'
                                                : 'تأكيد وإرسال طلب الجملة',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryLine(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 13.5,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _StepHeader extends StatelessWidget {
  final String number;
  final String title;
  final IconData icon;

  const _StepHeader({
    required this.number,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: JomlaColors.oceanBlue,
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, color: JomlaColors.oceanBlue, size: 20),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: JomlaColors.navyDark,
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final String trailing;
  final IconData icon;
  final VoidCallback onTap;

  const _OptionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return JomlaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      color: selected ? JomlaColors.iceTint : JomlaColors.surface,
      border: Border.all(
        color: selected ? JomlaColors.oceanBlue : JomlaColors.border,
        width: selected ? 2 : 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon,
                  color: selected ? JomlaColors.oceanBlue : JomlaColors.textMuted),
              const Spacer(),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? JomlaColors.oceanBlue : JomlaColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11.5,
              color: JomlaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trailing,
            style: const TextStyle(
              color: JomlaColors.oceanBlue,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionCard extends StatelessWidget {
  final bool selected;
  final bool enabled;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? expandedContent;

  const _PaymentOptionCard({
    required this.selected,
    required this.enabled,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.expandedContent,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: JomlaCard(
        onTap: enabled ? onTap : null,
        padding: const EdgeInsets.all(14),
        color: selected ? JomlaColors.surface : JomlaColors.surface,
        border: Border.all(
          color: selected ? JomlaColors.oceanBlue : JomlaColors.border,
          width: selected ? 2 : 1,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon,
                    color:
                        selected ? JomlaColors.oceanBlue : JomlaColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: JomlaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color:
                      selected ? JomlaColors.oceanBlue : JomlaColors.textMuted,
                ),
              ],
            ),
            ?expandedContent,
          ],
        ),
      ),
    );
  }
}
