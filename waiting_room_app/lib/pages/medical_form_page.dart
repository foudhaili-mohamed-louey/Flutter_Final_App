import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/client.dart';
import '../models/medical_form.dart';
import '../services/sqlite_service.dart';
import '../services/supabase_service.dart';
import '../services/pdf_service.dart';

class MedicalFormPage extends StatefulWidget {
  final Client client;

  const MedicalFormPage({super.key, required this.client});

  @override
  State<MedicalFormPage> createState() => _MedicalFormPageState();
}

class _MedicalFormPageState extends State<MedicalFormPage> {
  final _formKey = GlobalKey<FormState>();
  final SQLiteService _sqlite = SQLiteService();
  final SupabaseService _supabase = SupabaseService();

  // Form fields
  final TextEditingController _nameController = TextEditingController();
  String _bloodType = 'O+';
  final TextEditingController _allergieController = TextEditingController();
  DateTime? _dateOfBirth;

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    // Try local first
    final local = await _sqlite.getMedicalFormByClientId(widget.client.id);
    if (local != null) {
      _populateFromForm(local);
      return;
    }

    // Try Supabase
    try {
      final remote = await _supabase.getMedicalForm(widget.client.id);
      if (remote != null) _populateFromForm(remote);
    } catch (_) {}
  }

  void _populateFromForm(MedicalForm form) {
    _nameController.text = form.name;
    _bloodType = form.typeOfBlood ?? _bloodType;
    _allergieController.text = form.allergie ?? '';
    _dateOfBirth = form.dateDeNaissance;
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    final form = MedicalForm(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      typeOfBlood: _bloodType,
      allergie: _allergieController.text.trim(),
      dateDeNaissance: _dateOfBirth,
      clientId: widget.client.id,
    );

    try {
      // Save locally
      await _sqlite.insertMedicalForm(form);

      // Save remotely if possible (best-effort)
      try {
        await _supabase.upsertMedicalForm(form);
      } catch (e) {
        debugPrint('Supabase upsert failed: $e');
      }

      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Form submitted successfully')));

      // Show dialog with download option
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Saved'),
          content: const Text('The form was saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('download'),
              child: const Text('Download PDF Copy'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('close'),
              child: const Text('Close'),
            ),
          ],
        ),
      );

      if (choice == 'download') {
        final pdfBytes = await PdfService.generateMedicalFormPdf(form);
        final success = await PdfService.savePdfToDownloads(
            '${widget.client.name}_medical_form.pdf', pdfBytes);
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PDF saved to Downloads')));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Failed to save PDF')));
        }
      }

      setState(() => _loading = false);

      // Navigate back to client list
      Navigator.of(context).pop();
    } catch (e) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error saving form: $e')));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _allergieController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Medical Form')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _bloodType,
                decoration: const InputDecoration(labelText: 'Blood Type'),
                items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) => setState(() => _bloodType = v ?? _bloodType),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _allergieController,
                decoration: const InputDecoration(labelText: 'Allergie'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(_dateOfBirth == null
                        ? 'Date of Birth'
                        : DateFormat('yyyy-MM-dd').format(_dateOfBirth!)),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dateOfBirth ?? DateTime(1990, 1, 1),
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _dateOfBirth = picked);
                    },
                    child: const Text('Pick'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _submit,
                      child: const Text('Submit'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
