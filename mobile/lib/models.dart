// Models mirror frontend/src/types.ts. The backend sends Decimals as strings, so parse with _n().

double _n(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
String? _s(dynamic v) => v?.toString();

Map<String, double> _numMap(dynamic m) =>
    m is Map ? m.map((k, v) => MapEntry(k.toString(), _n(v))) : <String, double>{};

class Group {
  final int id;
  final String name;
  final double chitValue;
  final int durationMonths;
  final double monthlyAmount;
  final double commissionPct;
  final double commissionAmount; // commission % of chit value, taken in every auction
  final String startDate;
  final String status;
  final int enrolledCount;
  final int currentMonth;
  final double totalCollected;
  final double totalDue;
  /// installment per month: the auction share where one is recorded, else monthlyAmount
  final Map<String, double> monthAmounts;

  Group.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        name = j['name'],
        chitValue = _n(j['chit_value']),
        durationMonths = j['duration_months'],
        monthlyAmount = _n(j['monthly_amount']),
        commissionPct = _n(j['commission_pct']),
        commissionAmount = _n(j['commission_amount']),
        startDate = j['start_date'],
        status = j['status'],
        enrolledCount = j['enrolled_count'] ?? 0,
        currentMonth = j['current_month'] ?? 0,
        totalCollected = _n(j['total_collected']),
        totalDue = _n(j['total_due']),
        monthAmounts = _numMap(j['month_amounts']);

  bool get isActive => status == 'active';

  /// Installment for month m (lower in an auctioned month).
  double monthAmount(int m) => monthAmounts['$m'] ?? monthlyAmount;
}

class Member {
  final int id;
  final String? memberCode;
  final String name;
  final String? nameTa;
  final String phone;
  final String? address;
  final String? idDocType;
  final String? idDocNumber;
  final String? idDocFile;
  final String? photoFile;
  final bool chequeLeaf;
  final String? chequeNo;
  final String? referredBy;
  final bool isSelf; // the admin's own customer record
  final String? createdAt;
  final int tickets;
  final double totalDue;

  Member.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        memberCode = _s(j['member_code']),
        name = j['name'],
        nameTa = _s(j['name_ta']),
        phone = j['phone'],
        address = _s(j['address']),
        idDocType = _s(j['id_doc_type']),
        idDocNumber = _s(j['id_doc_number']),
        idDocFile = _s(j['id_doc_file']),
        photoFile = _s(j['photo_file']),
        chequeLeaf = j['cheque_leaf'] ?? false,
        chequeNo = _s(j['cheque_no']),
        referredBy = _s(j['referred_by']),
        createdAt = _s(j['created_at']),
        isSelf = j['is_self'] == true,
        tickets = j['tickets'] ?? 0,
        totalDue = _n(j['total_due']);
}

class Enrollment {
  final int id;
  final int groupId;
  final String groupName;
  final int memberId;
  final String memberName;
  final String? memberNameTa;
  final String? memberReferredBy;
  final String memberPhone;
  final int ticketNo;
  final String joinedOn;
  final double monthlyAmount;
  final int monthsElapsed;
  final double expected;
  final double totalPaid;
  final double due;
  final double advance; // paid ahead for coming months
  final double currentMonthPaid;
  final double currentMonthBalance;
  final List<Payment> payments;
  // statement only: group facts + one row per month
  final String? groupStartDate;
  final int? durationMonths;
  final List<MonthRow> monthRows;
  // set once this ticket has taken the chit in an auction
  final int? auctionId;
  final int? auctionMonth;
  final double? auctionAmount;
  final String? auctionDate;
  final double auctionCommission;
  final double auctionInstallment;
  final double auctionPaidBefore;
  final double auctionDeduction;
  final double auctionPayout;

  Enrollment.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        groupId = j['group_id'],
        groupName = j['group_name'],
        memberId = j['member_id'],
        memberName = j['member_name'],
        memberNameTa = _s(j['member_name_ta']),
        memberReferredBy = _s(j['member_referred_by']),
        memberPhone = j['member_phone'],
        ticketNo = j['ticket_no'],
        joinedOn = j['joined_on'],
        monthlyAmount = _n(j['monthly_amount']),
        monthsElapsed = j['months_elapsed'] ?? 0,
        expected = _n(j['expected']),
        totalPaid = _n(j['total_paid']),
        due = _n(j['due']),
        advance = _n(j['advance']),
        currentMonthPaid = _n(j['current_month_paid']),
        currentMonthBalance = _n(j['current_month_balance']),
        payments = (j['payments'] as List? ?? []).map((p) => Payment.fromJson(p)).toList(),
        groupStartDate = _s(j['group_start_date']),
        durationMonths = j['duration_months'],
        monthRows = (j['month_rows'] as List? ?? []).map((r) => MonthRow.fromJson(r)).toList(),
        auctionId = j['auction_id'],
        auctionMonth = j['auction_month'],
        auctionAmount = j['auction_amount'] == null ? null : _n(j['auction_amount']),
        auctionDate = _s(j['auction_date']),
        auctionCommission = _n(j['auction_commission']),
        auctionInstallment = _n(j['auction_installment']),
        auctionPaidBefore = _n(j['auction_paid_before']),
        auctionDeduction = _n(j['auction_deduction']),
        auctionPayout = _n(j['auction_payout']);
}

class Payment {
  final int id;
  final int enrollmentId;
  final int monthNo;
  final double amount;
  final String paidOn;
  final String mode;
  final String? receiptNo;
  final String? batchNo; // shared by the month rows of one collection
  final String? note;
  final int groupId;
  final String groupName;
  final int memberId;
  final String memberName;
  final String? memberNameTa;
  final String? memberReferredBy;
  final String memberPhone;
  final int ticketNo;

  Payment.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        enrollmentId = j['enrollment_id'],
        monthNo = j['month_no'],
        amount = _n(j['amount']),
        paidOn = j['paid_on'],
        mode = j['mode'],
        receiptNo = _s(j['receipt_no']),
        batchNo = _s(j['batch_no']),
        note = _s(j['note']),
        groupId = j['group_id'],
        groupName = j['group_name'],
        memberId = j['member_id'],
        memberName = j['member_name'],
        memberNameTa = _s(j['member_name_ta']),
        memberReferredBy = _s(j['member_referred_by']),
        memberPhone = j['member_phone'],
        ticketNo = j['ticket_no'];
}

class DashboardData {
  final int totalGroups;
  final int activeGroups;
  final int totalMembers;
  final double collectedToday;
  final double collectedThisMonth;
  final double totalDue;
  final List<Payment> recentPayments;

  DashboardData.fromJson(Map<String, dynamic> j)
      : totalGroups = j['total_groups'],
        activeGroups = j['active_groups'],
        totalMembers = j['total_members'],
        collectedToday = _n(j['collected_today']),
        collectedThisMonth = _n(j['collected_this_month']),
        totalDue = _n(j['total_due']),
        recentPayments = (j['recent_payments'] as List).map((p) => Payment.fromJson(p)).toList();
}

class LedgerRow {
  final int enrollmentId;
  final int ticketNo;
  final int memberId;
  final String memberName;
  final String? memberNameTa;
  final String? memberReferredBy;
  final Map<String, double> months;
  final double totalPaid;
  final double due;
  final double advance;
  final int? auctionMonth;
  final double? auctionAmount;

  LedgerRow.fromJson(Map<String, dynamic> j)
      : enrollmentId = j['enrollment_id'],
        ticketNo = j['ticket_no'],
        memberId = j['member_id'],
        memberName = j['member_name'],
        memberNameTa = _s(j['member_name_ta']),
        memberReferredBy = _s(j['member_referred_by']),
        months = _numMap(j['months']),
        totalPaid = _n(j['total_paid']),
        due = _n(j['due']),
        advance = _n(j['advance']),
        auctionMonth = j['auction_month'],
        auctionAmount = j['auction_amount'] == null ? null : _n(j['auction_amount']);
}

class Ledger {
  final Group group;
  final List<int> months;
  final int currentMonth;
  final List<LedgerRow> rows;
  final Map<String, double> monthTotals;

  Ledger.fromJson(Map<String, dynamic> j)
      : group = Group.fromJson(j['group']),
        months = (j['months'] as List).cast<int>(),
        currentMonth = j['current_month'],
        rows = (j['rows'] as List).map((r) => LedgerRow.fromJson(r)).toList(),
        monthTotals = _numMap(j['month_totals']);
}

class Statement {
  final Member member;
  final List<Enrollment> tickets;
  final double totalPaid;
  final double totalDue;

  Statement.fromJson(Map<String, dynamic> j)
      : member = Member.fromJson(j['member']),
        tickets = (j['tickets'] as List).map((t) => Enrollment.fromJson(t)).toList(),
        totalPaid = _n(j['total_paid']),
        totalDue = _n(j['total_due']);
}

class DuesReport {
  final List<Enrollment> items;
  final double totalDue;

  DuesReport.fromJson(Map<String, dynamic> j)
      : items = (j['items'] as List).map((e) => Enrollment.fromJson(e)).toList(),
        totalDue = _n(j['total_due']);
}

class CollectionsReport {
  final int count;
  final double total;
  final Map<String, double> byMode;
  final Map<String, double> byGroup;
  final Map<String, double> byDay;
  final List<Payment> payments;

  CollectionsReport.fromJson(Map<String, dynamic> j)
      : count = j['count'],
        total = _n(j['total']),
        byMode = _numMap(j['by_mode']),
        byGroup = _numMap(j['by_group']),
        byDay = _numMap(j['by_day']),
        payments = (j['payments'] as List).map((p) => Payment.fromJson(p)).toList();
}

class Auction {
  final int id;
  final int enrollmentId;
  final int ticketNo;
  final int memberId;
  final String memberName;
  final String? memberNameTa;
  final String? memberReferredBy;
  final int monthNo;
  final double amount;
  final double commission;
  final double totalAmount;
  final double installment;
  final double winnerDeduction;
  final double payout;
  final double discount;
  final String auctionDate;
  final String? note;

  Auction.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        enrollmentId = j['enrollment_id'],
        ticketNo = j['ticket_no'],
        memberId = j['member_id'],
        memberName = j['member_name'],
        memberNameTa = _s(j['member_name_ta']),
        memberReferredBy = _s(j['member_referred_by']),
        monthNo = j['month_no'],
        amount = _n(j['amount']),
        commission = _n(j['commission']),
        totalAmount = _n(j['total_amount']),
        installment = _n(j['installment']),
        winnerDeduction = _n(j['winner_deduction']),
        payout = _n(j['payout']),
        discount = _n(j['discount']),
        auctionDate = j['auction_date'],
        note = _s(j['note']);
}

/// One row of the agent's list: who has to pay how much.
class AgentDue {
  final int enrollmentId;
  final String memberName;
  final String? memberNameTa;
  final String? memberReferredBy;
  final String memberPhone;
  final String groupName;
  final int ticketNo;
  final double currentMonthBalance;
  final double due;

  AgentDue.fromJson(Map<String, dynamic> j)
      : enrollmentId = j['enrollment_id'],
        memberName = j['member_name'],
        memberNameTa = _s(j['member_name_ta']),
        memberReferredBy = _s(j['member_referred_by']),
        memberPhone = j['member_phone'],
        groupName = j['group_name'],
        ticketNo = j['ticket_no'],
        currentMonthBalance = _n(j['current_month_balance']),
        due = _n(j['due']);
}

class MonthRow {
  final int monthNo;
  final double amount;
  final double paid;
  final double balance;
  final bool isAuctionMonth;
  final bool wonHere;
  MonthRow.fromJson(Map<String, dynamic> j)
      : monthNo = j['month_no'],
        amount = _n(j['amount']),
        paid = _n(j['paid']),
        balance = _n(j['balance']),
        isAuctionMonth = j['is_auction_month'] == true,
        wonHere = j['won_here'] == true;
}

/// One line of My Balance history.
class FundItem {
  final String kind; // add | withdraw | commission | own_installment
  final int id;
  final String date;
  final double amount; // + in, − out
  final String title;
  final String detail;
  FundItem.fromJson(Map<String, dynamic> j)
      : kind = j['kind'],
        id = j['id'],
        date = j['date'],
        amount = _n(j['amount']),
        title = j['title'] ?? '',
        detail = j['detail'] ?? '';
}

/// My Balance = money added + commission − my installments − taken out.
class FundSummary {
  final double balance, added, withdrawn, commission, commissionPending, ownPaid;
  final String? selfName;
  final List<FundItem> history;
  FundSummary.fromJson(Map<String, dynamic> j)
      : balance = _n(j['balance']),
        added = _n(j['added']),
        withdrawn = _n(j['withdrawn']),
        commission = _n(j['commission']),
        commissionPending = _n(j['commission_pending']),
        ownPaid = _n(j['own_paid']),
        selfName = j['self_member'] == null ? null : j['self_member']['name'],
        history = (j['history'] as List? ?? []).map((h) => FundItem.fromJson(h)).toList();
}

List<T> listOf<T>(dynamic data, T Function(Map<String, dynamic>) f) =>
    (data as List).map((e) => f(e as Map<String, dynamic>)).toList();
