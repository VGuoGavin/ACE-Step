import 'package:flutter/material.dart';

class CreateChallengeScreen extends StatefulWidget {
  const CreateChallengeScreen({super.key});

  @override
  State<CreateChallengeScreen> createState() => _CreateChallengeScreenState();
}

class _CreateChallengeScreenState extends State<CreateChallengeScreen> {
  final _titleController = TextEditingController();
  final _rulesController = TextEditingController();
  final _prizeController = TextEditingController(text: '100');
  String _type = 'Running';
  String _distribution = 'Top 3';

  @override
  void dispose() {
    _titleController.dispose();
    _rulesController.dispose();
    _prizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final types = ['Running', 'Workout', 'Reading', 'Work'];
    return Scaffold(
      appBar: AppBar(title: const Text('Create Challenge')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: 'Challenge title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _type,
            items: types
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (value) => setState(() => _type = value ?? _type),
            decoration: const InputDecoration(
              labelText: 'Type',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _prizeController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Prize pool (USD)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _distribution,
            items: const [
              DropdownMenuItem(value: 'Top 3', child: Text('Top 3')),
              DropdownMenuItem(value: 'Top 10', child: Text('Top 10')),
              DropdownMenuItem(
                value: 'All qualifiers',
                child: Text('All qualifiers'),
              ),
            ],
            onChanged: (value) =>
                setState(() => _distribution = value ?? _distribution),
            decoration: const InputDecoration(
              labelText: 'Reward distribution',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rulesController,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Rules and qualification criteria',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Challenge published (demo flow).'),
                ),
              );
              Navigator.of(context).pop();
            },
            child: const Text('Publish challenge'),
          ),
        ],
      ),
    );
  }
}
