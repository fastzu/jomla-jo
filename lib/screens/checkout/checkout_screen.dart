import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jod_formatter.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import 'order_confirmation_screen.dart';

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

  // Card UI placeholders (PayTabs / MEPS ready)
  final _cardNumberCtrl = TextEditingController();
  final _cardExpiryCtrl = TextEditingController();
  final _cardCvvCtrl = TextEditingController();

  // CliQ transfer receipt
  Uint8List? _receiptBytes;
  String? _receiptFileName;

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
    _cardNumberCtrl.dispose();
    _cardExpiryCtrl.dispose();
    _cardCvvCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _receiptBytes = bytes;
      _receiptFileName = file.name;
    });
  }

  Future<void> _placeOrder(double shippingFee, bool codAllowed) async {
    if (!_formKey.currentState!.validate()) return;

    if (_paymentMethod == 'cod' && !codAllowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'الدفع عند الاستلام متاح فقط للطلبات الأقل من 500.000 د.أ. يرجى اختيار كليك أو البطاقة.'),
          backgroundColor: JomlaColors.danger,
        ),
      );
      return;
    }

    if (_paymentMethod == 'cliq' && _receiptBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('يرجى رفع صورة إيصال التحويل عبر كليك (CliQ) قبل تأكيد الطلب.'),
          backgroundColor: JomlaColors.warning,
        ),
      );
      return;
    }

    final state = context.read<AppState>();
    final createdOrder = await state.submitOrder(
      phone: _phoneCtrl.text.trim(),
      city: _selectedCity,
      address: _addressCtrl.text.trim(),
      deliveryMethod: _deliveryMethod,
      shippingFee: shippingFee,
      paymentMethod: _paymentMethod,
      receiptBytes: _receiptBytes,
      receiptFileName: _receiptFileName,
    );

    if (!mounted) return;
    if (createdOrder != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(order: createdOrder),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.statusMessage ?? 'تعذر إتمام الطلب'),
          backgroundColor: JomlaColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final groups = state.cartGroups;
    final totalPacks =
        groups.fold<int>(0, (sum, g) => sum + g.totalPacks);
    final shippingFee = SupabaseConfig.calculateShippingFee(
      deliveryMethod: _deliveryMethod,
      governorate: _selectedCity,
      totalPacks: totalPacks,
    );
    final goodsSubtotal = state.cartSubtotal;
    final grandTotal = JodFormatter.round3(goodsSubtotal + shippingFee);
    final codAllowed = grandTotal < SupabaseConfig.codMaxOrderAmount;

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
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                  'تم نسخ اسم كليك: JOMLAJO'),
                                            ),
                                          );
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

                    // Card (PayTabs / MEPS / Stripe ready) + Disabled Apple Pay & Google Pay
                    _PaymentOptionCard(
                      selected: _paymentMethod == 'card',
                      enabled: true,
                      title: 'بطاقة ائتمانية / فيزا (PayTabs MEPS)',
                      subtitle: 'واجهة دفع إلكتروني جاهزة للربط مع PayTabs / Stripe',
                      icon: Icons.credit_card_rounded,
                      onTap: () => setState(() => _paymentMethod = 'card'),
                      expandedContent: _paymentMethod == 'card'
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller: _cardNumberCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'رقم البطاقة (Visa / Mastercard)',
                                      hintText: '4532 •••• •••• ••••',
                                      prefixIcon: Icon(Icons.credit_card),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _cardExpiryCtrl,
                                          decoration: const InputDecoration(
                                            labelText: 'تاريخ الانتهاء',
                                            hintText: 'MM/YY',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _cardCvvCtrl,
                                          obscureText: true,
                                          decoration: const InputDecoration(
                                            labelText: 'رمز الأمان CVV',
                                            hintText: '***',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // Disabled Apple Pay & Google Pay (as explicitly requested)
                    JomlaCard(
                      color: JomlaColors.background,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 16, color: JomlaColors.textMuted),
                              SizedBox(width: 6),
                              Text(
                                'المحافظ الرقمية (معطّلة مؤقتاً لحين تفعيل حساب المطور ومفاتيح API)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: JomlaColors.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: null,
                                  icon: const Icon(Icons.apple, size: 20),
                                  label: const Text('Apple Pay (قريباً)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: null,
                                  icon: const Icon(
                                      Icons.g_mobiledata_rounded,
                                      size: 24),
                                  label: const Text('Google Pay (قريباً)'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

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
                              onPressed: state.isLoading
                                  ? null
                                  : () => _placeOrder(shippingFee, codAllowed),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: JomlaColors.skyBlue,
                                foregroundColor: JomlaColors.navyDark,
                              ),
                              icon: state.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: JomlaColors.navyDark,
                                      ),
                                    )
                                  : const Icon(Icons.check_circle_rounded),
                              label: const Text(
                                'تأكيد وإرسال طلب الجملة',
                                style: TextStyle(fontSize: 16),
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
