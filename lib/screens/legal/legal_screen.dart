import 'package:material_ui/material_ui.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/animated_containers.dart';

/// In-app Privacy Policy & Terms of Service (required by Apple App Store Guideline 5.1.1).
class LegalScreen extends StatelessWidget {
  final bool showTermsFirst;

  const LegalScreen({super.key, this.showTermsFirst = false});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: showTermsFirst ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('سياسة الخصوصية والشروط'),
          bottom: const TabBar(
            labelColor: JomlaColors.oceanBlue,
            indicatorColor: JomlaColors.oceanBlue,
            tabs: [
              Tab(text: 'سياسة الخصوصية'),
              Tab(text: 'الشروط والأحكام'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _LegalScrollBody(
              title: 'سياسة الخصوصية — منصة جُملة (Jomla.jo)',
              sections: const [
                (
                  '1. البيانات التي نجمعها',
                  'نجمع فقط البيانات الضرورية لتشغيل منصة التجارة بالجملة B2B داخل المملكة الأردنية الهاشمية: الاسم الكامل، البريد الإلكتروني، رقم الهاتف الأردني، اسم المحل أو المستودع، العنوان، وصورة رخصة المهن أو السجل التجاري للتحقق من الصفة التجارية، إضافةً إلى إيصالات التحويل البنكي (CliQ) عند اختيارها.'
                ),
                (
                  '2. استخدام البيانات وحمايتها',
                  'تُخزّن جميع البيانات بشكل مشفّر عبر خوادم Supabase المحمية بسياسات أمان على مستوى الصف (RLS). تُحفظ صور الرخص وإيصالات الدفع في مجلدات خاصة غير عامة ولا يمكن الوصول إليها إلا لصاحب الحساب وإدارة التوثيق عبر روابط مؤقتة موقّعة.'
                ),
                (
                  '3. عدم التتبع الإعلاني',
                  'تطبيق جُملة (Jomla.jo) لا يبيع بياناتك لأي طرف ثالث ولا يستخدم أدوات تتبع إعلاني عبر التطبيقات (No Cross-App Tracking).'
                ),
                (
                  '4. حقك في حذف الحساب نهائياً',
                  'يمكنك في أي وقت حذف حسابك وبياناتك الشخصية نهائياً من داخل التطبيق عبر قائمة "الحساب" ثم "حذف الحساب نهائياً"، كما يمكنك التواصل معنا عبر البريد الإلكتروني: ${SupabaseConfig.supportEmail}.'
                ),
              ],
            ),
            const _LegalScrollBody(
              title: 'الشروط والأحكام — منصة جُملة (Jomla.jo)',
              sections: [
                (
                  '1. طبيعة المنصة (B2B)',
                  'جُملة (Jomla.jo) هي منصة إلكترونية تربط أصحاب المحلات التجارية بمستودعات وتجار الجملة المعتمدين في الأردن لطلب البضائع المادية فقط.'
                ),
                (
                  '2. التوثيق وإظهار أسعار الجملة',
                  'تُحجب أسعار الجملة وإمكانية تقديم الطلبات لحين توثيق الحساب التجاري واعتماد رخصة المهن من قبل إدارة المنصة.'
                ),
                (
                  '3. الحد الأدنى للطلب والعمولة',
                  'يلتزم المشتري بالحد الأدنى للكمية (MOQ) لكل منتج والحد الأدنى لقيمة الطلب المحدد لكل تاجر جملة. تحتسب المنصة عمولة تشغيلية قدرها 5% من مستحقات تاجر الجملة عن كل طلب فرعي مكتمل.'
                ),
                (
                  '4. الشحن والدفع',
                  'يتوفر التوصيل المجمّع لجميع محافظات الأردن أو الاستلام المباشر من المستودع. الدفع عند الاستلام (COD) متاح للطلبات التي تقل عن 500.000 د.أ فقط، وتتوفر خيارات التحويل عبر CliQ والدفع بالبطاقة.'
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalScrollBody extends StatelessWidget {
  final String title;
  final List<(String, String)> sections;

  const _LegalScrollBody({required this.title, required this.sections});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: JomlaColors.navyDark,
                  ),
                ),
                const SizedBox(height: 14),
                ...sections.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: JomlaCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.$1,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: JomlaColors.oceanBlue,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.$2,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.65,
                              color: JomlaColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
