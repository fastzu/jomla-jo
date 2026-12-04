import 'dart:typed_data';
import '../../widgets/jomla_toast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../services/document_forensics_service.dart';
import '../../services/license_qr_service.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';

/// Dedicated screen for logged-in users to upload their Jordanian Business License,
/// auto-scan its QR code + validate expiry date, and receive instant verification.
class LicenseVerificationScreen extends StatefulWidget {
  const LicenseVerificationScreen({super.key});

  @override
  State<LicenseVerificationScreen> createState() =>
      _LicenseVerificationScreenState();
}

class _LicenseVerificationScreenState extends State<LicenseVerificationScreen> {
  Uint8List? _licenseBytes;
  String? _licenseFileName;
  LicenseQrScanResult? _qrResult;
  OfficialDocumentInspectionResult? _docForensics;
  DateTime? _expiryDate;
  final _qrManualCtrl = TextEditingController();
  final _licenseNumCtrl = TextEditingController();
  bool _scanning = false;
  String? _errorMsg;

  @override
  void dispose() {
    _qrManualCtrl.dispose();
    _licenseNumCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndScan(ImageSource source) async {
    setState(() {
      _errorMsg = null;
      _scanning = true;
    });
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 90);
      if (picked == null) {
        setState(() => _scanning = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final state = context.read<AppState>();
      final aiRes = await state.verifyDocumentViaAi(
        docType: 'commercial_registry',
        bytes: bytes,
      );
      final forensics = DocumentForensicsService.inspectOfficialDocument(
        bytes,
        serverAiResult: aiRes,
      );
      final scan = forensics.qrResult;

      if (!mounted) return;
      setState(() {
        _licenseBytes = bytes;
        _licenseFileName = picked.name;
        _qrResult = scan;
        _docForensics = forensics;
        if (scan.found && scan.rawQr != null) {
          _qrManualCtrl.text = scan.rawQr!;
        }
        final aiExpStr = aiRes?['expiry_date']?.toString();
        final aiExp = aiExpStr != null ? DateTime.tryParse(aiExpStr) : null;
        if (scan.extractedExpiryDate != null) {
          _expiryDate = scan.extractedExpiryDate;
        } else if (aiExp != null) {
          _expiryDate = aiExp;
        }
        final aiNum = aiRes?['license_number']?.toString();
        if (scan.extractedLicenseNumber != null) {
          _licenseNumCtrl.text = scan.extractedLicenseNumber!;
        } else if (aiNum != null && aiNum.trim().isNotEmpty) {
          _licenseNumCtrl.text = aiNum.trim();
        }
        _scanning = false;
      });
    } catch (_) {
      setState(() {
        _scanning = false;
        _errorMsg = 'تعذر قراءة الصورة المختارة. جرّب صورة أوضح.';
      });
    }
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime(now.year, 12, 31),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null) {
      setState(() => _expiryDate = picked);
    }
  }

