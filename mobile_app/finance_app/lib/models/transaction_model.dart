class TransactionModel {
  final String id;
  final String rawText;
  final String source;
  final String timestamp;
  final bool processed;
  final String? fingerprint;

  const TransactionModel({
    required this.id,
    required this.rawText,
    required this.source,
    required this.timestamp,
    required this.processed,
    this.fingerprint,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id']?.toString() ?? '',
      rawText: json['raw_text']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      processed: json['processed'] == true,
      fingerprint: json['fingerprint']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'raw_text': rawText,
      'source': source,
      'timestamp': timestamp,
      'processed': processed,
      'fingerprint': fingerprint,
    };
  }

  String get formattedDate {
    try {
      return timestamp.substring(0, 10);
    } catch (_) {
      return timestamp;
    }
  }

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
