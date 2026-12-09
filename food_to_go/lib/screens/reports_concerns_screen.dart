import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_data.dart';
import '../models/food_stall.dart';

class ReportsConcernsScreen extends StatefulWidget {
  const ReportsConcernsScreen({super.key, required this.appData});

  final AppData appData;

  @override
  State<ReportsConcernsScreen> createState() => _ReportsConcernsScreenState();
}

class _ReportsConcernsScreenState extends State<ReportsConcernsScreen> {
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _type = 'Report';
  String? _selectedStallId;
  bool _loading = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_loading) return;
    final subject = _subjectController.text.trim();
    final description = _descriptionController.text.trim();

    if (subject.isEmpty || description.isEmpty) {
      _showMessage('Please complete the subject and description.');
      return;
    }

    setState(() => _loading = true);
    try {
      await widget.appData.submitFeedback(
        kind: _type,
        subject: subject,
        description: description,
        stallId: _selectedStallId,
      );
      if (!mounted) return;
      _subjectController.clear();
      _descriptionController.clear();
      _showMessage('Sent to the administrator.');
    } catch (error) {
      if (mounted) _showMessage('Unable to send feedback: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _callStall(FoodStall stall) async {
    final phone = stall.contactPhone.trim();

    if (phone.isEmpty) {
      _showMessage('This stall has no registered contact number.');
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);

    try {
      final launched = await launchUrl(uri);

      if (!launched && mounted) {
        _showMessage('Unable to open the phone application.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to start the call: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stalls = widget.appData.stalls;

    return Scaffold(
      appBar: AppBar(title: const Text('Reports & Concerns')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'How can we help?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Send feedback or let the Food to Go team '
            'know about a problem.',
          ),
          const SizedBox(height: 20),

          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'Report',
                label: Text('Report'),
                icon: Icon(Icons.flag_outlined),
              ),
              ButtonSegment(
                value: 'Concern',
                label: Text('Concern'),
                icon: Icon(Icons.message_outlined),
              ),
            ],
            selected: {_type},
            onSelectionChanged: _loading
                ? null
                : (selection) {
                    setState(() => _type = selection.first);
                  },
          ),

          const SizedBox(height: 18),

          DropdownButtonFormField<String>(
            initialValue: _selectedStallId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Related food stall (optional)',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String>(
                value: null,
                child: Text('General / Not applicable'),
              ),
              ...stalls.map(
                (stall) => DropdownMenuItem<String>(
                  value: stall.id,
                  child: Text(stall.name),
                ),
              ),
            ],
            onChanged: _loading
                ? null
                : (value) {
                    setState(() => _selectedStallId = value);
                  },
          ),

          const SizedBox(height: 14),

          TextField(
            controller: _subjectController,
            enabled: !_loading,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Subject',
              hintText: 'Enter your subject',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 14),

          TextField(
            controller: _descriptionController,
            enabled: !_loading,
            maxLength: 2000,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Explain your report or concern...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 18),

          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: const Icon(Icons.send),
            label: Text(_loading ? 'Sending…' : 'Submit $_type'),
          ),

          const SizedBox(height: 32),

          Text(
            'Call Stall Staff',
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          const Text('Contact a food stall directly for immediate assistance.'),

          const SizedBox(height: 12),

          if (stalls.isEmpty) const Text('No food stalls available.'),

          ...stalls.map(
            (stall) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.store)),
                title: Text(stall.name),
                subtitle: Text(
                  stall.contactPhone.isEmpty
                      ? 'No phone number registered'
                      : stall.contactPhone,
                ),
                trailing: IconButton(
                  tooltip: 'Call ${stall.name}',
                  icon: const Icon(Icons.call),
                  onPressed: stall.contactPhone.trim().isEmpty
                      ? null
                      : () => _callStall(stall),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
