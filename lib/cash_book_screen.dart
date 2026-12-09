import 'package:flutter/material.dart';
import 'main.dart'; // To access AppColors

class CashBookScreen extends StatelessWidget {
  const CashBookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBreadcrumbs(context),
                  const SizedBox(height: 24),
                  _buildAccountsHighlight(),
                  const SizedBox(height: 24),
                  _buildReceiptsSection(context),
                  const SizedBox(height: 24),
                  _buildPaymentsSection(context),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 60, left: 16, right: 16, bottom: 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerDark, AppColors.primaryGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cashbook',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.limeGreen.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Financial Records',
                    style: TextStyle(color: AppColors.limeGreen, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {},
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.download_outlined, color: AppColors.limeGreen, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbs(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Row(
                children: const [
                  Text('Home', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold)),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: Colors.grey, size: 16),
                  SizedBox(width: 4),
                ],
              ),
            ),
            const Text('Cashbook', style: TextStyle(color: AppColors.textDark, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: const [
            Icon(Icons.circle, color: AppColors.primaryGreen, size: 8),
            SizedBox(width: 6),
            Text('Live sync', style: TextStyle(color: AppColors.primaryGreen, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        )
      ],
    );
  }

  Widget _buildAccountsHighlight() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.headerDark,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.headerDark.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: const [
                Icon(Icons.account_balance_wallet_outlined, color: AppColors.limeGreen, size: 24),
                SizedBox(width: 8),
                Text('Accounts Overview', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildAccountStat('Opening Balance', '₹ 1,20,000', Icons.login, Colors.blue.shade700, Colors.blue.shade50)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildAccountStat('Closing Balance', '₹ 1,40,000', Icons.logout, Colors.purple.shade700, Colors.purple.shade50)),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildAccountStat('Total Receipts', '₹ +50,000', Icons.arrow_downward, AppColors.primaryGreen, AppColors.lightGreenSurface)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildAccountStat('Total Payments', '₹ -30,000', Icons.arrow_upward, Colors.red.shade700, Colors.red.shade50)),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildAccountStat('Cash Remaining', '₹ 20,000', Icons.money, Colors.teal.shade700, Colors.teal.shade50)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildAccountStat('Bank Balance', '₹ 1,20,000', Icons.account_balance, Colors.indigo.shade700, Colors.indigo.shade50)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountStat(String title, String amount, IconData icon, Color iconColor, Color bgColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(amount, style: TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildReceiptsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: AppColors.headerDark, borderRadius: BorderRadius.circular(6)),
                  child: const Icon(Icons.arrow_downward, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 8),
                const Text('Recent Receipts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.headerDark)),
              ],
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const FullTransactionsScreen(title: 'All Receipts', themeColor: AppColors.headerDark, isReceipt: true)));
              },
              child: const Text('View all', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildTransactionCard(
          isReceipt: true,
          invoiceNo: 'R26-01',
          date: '15 Nov 2024',
          name: 'Prem Yerunkar (A-1204)',
          accountHead: 'Maintenance',
          method: 'Bank',
          amount: '₹ 8,450',
          themeColor: AppColors.headerDark,
        ),
        const SizedBox(height: 12),
        _buildTransactionCard(
          isReceipt: true,
          invoiceNo: 'R26-02',
          date: '14 Nov 2024',
          name: 'Sunita Deshmukh (B-702)',
          accountHead: 'Sinking Fund',
          method: 'UPI',
          amount: '₹ 2,000',
          themeColor: AppColors.headerDark,
        ),
      ],
    );
  }

  Widget _buildPaymentsSection(BuildContext context) {
    final Color dangerRedDark = Colors.red.shade900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: dangerRedDark, borderRadius: BorderRadius.circular(6)),
                  child: const Icon(Icons.arrow_upward, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 8),
                Text('Recent Payments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: dangerRedDark)),
              ],
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => FullTransactionsScreen(title: 'All Payments', themeColor: dangerRedDark, isReceipt: false)));
              },
              child: const Text('View all', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildTransactionCard(
          isReceipt: false,
          invoiceNo: 'P26-01',
          date: '15 Nov 2024',
          name: 'ABC Maintenance Services',
          accountHead: 'Repairs',
          method: 'Cash',
          amount: '₹ 4,500',
          themeColor: dangerRedDark,
        ),
        const SizedBox(height: 12),
        _buildTransactionCard(
          isReceipt: false,
          invoiceNo: 'P26-02',
          date: '12 Nov 2024',
          name: 'Rapid Electric Co.',
          accountHead: 'Electrical',
          method: 'Cheque',
          amount: '₹ 12,000',
          themeColor: dangerRedDark,
        ),
      ],
    );
  }

  Widget _buildTransactionCard({
    required bool isReceipt,
    required String invoiceNo,
    required String date,
    required String name,
    required String accountHead,
    required String method,
    required String amount,
    required Color themeColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: themeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(invoiceNo, style: TextStyle(color: themeColor, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    Text(date, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                Text(
                  '${isReceipt ? '+' : '-'} $amount',
                  style: TextStyle(
                    color: isReceipt ? AppColors.primaryGreen : themeColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.appBackground, shape: BoxShape.circle),
                  child: Icon(isReceipt ? Icons.person_outline : Icons.storefront, color: AppColors.textDark, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.account_balance_wallet_outlined, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(accountHead, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                          const SizedBox(width: 12),
                          Icon(Icons.payment, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(method, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --- Full Transactions Screen (View All) ---
class FullTransactionsScreen extends StatelessWidget {
  final String title;
  final Color themeColor;
  final bool isReceipt;

  const FullTransactionsScreen({
    super.key,
    required this.title,
    required this.themeColor,
    required this.isReceipt,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackground,
      appBar: AppBar(
        backgroundColor: themeColor,
        elevation: 0,
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            onPressed: () {},
            tooltip: 'Download Report',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: themeColor,
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search invoice, name, amount...',
                      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                  child: IconButton(
                    icon: const Icon(Icons.tune, color: Colors.white),
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: 8, // Dummy count
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _buildTransactionCard(
                  isReceipt: isReceipt,
                  invoiceNo: isReceipt ? 'R26-0${index + 1}' : 'P26-0${index + 1}',
                  date: '1${5 - index} Nov 2024',
                  name: isReceipt ? 'Member Name (A-${1000 + index})' : 'Vendor Service $index',
                  accountHead: isReceipt ? 'Maintenance' : 'Repairs',
                  method: index % 2 == 0 ? 'Bank' : 'Cash',
                  amount: isReceipt ? '₹ ${5000 + (index * 120)}' : '₹ ${1000 + (index * 300)}',
                  themeColor: themeColor,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard({
    required bool isReceipt,
    required String invoiceNo,
    required String date,
    required String name,
    required String accountHead,
    required String method,
    required String amount,
    required Color themeColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: themeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(invoiceNo, style: TextStyle(color: themeColor, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    Text(date, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                Text(
                  '${isReceipt ? '+' : '-'} $amount',
                  style: TextStyle(
                    color: isReceipt ? AppColors.primaryGreen : themeColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.appBackground, shape: BoxShape.circle),
                  child: Icon(isReceipt ? Icons.person_outline : Icons.storefront, color: AppColors.textDark, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textDark)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.account_balance_wallet_outlined, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(accountHead, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                          const SizedBox(width: 12),
                          Icon(Icons.payment, size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(method, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
