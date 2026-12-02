import '../core/utils/jod_formatter.dart';
import 'order.dart';

class PayoutRequestModel {
  final String id;
  final String wholesalerId;
  final String wholesalerName;
  final double amount;
  final String bankName;
  final String accountHolderName;
  final String iban;
  final String? cliqAlias;
  final String status; // 'pending' | 'processing' | 'paid' | 'rejected'
  final String? bankReference;
  final String? adminNotes;
  final DateTime createdAt;
  final DateTime? processedAt;

  const PayoutRequestModel({
    required this.id,
    required this.wholesalerId,
    this.wholesalerName = '',
    required this.amount,
    required this.bankName,
    required this.accountHolderName,
    required this.iban,
    this.cliqAlias,
    required this.status,
    this.bankReference,
    this.adminNotes,
    required this.createdAt,
    this.processedAt,
  });

  String get statusLabelAr {
    switch (status) {
      case 'processing':
        return 'قيد التحويل البنكي';
      case 'paid':
        return 'تم التحويل للبنك ✓';
      case 'rejected':
        return 'مرفوض';
      default:
        return 'بانتظار التحويل من بنك الشركة';
    }
  }

  factory PayoutRequestModel.fromJson(Map<String, dynamic> json) {
    final prof = json['profiles'] as Map<String, dynamic>?;
    return PayoutRequestModel(
      id: json['id'] as String,
      wholesalerId: json['wholesaler_id'] as String,
      wholesalerName: (prof?['business_name'] ??
          prof?['full_name'] ??
          json['wholesaler_name'] ??
          'تاجر جملة') as String,
      amount: JodFormatter.round3(((json['amount'] ?? 0) as num).toDouble()),
      bankName: (json['bank_name'] ?? '') as String,
      accountHolderName: (json['account_holder_name'] ?? '') as String,
      iban: (json['iban'] ?? '') as String,
      cliqAlias: json['cliq_alias'] as String?,
      status: (json['status'] ?? 'pending') as String,
      bankReference: json['bank_reference'] as String?,
      adminNotes: json['admin_notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      processedAt: json['processed_at'] != null
          ? DateTime.tryParse(json['processed_at'].toString())
          : null,
    );
  }
}

class CommissionPaymentModel {
  final String id;
  final String wholesalerId;
  final String wholesalerName;
  final double amount;
  final String paymentMethod; // 'cliq' | 'card'
  final String? receiptUrl;
  final String status; // 'pending' | 'paid' | 'rejected'
  final String? adminNotes;
  final DateTime createdAt;
  final DateTime? verifiedAt;

  const CommissionPaymentModel({
    required this.id,
    required this.wholesalerId,
    this.wholesalerName = '',
    required this.amount,
    required this.paymentMethod,
    this.receiptUrl,
    required this.status,
    this.adminNotes,
    required this.createdAt,
    this.verifiedAt,
  });

  String get statusLabelAr {
    switch (status) {
      case 'paid':
        return 'تم تأكيد السداد ✓';
      case 'rejected':
        return 'مرفوض';
      default:
        return 'بانتظار مراجعة الإدارة';
    }
  }

  factory CommissionPaymentModel.fromJson(Map<String, dynamic> json) {
    final prof = json['profiles'] as Map<String, dynamic>?;
    return CommissionPaymentModel(
      id: json['id'] as String,
      wholesalerId: json['wholesaler_id'] as String,
      wholesalerName: (prof?['business_name'] ??
          prof?['full_name'] ??
          json['wholesaler_name'] ??
          'تاجر جملة') as String,
      amount: JodFormatter.round3(((json['amount'] ?? 0) as num).toDouble()),
      paymentMethod: (json['payment_method'] ?? 'cliq') as String,
      receiptUrl: json['receipt_url'] as String?,
      status: (json['status'] ?? 'pending') as String,
      adminNotes: json['admin_notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'].toString())
          : null,
    );
  }
}

enum WalletEntryType {
  electronicEarning, // + net payout held in company bank from Visa/CliQ paid order
  codCommissionDeducted, // - 5% platform fee owed from COD cash order
  bankPayout, // - withdrawal request to wholesaler's bank
  commissionSettlement, // + manual commission payment by wholesaler
}

class WalletLedgerEntry {
  final String id;
  final WalletEntryType type;
  final String title;
  final String subtitle;
  final double signedAmount;
  final String statusLabel;
  final DateTime createdAt;

  const WalletLedgerEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.signedAmount,
    required this.statusLabel,
    required this.createdAt,
  });
}

/// Authoritative 3-decimal JOD financial ledger summary for a wholesaler.
///
/// Business Rules:
/// - Visa / Electronic paid orders (`card` or `cliq` with `payment_status == 'paid'`):
///   Customer pays into the company's bank account; after 5% commission, the net
///   `wholesalerPayout` accrues to the wholesaler's wallet.
/// - Cash on Delivery (`cod`) orders:
///   Wholesaler receives cash directly; the 5% platform commission is AUTOMATICALLY
///   deducted from their electronic/Visa balance held in the company bank account.
/// - If electronic balance < COD commissions owed, `commissionDue > 0` and the
///   wholesaler sees the "Pay Commission" option to settle the difference.
class WalletSummary {
  final double electronicGross;
  final double electronicCommission;
  final double electronicNetEarnings;
  final double codGross;
  final double codCommissionOwed;
  final double codCommissionAutoDeducted;
  final double totalWithdrawnOrPending;
  final double totalCommissionPaid;
  final double pendingCommissionPayments;
  final double netBalance;
  final double withdrawableBalance;
  final double commissionDue;
  final List<WalletLedgerEntry> ledger;

