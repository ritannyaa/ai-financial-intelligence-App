class TransactionModel {
  final String id;
  final String rawText;
  final String source;
  final String timestamp;
  final String transactionDate;
  final bool processed;
  final String? fingerprint;
  final double? amount;
  final String? category;

  const TransactionModel({
    required this.id,
    required this.rawText,
    required this.source,
    required this.timestamp,
    required this.transactionDate,
    required this.processed,
    this.fingerprint,
    this.amount,
    this.category,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id']?.toString() ?? '',
      rawText: json['raw_text']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      transactionDate: json['transaction_date']?.toString() ?? '',
      processed: json['processed'] == true,
      fingerprint: json['fingerprint']?.toString(),
      amount: (json['amount'] as num?)?.toDouble(),
      category: json['category']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'raw_text': rawText,
      'source': source,
      'timestamp': timestamp,
      'transaction_date': transactionDate,
      'processed': processed,
      'fingerprint': fingerprint,
      'amount': amount,
      'category': category,
    };
  }

  String get formattedDate {
    try {
      return transactionDate.substring(0, 10);
    } catch (_) {
      return transactionDate;
    }
  }

  /// "Today" / "Yesterday" / the raw date — for compact activity rows.
  String get relativeDate {
    final parsed = DateTime.tryParse(transactionDate);
    if (parsed == null) return formattedDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return formattedDate;
  }

  String get formattedAmount =>
      amount != null ? '₹${amount!.toStringAsFixed(0)}' : '';

  String get displayName {
    if (rawText.isEmpty) return 'Unknown';
    return rawText[0].toUpperCase() + rawText.substring(1);
  }

  @override
  String toString() =>
      'Transaction(id: $id, merchant: $rawText, date: $formattedDate)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
