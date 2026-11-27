import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import '../models/diary_entry.dart';
import '../services/diary_storage.dart';
import '../services/location_service.dart';
import '../services/media_service.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final MediaService _media = MediaService();
  final LocationService _location = LocationService();
  final DiaryStorage _storage = DiaryStorage();
  final TextEditingController _captionController = TextEditingController();

  File? _imageFile;
  Position? _position;
  bool _isFetchingLocation = false;
  bool _isSaving = false;
  List<DiaryEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _loadEntries() async {
    final entries = await _storage.loadEntries();
    if (!mounted) return;
    setState(() => _entries = entries);
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _media.pickImage(source);
      if (file == null || !mounted) return;

      setState(() => _imageFile = file);
      _fetchLocation();
    } on MediaPermissionException catch (e) {
      _showSnack(
        e.message,
        isError: true,
        action: e.permanentlyDenied
            ? SnackBarAction(label: 'SETTINGS', onPressed: () => openAppSettings())
            : null,
      );
    } catch (e) {
      _showSnack('Could not open ${source == ImageSource.camera ? 'camera' : 'gallery'}: $e', isError: true);
    }
  }

  Future<void> _fetchLocation() async {
    if (_isFetchingLocation) return;
    setState(() => _isFetchingLocation = true);

    try {
      final position = await _location.getCurrentLocation();
      if (!mounted) return;
      setState(() => _position = position);
    } on LocationException catch (e) {
      _handleLocationProblem(e);
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  void _handleLocationProblem(LocationException e) {
    switch (e.problem) {
      case LocationProblem.serviceDisabled:
        _showSnack(
          e.message,
          isError: true,
          action: SnackBarAction(
            label: 'ENABLE GPS',
            onPressed: () => Geolocator.openLocationSettings(),
          ),
        );
      case LocationProblem.deniedForever:
        _showSnack(
          e.message,
          isError: true,
          action: SnackBarAction(
            label: 'SETTINGS',
            onPressed: () => Geolocator.openAppSettings(),
          ),
        );
      case LocationProblem.denied:
      case LocationProblem.timeout:
      case LocationProblem.unknown:
        _showSnack(e.message, isError: true);
    }
  }

  Future<void> _saveEntry() async {
    FocusScope.of(context).unfocus();
    final caption = _captionController.text.trim();

    if (_imageFile == null) {
      _showSnack('Take or pick a photo first.');
      return;
    }
    if (_position == null) {
      _showSnack('Fetch the GPS location first.');
      return;
    }
    if (caption.isEmpty) {
      _showSnack('Please write a caption.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final savedPath = await _media.saveToAppStorage(_imageFile!, id);
      final position = _position!;

      final entry = DiaryEntry(
        id: id,
        imagePath: savedPath,
        caption: caption,
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: position.altitude,
        accuracy: position.accuracy,
        timestamp: DateTime.now(),
      );

      if (!mounted) return;
      setState(() {
        _entries.insert(0, entry);
        _imageFile = null;
        _position = null;
        _captionController.clear();
      });
      await _storage.saveEntries(_entries);
      _showSnack('Entry saved to your diary!');
    } catch (e) {
      _showSnack('Could not save entry: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteEntry(DiaryEntry entry) async {
    setState(() => _entries.removeWhere((e) => e.id == entry.id));
    await _storage.saveEntries(_entries);
    await _media.deleteFile(entry.imagePath);
    _showSnack('"${entry.caption}" deleted');
  }

  void _showSnack(String message, {bool isError = false, SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade700 : null,
        duration: Duration(seconds: action != null ? 6 : 3),
        content: Text(message),
        action: action == null
            ? null
            : SnackBarAction(
                label: action.label,
                onPressed: action.onPressed,
                textColor: Colors.yellowAccent,
              ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('📷 Narxoz Photo Journal'),
        centerTitle: true,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: 1 + (_entries.isEmpty ? 1 : _entries.length),
              itemBuilder: (context, index) {
                if (index == 0) return _buildComposer();
                if (_entries.isEmpty) return _buildEmptyDiary();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _buildEntryTile(_entries[index - 1]),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPhotoPreview(),
        const SizedBox(height: 16),
        _buildLocationCard(),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.photo_camera),
                label: const Text('Take Photo'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Pick Gallery'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isFetchingLocation ? null : _fetchLocation,
          icon: const Icon(Icons.my_location),
          label: const Text('Fetch Current GPS Location'),
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
        const Divider(height: 40),

        TextField(
          controller: _captionController,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _saveEntry(),
          decoration: const InputDecoration(
            labelText: 'Caption',
            hintText: 'e.g. Campus Quad at Narxoz',
            prefixIcon: Icon(Icons.edit_note),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _isSaving ? null : _saveEntry,
            icon: _isSaving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save),
            label: const Text('SAVE ENTRY TO DIARY', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Icon(Icons.auto_stories, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              'Diary Entries (${_entries.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildPhotoPreview() {
    final scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Container(
          color: scheme.surfaceContainerHighest,
          child: _imageFile != null
              ? Image.file(_imageFile!, fit: BoxFit.cover)
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_camera_outlined, size: 72, color: scheme.outline),
                    const SizedBox(height: 8),
                    Text('No photo selected', style: TextStyle(color: scheme.outline)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildLocationCard() {
    final scheme = Theme.of(context).colorScheme;
    final position = _position;

    Widget content;
    if (_isFetchingLocation) {
      content = const Row(
        children: [
          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
          SizedBox(width: 16),
          Text('Getting GPS location...'),
        ],
      );
    } else if (position == null) {
      content = Row(
        children: [
          Icon(Icons.location_off_outlined, color: scheme.outline),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Location not fetched yet', style: TextStyle(color: scheme.outline)),
          ),
        ],
      );
    } else {
      content = Column(
        children: [
          _InfoRow(icon: Icons.place, label: 'Latitude', value: position.latitude.toStringAsFixed(6)),
          _InfoRow(icon: Icons.place_outlined, label: 'Longitude', value: position.longitude.toStringAsFixed(6)),
          _InfoRow(icon: Icons.terrain, label: 'Altitude', value: '${position.altitude.toStringAsFixed(1)} m'),
          _InfoRow(icon: Icons.gps_fixed, label: 'Accuracy', value: '± ${position.accuracy.toStringAsFixed(1)} m'),
          _InfoRow(
            icon: Icons.schedule,
            label: 'Timestamp',
            value: formatDateTime(position.timestamp.toLocal()),
          ),
        ],
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(16), child: content),
    );
  }

  Widget _buildEntryTile(DiaryEntry entry) {
    final scheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => _deleteEntry(entry),
      child: Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          contentPadding: const EdgeInsets.all(10),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(entry.imagePath),
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 64,
                height: 64,
                color: scheme.surfaceContainerHighest,
                child: Icon(Icons.broken_image_outlined, color: scheme.outline),
              ),
            ),
          ),
          title: Text(entry.caption, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('📍 ${entry.shortCoordinates}\n🕒 ${entry.formattedTime}'),
          ),
          isThreeLine: true,
          trailing: IconButton(
            tooltip: 'Delete entry',
            icon: Icon(Icons.delete_outline, color: scheme.error),
            onPressed: () => _deleteEntry(entry),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDiary() {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.photo_album_outlined, size: 64, color: scheme.outline),
          const SizedBox(height: 8),
          Text(
            'No entries yet.\nCapture your first moment above!',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.outline),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 90,
            child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontFamily: 'monospace'))),
        ],
      ),
    );
  }
}
