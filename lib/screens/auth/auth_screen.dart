import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/jomla_logo.dart';
import '../legal/legal_screen.dart';

class AuthScreen extends StatefulWidget {
  final bool initialRegister;

  const AuthScreen({super.key, this.initialRegister = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _isRegister;
  final _formKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  String _selectedRole = 'retailer'; // 'retailer' | 'wholesaler'
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _businessNameCtrl = TextEditingController();
  String _selectedCity = 'عمّان';
  final _addressCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _minOrderCtrl = TextEditingController(text: '100.000');

  Uint8List? _licenseBytes;
  String? _licenseFileName;
  bool _obscurePassword = true;
  bool _acceptedLegal = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialRegister;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _businessNameCtrl.dispose();
    _addressCtrl.dispose();
    _bioCtrl.dispose();
    _minOrderCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLicenseImage() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _licenseBytes = bytes;
      _licenseFileName = picked.name;
    });
  }

  Future<void> _submit() async {
    setState(() => _errorMsg = null);
    if (!_formKey.currentState!.validate()) return;

    final appState = context.read<AppState>();
    String? err;
    if (_isRegister) {
      if (_licenseBytes == null) {
        setState(() {
          _errorMsg =
              'يرجى رفع صورة رخصة المهن أو السجل التجاري لإتمام طلب التوثيق.';
        });
        return;
      }
      if (!_acceptedLegal) {
        setState(() {
          _errorMsg =
              'يرجى الموافقة على سياسة الخصوصية والشروط والأحكام للمتابعة.';
        });
        return;
      }
      err = await appState.registerAndOnboard(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
        role: _selectedRole,
        fullName: _fullNameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        businessName: _businessNameCtrl.text.trim(),
        city: _selectedCity,
        addressDetails: _addressCtrl.text.trim(),
        bio: _selectedRole == 'wholesaler' ? _bioCtrl.text.trim() : null,
        minOrderAmount: double.tryParse(_minOrderCtrl.text.trim()) ?? 0.000,
        licenseBytes: _licenseBytes,
        licenseFileName: _licenseFileName,
      );
    } else {
      err = await appState.signIn(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
      );
    }

    if (!mounted) return;
    if (err == 'EMAIL_CONFIRM_REQUIRED') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تم إنشاء الحساب وحفظ بياناتك في قاعدة البيانات! يرجى تفعيل الرابط المرسل لبريدك الإلكتروني ثم تسجيل الدخول.',
          ),
          backgroundColor: JomlaColors.oceanBlue,
          duration: Duration(seconds: 6),
        ),
      );
      setState(() => _isRegister = false);
      return;
    }
    if (err != null) {
      setState(() => _errorMsg = err);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isRegister
                ? 'تم إنشاء الحساب وإرسال الرخصة للتوثيق بنجاح! ستظهر أسعار الجملة فور اعتماد الإدارة.'
                : 'تم تسجيل الدخول بنجاح!',
          ),
          backgroundColor: JomlaColors.success,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الحساب والتوثيق التجاري'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: JomlaLogo(iconSize: 48, wordmarkWidth: 130),
                ),
                const SizedBox(height: 12),
                const Text(
                  'سوق الجملة الأردني B2B لأصحاب المحلات والمستودعات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: JomlaColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 20),

                // Mode Switcher Tabs
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: JomlaColors.iceTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SegmentButton(
                          label: 'تسجيل الدخول',
                          selected: !_isRegister,
                          onTap: () => setState(() => _isRegister = false),
                        ),
                      ),
                      Expanded(
                        child: _SegmentButton(
                          label: 'حساب جديد وتوثيق',
                          selected: _isRegister,
                          onTap: () => setState(() => _isRegister = true),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                JomlaCard(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_errorMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: JomlaColors.dangerSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: JomlaColors.danger.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline,
                                    color: JomlaColors.danger, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMsg!,
                                    style: const TextStyle(
                                      color: JomlaColors.danger,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        if (_isRegister) ...[
                          const Text(
                            'اختر نوع الحساب التجاري',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _RoleChoiceCard(
                                  title: 'صاحب محل',
                                  subtitle: 'مشتري (تجزئة)',
                                  icon: Icons.storefront_rounded,
                                  selected: _selectedRole == 'retailer',
                                  onTap: () => setState(
                                      () => _selectedRole = 'retailer'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _RoleChoiceCard(
                                  title: 'تاجر جملة',
                                  subtitle: 'بائع / مستودع + بروفايل',
                                  icon: Icons.warehouse_rounded,
                                  selected: _selectedRole == 'wholesaler',
                                  onTap: () => setState(
                                      () => _selectedRole = 'wholesaler'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],

                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'البريد الإلكتروني',
                            prefixIcon: Icon(Icons.email_outlined),
                            hintText: 'shop@example.jo',
                          ),
                          validator: (v) {
                            if (v == null || !v.contains('@')) {
                              return 'أدخل بريداً إلكترونياً صحيحاً';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'كلمة المرور',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(_obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.length < 6) {
                              return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                            }
                            return null;
                          },
                        ),

                        if (_isRegister) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _fullNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'الاسم الكامل للمالك / المسؤول',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'مطلوب'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'رقم الهاتف الأردني (واتساب)',
                              prefixIcon: Icon(Icons.phone_android_rounded),
                              hintText: '079XXXXXXX',
                              suffixText: '+962 🇯🇴',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().length < 9) {
                                return 'أدخل رقم هاتف أردني صحيح';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _businessNameCtrl,
                            decoration: InputDecoration(
                              labelText: _selectedRole == 'wholesaler'
                                  ? 'اسم المستودع / شركة الجملة'
                                  : 'اسم المحل / السوبرماركت',
                              prefixIcon: const Icon(Icons.business_rounded),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'مطلوب'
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
                                .map((c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ))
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
                              labelText: 'العنوان التفصيلي (المنطقة / الشارع)',
                              prefixIcon: Icon(Icons.location_on_outlined),
                              hintText: 'مثال: سحاب — المدينة الصناعية — هنقر 5',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'مطلوب'
                                : null,
                          ),
                          if (_selectedRole == 'wholesaler') ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _bioCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'نبذة عن مستودعك (تظهر في بروفايلك)',
                                prefixIcon: Icon(Icons.info_outline_rounded),
                                hintText:
                                    'مثال: استيراد مباشر للأدوات المنزلية منذ 2005',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _minOrderCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'الحد الأدنى للطلب من مستودعك (د.أ)',
                                prefixIcon: Icon(Icons.payments_outlined),
                                suffixText: 'د.أ',
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),

                          // Business License Upload
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: JomlaColors.iceTint,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: JomlaColors.oceanBlue
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.verified_user_outlined,
                                      color: JomlaColors.oceanBlue,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'صورة رخصة المهن / السجل التجاري (خاصة ومشفّرة)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                if (_licenseBytes != null) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.memory(
                                      _licenseBytes!,
                                      height: 130,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'تم اختيار الملف: ${_licenseFileName ?? "license.jpg"}',
                                    style: const TextStyle(
                                      color: JomlaColors.success,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                OutlinedButton.icon(
                                  onPressed: _pickLicenseImage,
                                  icon: const Icon(Icons.upload_file_rounded),
                                  label: Text(_licenseBytes == null
                                      ? 'رفع صورة الرخصة'
                                      : 'تغيير صورة الرخصة'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Apple Compliance: Privacy Policy & Terms Consent
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _acceptedLegal,
                            onChanged: (v) =>
                                setState(() => _acceptedLegal = v ?? false),
                            title: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  'أوافق على ',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const LegalScreen(),
                                    ),
                                  ),
                                  child: const Text(
                                    'سياسة الخصوصية',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: JomlaColors.oceanBlue,
                                      fontWeight: FontWeight.w800,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                                const Text(' و ', style: TextStyle(fontSize: 12.5)),
                                GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const LegalScreen(
                                          showTermsFirst: true),
                                    ),
                                  ),
                                  child: const Text(
                                    'الشروط والأحكام',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: JomlaColors.oceanBlue,
                                      fontWeight: FontWeight.w800,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: appState.isLoading ? null : _submit,
                            icon: appState.isLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(_isRegister
                                    ? Icons.how_to_reg_rounded
                                    : Icons.login_rounded),
                            label: Text(_isRegister
                                ? 'إرسال طلب التسجيل والتوثيق'
                                : 'دخول إلى جُملة'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                Center(
                  child: TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LegalScreen()),
                    ),
                    icon: const Icon(Icons.privacy_tip_outlined, size: 17),
                    label: const Text('سياسة الخصوصية والشروط والأحكام'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? JomlaColors.oceanBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : JomlaColors.navyDark,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? JomlaColors.iceTint : JomlaColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? JomlaColors.oceanBlue : JomlaColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: selected ? JomlaColors.oceanBlue : JomlaColors.textMuted,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: selected ? JomlaColors.navyDark : JomlaColors.textSecondary,
              ),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                color: JomlaColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
