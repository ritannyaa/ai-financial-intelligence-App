import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text.dart';
import '../services/api_service.dart';
import '../services/receipt_service.dart';
import '../providers/savings_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/glass_container.dart';
import '../widgets/glass_icon_button.dart';

class ReceiptScannerScreen extends StatefulWidget {
  const ReceiptScannerScreen({super.key});

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  File? _imageFile;
  bool _isProcessing = false;
  Map<String, dynamic>? _parsedResult;
  String? _errorMessage;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1200,
      );

      if (pickedFile != null && mounted) {
        setState(() {
          _imageFile = File(pickedFile.path);
          _parsedResult = null;
          _errorMessage = null;
        });
        await _processReceipt();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to open ${source == ImageSource.camera ? "camera" : "gallery"}: $e';
      });
    }
  }

  Future<void> _processReceipt() async {
    if (_imageFile == null) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final parsed = await ReceiptService.parseReceiptImage(_imageFile!);
      if (mounted) {
        setState(() {
          _parsedResult = parsed;
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _saveReceipt() async {
    if (_parsedResult == null) return;

    setState(() => _isProcessing = true);

    try {
      final result = await ReceiptService.saveReceipt(
        merchant: _parsedResult!['merchant'],
        amount: (_parsedResult!['amount'] as num).toDouble(),
        date: _parsedResult!['date'],
      );

      if (mounted) {
        context.read<TransactionProvider>().refresh();
        context.read<SavingsProvider>().fetchAll();

        final roundup = result['roundup'];
        final message = roundup != null && roundup['success'] == true
            ? 'Saved! +₹${roundup['saved']} to savings'
            : 'Saved successfully!';

        AppSnackBar.success(context, message);

        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        AppSnackBar.error(
            context, 'Save failed: ${e.toString().replaceAll('Exception: ', '')}');
      }
    }
  }

  void _reset() {
    setState(() {
      _imageFile = null;
      _parsedResult = null;
      _errorMessage = null;
    });
  }

  Future<void> _importStatement({required bool isPdf}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [isPdf ? 'pdf' : 'csv'],
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) return;

    final picked = result.files.single;
    final bytes = picked.bytes;
    if (bytes == null) {
      setState(() => _errorMessage = 'Could not read the selected file');
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );

    try {
      final response = isPdf
          ? await ApiService.importPdf(bytes, picked.name)
          : await ApiService.importCsv(bytes, picked.name);

      if (!mounted) return;
      Navigator.pop(context); // dismiss the loading spinner

      final imported = (response['imported'] ?? 0) as int;
      final duplicates = (response['duplicates_skipped'] ?? 0) as int;
      final failed = (response['failed'] ?? 0) as int;

      if (imported > 0) {
        context.read<TransactionProvider>().refresh();
      }

      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Import complete',
            style: TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Imported $imported transaction${imported == 1 ? '' : 's'}.'
            '${duplicates > 0 ? '\n$duplicates duplicate${duplicates == 1 ? '' : 's'} skipped.' : ''}'
            '${failed > 0 ? '\n$failed row${failed == 1 ? '' : 's'} could not be read.' : ''}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'OK',
                style: TextStyle(
                    color: AppColors.primary, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );

      if (imported > 0 && mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // dismiss the loading spinner
      setState(() {
        _errorMessage = e is ApiException ? e.message : 'Import failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGlow),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Spacing.lg, Spacing.md, Spacing.lg, Spacing.sm),
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      iconSize: 16,
                      onTap: () => Navigator.pop(context),
                    ),
                    Spacing.hMd,
                    const Text('Scan Receipt', style: AppText.h1),
                  ],
                ),
              ),
              Expanded(
                child: _isProcessing
                    ? _buildProcessing()
                    : _parsedResult != null
                        ? _buildResult()
                        : _buildInitial(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInitial() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          Container(
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
                  blurRadius: 24,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: const Icon(
              Icons.receipt_long,
              color: AppColors.textOnPrimary,
              size: 64,
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'Scan Your Receipt',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'AI will extract merchant, amount, and date automatically. Round-up savings applied instantly!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 40),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: GlassContainer(
              color: AppColors.error,
              borderRadius: Radii.mdAll,
              blurSigma: 12,
              tintOpacityStart: 0.14,
              tintOpacityEnd: 0.05,
              borderOpacity: 0.2,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                ],
              ),
              ),
            ),
          _ActionButton(
            icon: Icons.camera_alt,
            label: 'Take Photo',
            subtitle: 'Use camera to scan receipt',
            color: AppColors.primary,
            onTap: () => _pickImage(ImageSource.camera),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: Icons.photo_library,
            label: 'Choose from Gallery',
            subtitle: 'Upload existing photo',
            color: AppColors.info,
            onTap: () => _pickImage(ImageSource.gallery),
          ),
          const SizedBox(height: 28),
          Text(
            'OR IMPORT A FULL STATEMENT',
            style: AppText.label.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: Icons.table_chart_outlined,
            label: 'Import CSV',
            subtitle: 'Upload a bank statement (.csv)',
            color: AppColors.gold,
            onTap: () => _importStatement(isPdf: false),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: Icons.picture_as_pdf_outlined,
            label: 'Import PDF',
            subtitle: 'Upload a bank statement (.pdf)',
            color: AppColors.gold,
            onTap: () => _importStatement(isPdf: true),
          ),
          const SizedBox(height: 32),
          const GlassContainer(
            color: AppColors.warning,
            borderRadius: Radii.mdAll,
            blurSigma: 14,
            tintOpacityStart: 0.10,
            tintOpacityEnd: 0.03,
            borderOpacity: 0.14,
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome,
                        color: AppColors.warning, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Powered by Groq AI Vision',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Text('• AI reads image directly (no OCR needed)',
                    style: TextStyle(color: AppColors.textSecondary)),
                Text('• Extracts merchant, amount, date',
                    style: TextStyle(color: AppColors.textSecondary)),
                Text('• Auto-triggers round-up savings',
                    style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessing() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_imageFile != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                _imageFile!,
                width: 200,
                height: 200,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 32),
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 24),
          const Text(
            '🤖 AI reading receipt...',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Groq Vision AI',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
    final merchant = _parsedResult!['merchant'] as String;
    final amount = (_parsedResult!['amount'] as num).toDouble();
    final dateStr = _parsedResult!['date'] as String;
    final confidence = _parsedResult!['confidence'] as String? ?? 'medium';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_imageFile != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                _imageFile!,
                height: 200,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 24),
          GlassContainer(
            color: AppColors.primary,
            borderRadius: Radii.xlAll,
            blurSigma: 16,
            tintOpacityStart: 0.14,
            tintOpacityEnd: 0.05,
            borderOpacity: 0.3,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'AI Extracted',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    _ConfidenceBadge(confidence: confidence),
                  ],
                ),
                const SizedBox(height: 20),
                _ResultField(
                  icon: Icons.store,
                  label: 'Merchant',
                  value: merchant,
                ),
                const SizedBox(height: 16),
                _ResultField(
                  icon: Icons.currency_rupee,
                  label: 'Amount',
                  value: '₹${amount.toStringAsFixed(2)}',
                  isLarge: true,
                ),
                const SizedBox(height: 16),
                _ResultField(
                  icon: Icons.calendar_today,
                  label: 'Date',
                  value: dateStr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const GlassContainer(
            color: AppColors.primary,
            borderRadius: Radii.lgAll,
            blurSigma: 14,
            tintOpacityStart: 0.16,
            tintOpacityEnd: 0.05,
            borderOpacity: 0.2,
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.savings, color: Colors.white, size: 32),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Round-up will be applied',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Automatic savings from this purchase',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Try Again'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _saveReceipt,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.check, size: 20),
                  label: const Text(
                    'Save Receipt',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: GlassContainer(
        color: color,
        borderRadius: Radii.lgAll,
        blurSigma: 14,
        tintOpacityStart: 0.12,
        tintOpacityEnd: 0.04,
        borderOpacity: 0.2,
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios,
                color: AppColors.textSecondary, size: 16),
          ],
        ),
      ),
    );
  }
}

class _ResultField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLarge;

  const _ResultField({
    required this.icon,
    required this.label,
    required this.value,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: isLarge ? 24 : 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConfidenceBadge extends StatelessWidget {
  final String confidence;

  const _ConfidenceBadge({required this.confidence});

  Color get _color {
    switch (confidence) {
      case 'high': return AppColors.success;
      case 'medium': return AppColors.warning;
      case 'low': return AppColors.error;
      default: return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            confidence.toUpperCase(),
            style: TextStyle(
              color: _color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
