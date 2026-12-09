import 'package:flutter/material.dart';
import 'main.dart'; // To access AppColors

class EntryBookScreen extends StatelessWidget {
  const EntryBookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7F5),
        body: Column(
          children: [
            _buildHeader(context),
            Container(
              color: Colors.white,
              width: double.infinity,
              child: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.primaryGreen,
                unselectedLabelColor: AppColors.textMuted,
                indicatorColor: AppColors.primaryGreen,
                labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                unselectedLabelStyle: TextStyle(fontWeight: FontWeight.normal, fontSize: 14),
                tabs: [
                  Tab(text: 'Receipts'),
                  Tab(text: 'Payments'),
                  Tab(text: 'Self Transfer'),
                  Tab(text: 'Journal Entry'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildReceiptsTab(),
                  _buildPaymentsTab(),
                  _buildSelfTransferTab(),
                  _buildJournalEntryTab(),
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
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Entry Book',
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
                    'Financial Module • Admin access',
                    style: TextStyle(color: AppColors.limeGreen, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.menu_book_outlined, color: AppColors.limeGreen, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: R26-01'),
          const SizedBox(height: 16),
          _buildDatePicker('Date', '15 Nov 2024'),
          const SizedBox(height: 16),
          _buildCard('Receipt Information', [
            _buildTextField('Flat Number', hintText: 'e.g., A-1204'),
            const SizedBox(height: 12),
            _buildTextField('Member Name', hintText: 'e.g., Prem Yerunkar'),
          ]),
          const SizedBox(height: 16),
          _buildCard('Account Details', [
            _buildAccountHeadRow(),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 16, color: AppColors.primaryGreen),
                label: const Text('Add details', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _buildDropdown('Payment clearing method', ['Cash', 'Bank', 'UPI'], value: 'Bank'),
          const SizedBox(height: 16),
          _buildTextField('Note', hintText: 'Enter any remarks...', maxLines: 2),
          const SizedBox(height: 16),
          _buildTextField('Member Fine Details', hintText: 'Any applicable fines'),
          const SizedBox(height: 24),
          _buildTotalAmount('₹ 8,450.00'),
          const SizedBox(height: 24),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildPaymentsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: P26-01'),
          const SizedBox(height: 16),
          _buildDatePicker('Date', '15 Nov 2024'),
          const SizedBox(height: 16),
          _buildCard('Payment Information', [
            _buildTextField('Vendor Code', hintText: 'e.g., VEN-001'),
            const SizedBox(height: 12),
            _buildTextField('Vendor Name', hintText: 'e.g., Maintenance Services Pvt Ltd'),
          ]),
          const SizedBox(height: 16),
          _buildCard('Account Details', [
            _buildAccountHeadRow(),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 16, color: AppColors.primaryGreen),
                label: const Text('Add details', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold)),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _buildDropdown('Payment clearing method', ['Cash', 'Bank', 'Cheque'], value: 'Bank'),
          const SizedBox(height: 16),
          _buildTextField('Note', hintText: 'Enter any remarks...', maxLines: 2),
          const SizedBox(height: 16),
          _buildTextField('Member Fine Details', hintText: 'Any applicable fines'),
          const SizedBox(height: 24),
          _buildTotalAmount('₹ 12,000.00'),
          const SizedBox(height: 24),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildSelfTransferTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: ST-01'),
          const SizedBox(height: 16),
          _buildDatePicker('Date', '15 Nov 2024'),
          const SizedBox(height: 16),
          _buildCard('Transfer Details', [
            _buildDropdown('From', ['Cash', 'Bank', 'Petty Cash'], value: 'Bank'),
            const SizedBox(height: 12),
            _buildDropdown('To', ['Cash', 'Bank', 'Petty Cash'], value: 'Cash'),
            const SizedBox(height: 12),
            _buildTextField('Total Amount', hintText: '₹ 0.00'),
          ]),
          const SizedBox(height: 16),
          _buildTextField('Note', hintText: 'Reason for transfer...', maxLines: 2),
          const SizedBox(height: 24),
          _buildTotalAmount('₹ 5,000.00'),
          const SizedBox(height: 24),
          _buildActionButtons(),
        ],
      ),
    );
  }

  Widget _buildJournalEntryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopRow('Invoice: JE-01'),
          const SizedBox(height: 16),
          _buildDatePicker('Date', '15 Nov 2024'),
          const SizedBox(height: 16),
          _buildCard('Account Details', [
            _buildAccountHeadRow(),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            _buildAccountHeadRow(),
          ]),
          const SizedBox(height: 16),
          _buildTextField('Note', hintText: 'Enter journal narration...', maxLines: 2),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _buildTotalAmount('₹ 4,000.00', label: 'Debit Total')),
              const SizedBox(width: 16),
              Expanded(child: _buildTotalAmount('₹ 4,000.00', label: 'Credit Total')),
            ],
          ),
          const SizedBox(height: 24),
          _buildActionButtons(),
        ],
      ),
    );
  }

  // --- Reusable UI Components ---

  Widget _buildTopRow(String invoiceNo) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.lightGreenSurface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            invoiceNo,
            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryGreen),
          ),
        ),
        Row(
          children: [
            Container(
              decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), shape: BoxShape.circle, color: Colors.white),
              child: IconButton(
                icon: const Icon(Icons.download_outlined, color: AppColors.textDark, size: 20),
                onPressed: () {},
                tooltip: 'Download',
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), shape: BoxShape.circle, color: Colors.white),
              child: IconButton(
                icon: const Icon(Icons.history, color: AppColors.textDark, size: 20),
                onPressed: () {},
                tooltip: 'Recents',
              ),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textDark)),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildAccountHeadRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          flex: 3,
          child: _buildDropdown(null, ['Select Head', 'Maintenance', 'Sinking Fund', 'Repairs'], value: 'Select Head'),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: _buildTextField(null, hintText: 'Amount'),
        ),
        const SizedBox(width: 8),
        Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            icon: Icon(Icons.delete_outline, color: Colors.red.shade600),
            onPressed: () {},
          ),
        )
      ],
    );
  }

  Widget _buildDatePicker(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) _buildLabel(label),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(value, style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w500)),
              const Icon(Icons.calendar_today_outlined, color: Colors.grey, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(String? label, {String? hintText, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null && label.isNotEmpty) _buildLabel(label),
        TextField(
          maxLines: maxLines,
          style: const TextStyle(fontSize: 14, color: AppColors.textDark),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(String? label, List<String> items, {String? value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null && label.isNotEmpty) _buildLabel(label),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: Colors.white, // FIX FOR PURPLE BACKGROUND
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
              style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w500),
              items: items.map((String item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Text(item),
                );
              }).toList(),
              onChanged: (val) {},
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 2),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
    );
  }

  Widget _buildTotalAmount(String amount, {String label = 'Total Amount'}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightGreenSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(amount, style: const TextStyle(color: AppColors.primaryGreen, fontSize: 24, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: const Icon(Icons.check_circle_outline, size: 20),
            label: const Text('Save and Process Voucher', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightGreenSurface,
              foregroundColor: AppColors.primaryGreen,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Make new Entry', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
      ],
    );
  }
}
