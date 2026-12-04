import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/animated_containers.dart';
import '../../widgets/jomla_toast.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final items = state.notifications;
    final companyInvites = state.pendingCompanyInvitesForMe;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات والعروض الخاصة'),
        actions: [
          if (state.unreadNotificationsCount > 0)
            TextButton.icon(
              onPressed: () => state.markAllNotificationsRead(),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('قراءة الكل'),
            ),
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'حذف جميع الإشعارات',
              onPressed: () async {
                final err = await state.deleteAllNotifications();
                if (!context.mounted) return;
                if (err != null) {
                  JomlaToast.error(context, err);
                } else {
                  JomlaToast.success(context, 'تم حذف جميع الإشعارات بنجاح.');
                }
              },
              icon: const Icon(
                Icons.delete_sweep_rounded,
                color: JomlaColors.danger,
              ),
            ),
        ],
      ),
      body: (items.isEmpty && companyInvites.isEmpty)
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 64,
                      color: JomlaColors.oceanBlue.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'لا توجد إشعارات حالياً',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ستصلك هنا وعلى هاتفك مباشرة كل العروض وكوبونات الخصم وتحديثات طلباتك.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: JomlaColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length + companyInvites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index < companyInvites.length) {
                  final inv = companyInvites[index];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 780),
                      child: JomlaCard(
                        color: JomlaColors.iceTint,
                        border: Border.all(
                          color: JomlaColors.oceanBlue,
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: JomlaColors.navyDark,
                                  child: Icon(Icons.local_shipping_rounded,
                                      color: JomlaColors.skyBlue),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '🚛 دعوة انضمام كسائق لشركة: ${inv.wholesalerName}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14.5,
                                          color: JomlaColors.navyDark,
                                        ),
                                      ),
                                      const Text(
                                        'عند القبول ستنضم لفريق توصيل الشركة وتفتح لك لوحة سائق الشاحنة لاستلام الطلبات وبث موقعك.',
                                        style: TextStyle(
                                          fontSize: 12,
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
                                  onPressed: () async {
                                    final err = await state
                                        .driverRespondCompanyInvite(
                                      linkId: inv.id,
                                      accept: true,
                                    );
                                    if (!context.mounted) return;
                                    if (err == null) {
                                      JomlaToast.success(
                                        context,
                                        'تم قبول الدعوة والانضمام لفريق ${inv.wholesalerName} ✓',
                                      );
                                    } else {
                                      JomlaToast.error(context, err);
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: JomlaColors.success,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.check_circle_rounded,
                                      size: 17),
                                  label: const Text('قبول الانضمام كسائق ✓'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final err = await state
                                        .driverRespondCompanyInvite(
                                      linkId: inv.id,
                                      accept: false,
                                    );
                                    if (!context.mounted) return;
                                    if (err == null) {
                                      JomlaToast.info(
                                          context, 'تم رفض دعوة الشركة.');
                                    } else {
                                      JomlaToast.error(context, err);
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: JomlaColors.danger,
                                  ),
                                  icon: const Icon(Icons.cancel_outlined,
                                      size: 17),
                                  label: const Text('رفض'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final n = items[index - companyInvites.length];
                final isDiscount = n.type == 'discount' ||
                    (n.couponCode != null && n.couponCode!.isNotEmpty);
                final color = isDiscount
                    ? JomlaColors.success
                    : n.type == 'order'
                        ? JomlaColors.oceanBlue
                        : n.type == 'wallet'
                            ? JomlaColors.warning
                            : JomlaColors.navyDark;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: JomlaCard(
                      onTap: () {
                        if (!n.isRead) {
                          state.markNotificationRead(n.id);
                        }
                      },
                      color: n.isRead
                          ? JomlaColors.surface
                          : JomlaColors.iceTint.withValues(alpha: 0.65),
                      border: Border.all(
                        color: n.isRead
                            ? JomlaColors.border
                            : color.withValues(alpha: 0.45),
                        width: n.isRead ? 1 : 1.5,
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: color.withValues(alpha: 0.14),
                            child: Icon(
                              isDiscount
                                  ? Icons.local_offer_rounded
                                  : n.type == 'order'
                                      ? Icons.local_shipping_rounded
                                      : n.type == 'wallet'
                                          ? Icons.account_balance_wallet_rounded
                                          : Icons.notifications_active_rounded,
                              color: color,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        n.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                          color: JomlaColors.navyDark,
                                        ),
                                      ),
                                    ),
                                    if (!n.isRead)
                                      Container(
                                        width: 9,
                                        height: 9,
                                        margin: const EdgeInsets.only(left: 6),
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: 'حذف الإشعار',
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(4),
                                      onPressed: () async {
                                        final err = await state
                                            .deleteNotification(n.id);
                                        if (!context.mounted) return;
                                        if (err != null) {
                                          JomlaToast.error(context, err);
                                        } else {
                                          JomlaToast.info(
                                              context, 'تم حذف الإشعار.');
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: JomlaColors.danger,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n.body,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: JomlaColors.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                                if (n.couponCode != null &&
                                    n.couponCode!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: JomlaColors.successSoft,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: JomlaColors.success,
                                          ),
                                        ),
                                        child: Text(
                                          'كود الخصم: ${n.couponCode}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: JomlaColors.navyDark,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          Clipboard.setData(
                                            ClipboardData(text: n.couponCode!),
                                          );
                                          JomlaToast.success(
                                            context,
                                            'تم نسخ كود الخصم (${n.couponCode}) — استخدمه عند إتمام الطلب!',
                                          );
                                        },
                                        icon: const Icon(Icons.copy_rounded,
                                            size: 15),
                                        label: const Text('نسخ الكود'),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  DateFormat('yyyy/MM/dd – HH:mm')
                                      .format(n.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: JomlaColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