  Future<void> _submitVerification() async {
    setState(() => _errorMsg = null);
    if (_licenseBytes == null || _licenseFileName == null) {
      setState(() => _errorMsg = 'يرجى رفع صورة رخصة المهن أولاً.');
      return;
    }
    if (_expiryDate == null) {
      setState(() =>
          _errorMsg = 'يرجى تحديد تاريخ انتهاء صلاحية الرخصة لإتمام التحقق.');
      return;
    }

    if (_docForensics?.tamperDetected == true) {
      setState(() => _errorMsg =
          _docForensics!.summaryAr);
      return;
    }

    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    if (_expiryDate!.isBefore(todayOnly)) {
      setState(() => _errorMsg =
          'رخصة المهن منتهية الصلاحية! يرجى رفع رخصة مهن سارية المفعول.');
      return;
    }

    final res = await context.read<AppState>().uploadAndVerifyLicense(
          licenseBytes: _licenseBytes!,
          licenseFileName: _licenseFileName!,
          licenseQrPayload: _qrManualCtrl.text.trim(),
          licenseExpiryDate: _expiryDate,
          licenseNumber: _licenseNumCtrl.text.trim(),
        );

    if (!mounted) return;
    if (res.error != null) {
      setState(() => _errorMsg = res.error);
      return;
    }

    JomlaToast.show(context, res.infoMessage ??
              (res.autoVerified
                  ? 'تم توثيق حسابك تلقائياً بنجاح!'
                  : 'تم حفظ صورة الرخصة بنجاح.'), type: res.autoVerified ? JomlaToastType.success : JomlaToastType.info, duration: const Duration(seconds: 5));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final isExpired = _expiryDate != null &&
        _expiryDate!.isBefore(DateTime(now.year, now.month, now.day));

    return Scaffold(
      appBar: AppBar(title: const Text('التوثيق التلقائي برمز QR الرخصة')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: JomlaCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.qr_code_scanner_rounded,
                          color: JomlaColors.oceanBlue, size: 28),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'توثيق فوري وتلقائي عبر QR رخصة المهن وتاريخ الصلاحية',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: JomlaColors.navyDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ارفع صورة واضحة لرخصة المهن الأردنية ليقرأ التطبيق رمز QR تلقائياً ويتحقق من صلاحيتها ويفتح لك أسعار الجملة فوراً.',
                    style: TextStyle(
                      fontSize: 13,
                      color: JomlaColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMsg != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: JomlaColors.dangerSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorMsg!,
                        style: const TextStyle(
                          color: JomlaColors.danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (_licenseBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        _licenseBytes!,
                        height: 180,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  if (_scanning)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text('جاري فحص رمز QR من صورة الرخصة...'),
                        ],
                      ),
                    ),

                  if (_docForensics != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _docForensics!.tamperDetected
                            ? JomlaColors.dangerSoft
                            : _docForensics!.isLikelyAuthentic
                                ? JomlaColors.successSoft
                                : JomlaColors.warningSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _docForensics!.tamperDetected
                              ? JomlaColors.danger
                              : _docForensics!.isLikelyAuthentic
                                  ? JomlaColors.success
                                  : JomlaColors.warning,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _docForensics!.tamperDetected
                                    ? Icons.gpp_bad_rounded
                                    : _docForensics!.isLikelyAuthentic
                                        ? Icons.verified_user_rounded
                                        : Icons.gpp_maybe_rounded,
                                color: _docForensics!.tamperDetected
                                    ? JomlaColors.danger
                                    : _docForensics!.isLikelyAuthentic
                                        ? JomlaColors.success
                                        : JomlaColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'تقرير فحص أصالة السجل التجاري / الرخصة (${_docForensics!.score}%)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                    color: JomlaColors.navyDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ..._docForensics!.checks.map(
                            (chk) => Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    chk.passed
                                        ? Icons.check_circle_rounded
                                        : chk.isWarning
                                            ? Icons.info_outline_rounded
                                            : Icons.cancel_rounded,
                                    size: 15,
                                    color: chk.passed
                                        ? JomlaColors.success
                                        : chk.isWarning
                                            ? JomlaColors.warning
                                            : JomlaColors.danger,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      chk.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: JomlaColors.navyDark,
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
                    const SizedBox(height: 12),
                  ] else if (_qrResult != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _qrResult!.found &&
                                _qrResult!.isOfficialJordanSource
                            ? JomlaColors.successSoft
                            : JomlaColors.warningSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _qrResult!.found &&
                                    _qrResult!.isOfficialJordanSource
                                ? Icons.verified_rounded
                                : Icons.qr_code_2_rounded,
                            color: _qrResult!.found &&
                                    _qrResult!.isOfficialJordanSource
                                ? JomlaColors.success
                                : JomlaColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _qrResult!.found
                                  ? (_qrResult!.isOfficialJordanSource
                                      ? 'تمت قراءة رمز QR رسمي من الرخصة بنجاح ✓'
                                      : 'تمت قراءة QR ولكن لم يُتعرّف على نطاق رسمي — سيتحول للمراجعة السريعة.')
                                  : 'لم يتم التقاط رمز QR تلقائياً من الصورة (جرّب صورة أقرب لرمز QR أو أدخل رابط QR أدناه).',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickAndScan(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('اختيار صورة الرخصة'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickAndScan(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('تصوير الرخصة'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _qrManualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'محتوى / رابط QR الرخصة (يُعبّأ تلقائياً)',
                      prefixIcon: Icon(Icons.qr_code_rounded),
                      hintText: 'https://...ammancity.gov.jo/...',
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _licenseNumCtrl,
                    decoration: const InputDecoration(
                      labelText: 'رقم الرخصة / السجل التجاري (اختياري)',
                      prefixIcon: Icon(Icons.numbers_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),

                  InkWell(
                    onTap: _pickExpiryDate,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'تاريخ انتهاء صلاحية الرخصة (إلزامي)',
                        prefixIcon: const Icon(Icons.event_available_rounded),
                        errorText: isExpired
                            ? 'تاريخ الرخصة منتهي! يرجى رفع رخصة سارية.'
                            : null,
                      ),
                      child: Text(
                        _expiryDate != null
                            ? DateFormat('yyyy-MM-dd').format(_expiryDate!)
                            : 'اضغط لاختيار تاريخ الانتهاء',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _expiryDate == null
                              ? JomlaColors.textMuted
                              : (isExpired
                                  ? JomlaColors.danger
                                  : JomlaColors.navyDark),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: state.isLoading ? null : _submitVerification,
                      icon: state.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.verified_user_rounded),
                      label: const Text('رفع الرخصة والتحقق التلقائي الآن'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