  const WalletSummary({
    required this.electronicGross,
    required this.electronicCommission,
    required this.electronicNetEarnings,
    required this.codGross,
    required this.codCommissionOwed,
    required this.codCommissionAutoDeducted,
    required this.totalWithdrawnOrPending,
    required this.totalCommissionPaid,
    required this.pendingCommissionPayments,
    required this.netBalance,
    required this.withdrawableBalance,
    required this.commissionDue,
    required this.ledger,
  });

  factory WalletSummary.compute({
    required List<SubOrderModel> subOrders,
    required List<PayoutRequestModel> payouts,
    required List<CommissionPaymentModel> commissionPayments,
  }) {
    double electronicGross = 0.0;
    double electronicCommission = 0.0;
    double electronicNet = 0.0;
    double codGross = 0.0;
    double codCommission = 0.0;

    final entries = <WalletLedgerEntry>[];

    for (final s in subOrders) {
      if (s.parentOrderStatus == 'cancelled') continue;

      if ((s.paymentMethod == 'card' || s.paymentMethod == 'cliq') &&
          s.paymentStatus == 'paid') {
        electronicGross = JodFormatter.round3(electronicGross + s.subtotal);
        electronicCommission =
            JodFormatter.round3(electronicCommission + s.commissionAmount);
        electronicNet =
            JodFormatter.round3(electronicNet + s.wholesalerPayout);

        entries.add(WalletLedgerEntry(
          id: 'sub_elec_${s.id}',
          type: WalletEntryType.electronicEarning,
          title:
              'أرباح طلب إلكتروني (${s.paymentMethod == "card" ? "فيزا / MEPS" : "كليك"}) — ${s.shortCode}',
          subtitle:
              'المبيعات: ${JodFormatter.format(s.subtotal)} • عمولة 5%: ${JodFormatter.format(s.commissionAmount)}',
          signedAmount: s.wholesalerPayout,
          statusLabel: 'مودَع بحساب الشركة',
          createdAt: s.createdAt,
        ));
      } else if (s.paymentMethod == 'cod') {
        codGross = JodFormatter.round3(codGross + s.subtotal);
        codCommission = JodFormatter.round3(codCommission + s.commissionAmount);

        entries.add(WalletLedgerEntry(
          id: 'sub_cod_${s.id}',
          type: WalletEntryType.codCommissionDeducted,
          title: 'عمولة طلب كاش (COD 5%) — ${s.shortCode}',
          subtitle:
              'قيمة الطلب الكاش: ${JodFormatter.format(s.subtotal)} • تُقتطع تلقائياً من رصيد الفيزا أو تُسدّد للمنصة',
          signedAmount: -s.commissionAmount,
          statusLabel: 'عمولة مستحقة',
          createdAt: s.createdAt,
        ));
      }
    }

    double withdrawnOrPending = 0.0;
    for (final p in payouts) {
      if (p.status == 'pending' ||
          p.status == 'processing' ||
          p.status == 'paid') {
        withdrawnOrPending = JodFormatter.round3(withdrawnOrPending + p.amount);
      }
      entries.add(WalletLedgerEntry(
        id: 'payout_${p.id}',
        type: WalletEntryType.bankPayout,
        title: 'سحب أرباح بنكي — ${p.bankName}',
        subtitle:
            'IBAN: ${p.iban}${p.bankReference != null && p.bankReference!.isNotEmpty ? " • مرجع: ${p.bankReference}" : ""}',
        signedAmount: p.status == 'rejected' ? 0.0 : -p.amount,
        statusLabel: p.statusLabelAr,
        createdAt: p.createdAt,
      ));
    }

    double commissionPaid = 0.0;
    double pendingCommissions = 0.0;
    for (final c in commissionPayments) {
      if (c.status == 'paid') {
        commissionPaid = JodFormatter.round3(commissionPaid + c.amount);
      } else if (c.status == 'pending') {
        pendingCommissions = JodFormatter.round3(pendingCommissions + c.amount);
      }
      entries.add(WalletLedgerEntry(
        id: 'comm_${c.id}',
        type: WalletEntryType.commissionSettlement,
        title:
            'سداد عمولة للمنصة (${c.paymentMethod == "card" ? "فيزا" : "كليك"})',
        subtitle: c.adminNotes ?? 'تسوية عمولة طلبات الدفع عند الاستلام',
        signedAmount: c.status == 'paid' ? c.amount : 0.0,
        statusLabel: c.statusLabelAr,
        createdAt: c.createdAt,
      ));
    }

    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final autoDeducted = electronicNet >= codCommission
        ? codCommission
        : electronicNet;

    final net = JodFormatter.round3(
      electronicNet - codCommission - withdrawnOrPending + commissionPaid,
    );
    final withdrawable = net > 0 ? net : 0.000;
    final due = net < 0 ? JodFormatter.round3(-net) : 0.000;

    return WalletSummary(
      electronicGross: electronicGross,
      electronicCommission: electronicCommission,
      electronicNetEarnings: electronicNet,
      codGross: codGross,
      codCommissionOwed: codCommission,
      codCommissionAutoDeducted: JodFormatter.round3(autoDeducted),
      totalWithdrawnOrPending: withdrawnOrPending,
      totalCommissionPaid: commissionPaid,
      pendingCommissionPayments: pendingCommissions,
      netBalance: net,
      withdrawableBalance: withdrawable,
      commissionDue: due,
      ledger: entries,
    );
  }
}
