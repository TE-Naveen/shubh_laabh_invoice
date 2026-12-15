import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database/database_helper.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _loading = false;

  static const String _invoiceSequenceKey = 'next_invoice_number';

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _createBackup() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final db = await DatabaseHelper.instance.database;
      final prefs = await SharedPreferences.getInstance();

      final nextInvoiceNumber =
          prefs.getInt(_invoiceSequenceKey) ?? 1;

      final backupData = await db.transaction((txn) async {
        final customers = await txn.query('customers');
        final invoices = await txn.query('invoices');
        final invoiceItems = await txn.query('invoice_items');

        return {
          'formatVersion': 1,
          'createdAt': DateTime.now().toIso8601String(),
          'nextInvoiceNumber': nextInvoiceNumber,
          'customers': customers,
          'invoices': invoices,
          'invoiceItems': invoiceItems,
        };
      });

      final backupBytes = Uint8List.fromList(
        utf8.encode(
          const JsonEncoder.withIndent('  ').convert(backupData),
        ),
      );

      final fileName =
          'shubh_laabh_backup_${DateTime.now().year}'
          '${DateTime.now().month.toString().padLeft(2, '0')}'
          '${DateTime.now().day.toString().padLeft(2, '0')}.json';

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Save Invoice Database Backup',
        fileName: fileName,
        bytes: backupBytes,
      );

      if (savedFile != null) {
        _showMessage('Database backup saved successfully');
      }
    } catch (e) {
      _showMessage('Backup failed: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<Map<String, dynamic>> _readRows(
    dynamic value,
    String tableName,
  ) {
    if (value is! List) {
      throw FormatException('Invalid $tableName backup data');
    }

    return value.map((row) {
      if (row is! Map) {
        throw FormatException('Invalid row in $tableName');
      }

      return Map<String, dynamic>.from(row);
    }).toList();
  }

  Future<void> _restoreBackup() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final pickedFile = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (pickedFile == null) return;

      final fileBytes = await pickedFile.readAsBytes();

      final decoded = jsonDecode(utf8.decode(fileBytes));

      if (decoded is! Map) {
        throw const FormatException('Invalid backup file');
      }

      final backup = Map<String, dynamic>.from(decoded);

      if (backup['formatVersion'] != 1) {
        throw const FormatException(
          'Unsupported backup file version',
        );
      }

      final customers = _readRows(
        backup['customers'],
        'customers',
      );

      final invoices = _readRows(
        backup['invoices'],
        'invoices',
      );

      final invoiceItems = _readRows(
        backup['invoiceItems'],
        'invoice items',
      );

      final savedNextNumber =
          backup['nextInvoiceNumber'];

      if (savedNextNumber is! num ||
          savedNextNumber.toInt() < 1) {
        throw const FormatException(
          'Invalid invoice sequence in backup',
        );
      }

      // Check that every invoice refers to a backed-up customer.
      final customerPhones = customers
          .map((customer) => customer['phone']?.toString())
          .toSet();

      for (final invoice in invoices) {
        if (!customerPhones.contains(
          invoice['customer_phone']?.toString(),
        )) {
          throw const FormatException(
            'Backup contains an invoice with no matching customer',
          );
        }
      }

      // Check that every item refers to a backed-up invoice.
      final invoiceIds = invoices
          .map((invoice) => invoice['id']?.toString())
          .toSet();

      for (final item in invoiceItems) {
        if (!invoiceIds.contains(
          item['invoice_id']?.toString(),
        )) {
          throw const FormatException(
            'Backup contains an item with no matching invoice',
          );
        }
      }

      if (!mounted) return;

      final shouldRestore = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Restore Database?'),
            content: Text(
              'This backup contains:\n\n'
              '${customers.length} customers\n'
              '${invoices.length} invoices\n'
              '${invoiceItems.length} invoice items\n\n'
              'Your current customer and invoice records '
              'will be replaced. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: const Text('Restore'),
              ),
            ],
          );
        },
      );

      if (shouldRestore != true) return;

      final db = await DatabaseHelper.instance.database;

      await db.transaction((txn) async {
        // Delete in child-to-parent order.
        await txn.delete('invoice_items');
        await txn.delete('invoices');
        await txn.delete('customers');

        // Insert in parent-to-child order.
        for (final customer in customers) {
          await txn.insert('customers', customer);
        }

        for (final invoice in invoices) {
          await txn.insert('invoices', invoice);
        }

        for (final item in invoiceItems) {
          await txn.insert('invoice_items', item);
        }
      });

      // Keep invoice numbering ahead of every restored invoice.
      var maximumInvoiceNumber = 0;

      for (final invoice in invoices) {
        final number = invoice['invoice_sequence'];

        if (number is num &&
            number.toInt() > maximumInvoiceNumber) {
          maximumInvoiceNumber = number.toInt();
        }
      }

      final nextNumber = [
        savedNextNumber.toInt(),
        maximumInvoiceNumber + 1,
      ].reduce((a, b) => a > b ? a : b);

      final prefs = await SharedPreferences.getInstance();

      await prefs.setInt(
        _invoiceSequenceKey,
        nextNumber,
      );

      _showMessage(
        'Database restored successfully. '
        'Next invoice number: $nextNumber',
      );
    } catch (e) {
      _showMessage('Restore failed: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Restore'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.backup,
                    size: 42,
                    color: Colors.blue,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Backup Database',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Save all customers, invoices, invoice items '
                    'and invoice numbering into one backup file.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed:
                          _loading ? null : _createBackup,
                      icon: const Icon(Icons.download),
                      label: const Text('Create Backup'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.restore,
                    size: 42,
                    color: Colors.orange,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Restore Database',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Select a previously created backup file '
                    'to restore your customers and invoices. '
                    'Existing records will be replaced.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed:
                          _loading ? null : _restoreBackup,
                      icon: const Icon(Icons.upload),
                      label: const Text('Restore Backup'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: 24),
            const Center(
              child: CircularProgressIndicator(),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text('Please wait...'),
            ),
          ],
          const SizedBox(height: 20),
          const Text(
            'Important: Keep a copy of your backup file '
            'somewhere safe. Restoring replaces the records '
            'currently stored in this app.',
            style: TextStyle(color: Colors.red),
          ),
        ],
      ),
    );
  }
}