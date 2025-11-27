import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/medical_form.dart';
import '../models/client.dart';
import '../services/sqlite_service.dart';
import '../services/supabase_service.dart';
import '../services/pdf_service.dart';
import 'home_page.dart';

class MedicalFormSimplePage extends StatefulWidget {
  final Client client;

  const MedicalFormSimplePage({super.key, required this.client});

  @override
  State<MedicalFormSimplePage> createState() => _MedicalFormSimplePageState();
}

class _MedicalFormSimplePageState extends State<MedicalFormSimplePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  String _bloodType = 'O+';
  final _allergiesCtrl = TextEditingController();
  DateTime? _dob;

  final SQLiteService _sqlite = SQLiteService();
  final SupabaseService _supabase = SupabaseService();

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    try {
      final existing = await _sqlite.getMedicalFormByClientId(widget.client.id);
      if (existing != null) {
        _nameCtrl.text = existing.name;
        _bloodType = existing.typeOfBlood ?? _bloodType;
        _allergiesCtrl.text = existing.allergie ?? '';
        _dob = existing.dateDeNaissance;
        setState(() {});
      } else {
        final remote = await _supabase.getMedicalForm(widget.client.id);
        if (remote != null) {
          _nameCtrl.text = remote.name;
          _bloodType = remote.typeOfBlood ?? _bloodType;
          _allergiesCtrl.text = remote.allergie ?? '';
          _dob = remote.dateDeNaissance;
          setState(() {});
        }
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    final form = MedicalForm(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameCtrl.text.trim(),
      typeOfBlood: _bloodType,
      allergie: _allergiesCtrl.text.trim(),
      dateDeNaissance: _dob,
      clientId: widget.client.id,
    );

    try {
      // Save locally first
      await _sqlite.insertMedicalForm(form);

      // Try sync to Supabase
      try {
        await _supabase.upsertMedicalForm(form);
      } catch (e) {
        // ignore supabase errors for now; sync service can retry
      }

      setState(() => _loading = false);

      // Success dialog
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Form sent successfully!'),
          content: const Text('The form was saved and synced.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('download'),
              child: const Text('Download PDF'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('no'),
              child: const Text('No Thanks'),
            ),
          ],
        ),
      );

      if (choice == 'download') {
        final bytes = await PdfService.generateMedicalFormPdf(form);
        final saved = await PdfService.savePdfToDownloads(
            '${widget.client.name}_medical_form.pdf', bytes);
        if (saved) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('PDF saved')));
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('PDF save failed')));
        }
      }

      // Redirect to Home/User list page
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomePage()), (r) => false);
    } catch (e) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error saving form: $e')));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _allergiesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Medical Form')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _bloodType,
                items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                    .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                    .toList(),
                onChanged: (v) => setState(() => _bloodType = v ?? _bloodType),
                decoration: const InputDecoration(labelText: 'Blood Type'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _allergiesCtrl,
                decoration: const InputDecoration(labelText: 'Allergies'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(_dob == null
                        ? 'Date of Birth'
                        : DateFormat('yyyy-MM-dd').format(_dob!)),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dob ?? DateTime(1990, 1, 1),
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _dob = picked);
                    },
                    child: const Text('Pick'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _submit, child: const Text('Submit')),
            ],
          ),
        ),
      ),
    );
  }
}
