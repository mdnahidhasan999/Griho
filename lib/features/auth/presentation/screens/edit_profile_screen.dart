// noinspection SpellCheckingInspection
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/design_system/widgets/griho_picker_field.dart';
import '../../../../core/services/firebase_storage_service.dart';
import '../../domain/entities/app_user.dart';
import '../providers/auth_provider.dart';

enum _PhotoTarget { avatar, nidFront, nidBack }

const List<String> _occupations = [
  'Student',
  'Service Holder',
  'Business',
  'Freelancer',
  'Housewife',
  'Retired',
  'Other',
];

class _PhotoSlot {
  _PhotoSlot({required this.initialUrl, this.existingUrl, this.existingBytes});

  final String? initialUrl;
  String? existingUrl;
  Uint8List? existingBytes;
  File? pendingFile;
  Uint8List? pendingBytes;

  bool get hasNewUpload => pendingFile != null || pendingBytes != null;

  bool get hasEffectiveChange {
    if (hasNewUpload) return true;
    return existingUrl != initialUrl;
  }

  ImageProvider? get imageProvider {
    if (pendingFile != null) return FileImage(pendingFile!);
    if (pendingBytes != null) return MemoryImage(pendingBytes!);
    if (existingBytes != null) return MemoryImage(existingBytes!);
    final url = existingUrl;
    if (url != null && url.startsWith('http')) return NetworkImage(url);
    return null;
  }

  void setPendingFile(File file) {
    pendingFile = file;
    pendingBytes = null;
    existingUrl = null;
    existingBytes = null;
  }

  void setPendingBytes(Uint8List bytes) {
    pendingBytes = bytes;
    pendingFile = null;
    existingUrl = null;
    existingBytes = null;
  }

  void clear() {
    pendingFile = null;
    pendingBytes = null;
    existingUrl = null;
    existingBytes = null;
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  final AppUser user;

  const EditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _storageService = FirebaseStorageService();

  late final TextEditingController _nameController;
  late final TextEditingController _nidController;

  DateTime? _dateOfBirth;
  String? _occupation;
  String? _gender;
  String? _maritalStatus;

  late final _PhotoSlot _avatarSlot;
  late final _PhotoSlot _nidFrontSlot;
  late final _PhotoSlot _nidBackSlot;

  bool _isSaving = false;
  _PhotoTarget? _processingTarget;

  bool get _isProcessingPhoto => _processingTarget != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name.trim());
    _nidController = TextEditingController(
      text: widget.user.nidNumber?.trim() ?? '',
    );

    _dateOfBirth = widget.user.dateOfBirth;
    _occupation = _normalizeOptional(widget.user.occupation);
    _gender = _normalizeOptional(widget.user.gender);
    _maritalStatus = _normalizeOptional(widget.user.maritalStatus);

    final initialPhotoUrl = _normalizeOptional(widget.user.photoUrl);
    _avatarSlot = _PhotoSlot(
      initialUrl: initialPhotoUrl,
      existingUrl: initialPhotoUrl,
      existingBytes: _decodeDataUrl(initialPhotoUrl),
    );

    final initialNidFrontUrl = _normalizeOptional(widget.user.nidFrontUrl);
    _nidFrontSlot = _PhotoSlot(
      initialUrl: initialNidFrontUrl,
      existingUrl: initialNidFrontUrl,
      existingBytes: _decodeDataUrl(initialNidFrontUrl),
    );

    final initialNidBackUrl = _normalizeOptional(widget.user.nidBackUrl);
    _nidBackSlot = _PhotoSlot(
      initialUrl: initialNidBackUrl,
      existingUrl: initialNidBackUrl,
      existingBytes: _decodeDataUrl(initialNidBackUrl),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nidController.dispose();
    super.dispose();
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  Uint8List? _decodeDataUrl(String? value) {
    if (value == null || !value.startsWith('data:image')) {
      return null;
    }
    final commaIndex = value.indexOf(',');
    if (commaIndex == -1) return null;
    try {
      return base64Decode(value.substring(commaIndex + 1));
    } catch (_) {
      return null;
    }
  }

  _PhotoSlot _slotForTarget(_PhotoTarget target) => switch (target) {
    _PhotoTarget.avatar => _avatarSlot,
    _PhotoTarget.nidFront => _nidFrontSlot,
    _PhotoTarget.nidBack => _nidBackSlot,
  };

  ImageProvider? _providerForTarget(_PhotoTarget target) =>
      _slotForTarget(target).imageProvider;

  String _titleForTarget(_PhotoTarget target) => switch (target) {
    _PhotoTarget.avatar => 'Profile Photo',
    _PhotoTarget.nidFront => 'NID Front Side',
    _PhotoTarget.nidBack => 'NID Back Side',
  };

  bool get _hasUnsavedChanges {
    final name = _nameController.text.trim();
    final nid = _nidController.text.trim();

    return _avatarSlot.hasEffectiveChange ||
        _nidFrontSlot.hasEffectiveChange ||
        _nidBackSlot.hasEffectiveChange ||
        name != widget.user.name.trim() ||
        nid != (widget.user.nidNumber?.trim() ?? '') ||
        !_sameDate(_dateOfBirth, widget.user.dateOfBirth) ||
        _occupation != _normalizeOptional(widget.user.occupation) ||
        _gender != _normalizeOptional(widget.user.gender) ||
        _maritalStatus != _normalizeOptional(widget.user.maritalStatus);
  }

  List<String> get _effectiveOccupations {
    if (_occupation != null && !_occupations.contains(_occupation)) {
      return [_occupation!, ..._occupations];
    }
    return _occupations;
  }

  Future<bool> _confirmDiscardChanges() async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'You have unsaved profile changes. Are you sure you want to leave?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return shouldDiscard ?? false;
  }

  Future<void> _pickDateOfBirth() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(1920);
    var initial =
        _dateOfBirth ?? DateTime(today.year - 25, today.month, today.day);
    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(today)) initial = today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: today,
      helpText: 'Select Date of Birth',
    );

    if (picked != null && mounted) {
      setState(() {
        _dateOfBirth = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  String _formatDob(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm/${date.year}';
  }

  Future<void> _viewFullPhoto(_PhotoTarget target) async {
    final provider = _providerForTarget(target);
    if (provider == null) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      _titleForTarget(target),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(
                      Iconsax.close_circle,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image(
                      image: provider,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPhotoOptions(_PhotoTarget target) async {
    if (_isSaving || _isProcessingPhoto) return;

    final hasPhoto = _providerForTarget(target) != null;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasPhoto)
                ListTile(
                  leading: const Icon(Iconsax.eye),
                  title: const Text('View full photo'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _viewFullPhoto(target);
                  },
                ),
              ListTile(
                leading: const Icon(Iconsax.gallery),
                title: Text(
                  hasPhoto ? 'Change from gallery' : 'Choose from gallery',
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickPhoto(target, ImageSource.gallery);
                },
              ),
              if (!kIsWeb)
                ListTile(
                  leading: const Icon(Iconsax.camera),
                  title: const Text('Take a photo'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickPhoto(target, ImageSource.camera);
                  },
                ),
              if (hasPhoto)
                ListTile(
                  leading: const Icon(Iconsax.trash),
                  title: const Text('Remove photo'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    setState(() {
                      _slotForTarget(target).clear();
                    });
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickPhoto(_PhotoTarget target, ImageSource source) async {
    if (_isSaving || _isProcessingPhoto) return;

    setState(() => _processingTarget = target);

    try {
      final isAvatar = target == _PhotoTarget.avatar;
      // Keep NID resolution higher so text and numbers stay crisp and readable.
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: isAvatar ? 800 : 1600,
        maxHeight: isAvatar ? 800 : 1600,
        imageQuality: isAvatar ? 85 : 90,
      );

      if (picked == null) return;

      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _slotForTarget(target).setPendingBytes(bytes);
        });
      } else {
        final file = File(picked.path);
        if (!mounted) return;
        setState(() {
          _slotForTarget(target).setPendingFile(file);
        });
      }
    } catch (error) {
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _processingTarget = null);
      }
    }
  }

  Future<String> _uploadNidImage({
    required String side,
    File? file,
    Uint8List? bytes,
  }) async {
    final fileName = 'nid_${side}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final storageRef = FirebaseStorage.instance.ref().child(
      'users/${widget.user.uid}/nid/$fileName',
    );
    final metadata = SettableMetadata(contentType: 'image/jpeg');

    final TaskSnapshot snap = file != null
        ? await storageRef.putFile(file, metadata)
        : await storageRef.putData(bytes!, metadata);

    return snap.ref.getDownloadURL();
  }

  Future<void> _safeDeleteStorageUrl(String? url) async {
    if (url == null || !url.contains('firebasestorage')) return;
    try {
      await _storageService.deleteFileByUrl(url);
    } catch (_) {
      // Best-effort storage cleanup; never fail a completed profile save.
    }
  }

  bool _sameDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Future<void> _saveProfile() async {
    if (_isSaving || _isProcessingPhoto) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_hasUnsavedChanges) {
      GrihoFeedback.showInfo(context, 'No changes to save.');
      Navigator.of(context).pop();
      return;
    }

    final name = _nameController.text.trim();
    final nid = _nidController.text.trim();

    setState(() => _isSaving = true);

    final uploadedUrls = <String>[];

    try {
      var finalPhotoUrl = _avatarSlot.existingUrl;
      var finalNidFrontUrl = _nidFrontSlot.existingUrl;
      var finalNidBackUrl = _nidBackSlot.existingUrl;

      if (_avatarSlot.hasNewUpload) {
        if (!kIsWeb && _avatarSlot.pendingFile != null) {
          finalPhotoUrl = await _storageService.uploadUserProfilePhoto(
            userId: widget.user.uid,
            imageFile: _avatarSlot.pendingFile!,
          );
        } else if (_avatarSlot.pendingBytes != null) {
          final fileName =
              'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
          final storageRef = FirebaseStorage.instance.ref().child(
            'users/${widget.user.uid}/profile/$fileName',
          );
          final snap = await storageRef.putData(
            _avatarSlot.pendingBytes!,
            SettableMetadata(contentType: 'image/jpeg'),
          );
          finalPhotoUrl = await snap.ref.getDownloadURL();
        }
        if (finalPhotoUrl != null) {
          uploadedUrls.add(finalPhotoUrl);
        }
      }

      if (_nidFrontSlot.hasNewUpload) {
        finalNidFrontUrl = await _uploadNidImage(
          side: 'front',
          file: _nidFrontSlot.pendingFile,
          bytes: _nidFrontSlot.pendingBytes,
        );
        uploadedUrls.add(finalNidFrontUrl);
      }

      if (_nidBackSlot.hasNewUpload) {
        finalNidBackUrl = await _uploadNidImage(
          side: 'back',
          file: _nidBackSlot.pendingFile,
          bytes: _nidBackSlot.pendingBytes,
        );
        uploadedUrls.add(finalNidBackUrl);
      }

      final dataSource = ref.read(userProfileDataSourceProvider);

      // Preserve verified email and phone unchanged.
      await dataSource.updateProfile(
        uid: widget.user.uid,
        publicId: widget.user.publicId,
        phoneNumber: widget.user.phoneNumber,
        name: name,
        email: widget.user.email,
        photoUrl: finalPhotoUrl,
        nidNumber: nid.isEmpty ? null : nid,
      );

      // Merge extended personal & NID verification fields into the user document.
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .set({
            'dateOfBirth': _dateOfBirth != null
                ? Timestamp.fromDate(_dateOfBirth!)
                : null,
            'occupation': _occupation,
            'gender': _gender,
            'maritalStatus': _maritalStatus,
            'nidFrontUrl': finalNidFrontUrl,
            'nidBackUrl': finalNidBackUrl,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      // Best-effort cleanup of replaced storage files.
      if (_avatarSlot.initialUrl != finalPhotoUrl) {
        await _safeDeleteStorageUrl(_avatarSlot.initialUrl);
      }
      if (_nidFrontSlot.initialUrl != finalNidFrontUrl) {
        await _safeDeleteStorageUrl(_nidFrontSlot.initialUrl);
      }
      if (_nidBackSlot.initialUrl != finalNidBackUrl) {
        await _safeDeleteStorageUrl(_nidBackSlot.initialUrl);
      }

      ref.invalidate(currentUserProfileProvider);

      if (!mounted) return;

      GrihoFeedback.showSuccess(context, 'Profile updated successfully.');
      Navigator.of(context).pop();
    } catch (error) {
      // Roll back newly uploaded files if saving fails.
      for (final url in uploadedUrls) {
        await _safeDeleteStorageUrl(url);
      }
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _cleanErrorMessage(Object error) {
    if (error is FirebaseException &&
        error.message != null &&
        error.message!.trim().isNotEmpty) {
      return error.message!.trim();
    }
    final message = error.toString();
    if (message.startsWith('Exception: ')) {
      return message.substring(11);
    }
    if (message.startsWith('Bad state: ')) {
      return message.substring(11);
    }
    return message;
  }

  void _copyToClipboard(String text, String label) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    Clipboard.setData(ClipboardData(text: trimmed));
    GrihoFeedback.showSuccess(context, '$label copied to clipboard.');
  }

  String _roleName(String? role) => switch (role) {
    'owner' => 'Property Owner',
    'tenant' => 'Tenant',
    'manager' => 'Property Manager',
    'caretaker' => 'Caretaker',
    'electrician' => 'Electrician',
    _ => 'Griho User',
  };

  String _initialLetter(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'U';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleName = _roleName(widget.user.defaultDashboard);
    final avatarProvider = _providerForTarget(_PhotoTarget.avatar);
    final nidFrontProvider = _providerForTarget(_PhotoTarget.nidFront);
    final nidBackProvider = _providerForTarget(_PhotoTarget.nidBack);
    final publicId = widget.user.publicId.trim();

    return PopScope(
      canPop: !_isSaving && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;
        final discard = await _confirmDiscardChanges();
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(title: const Text('Personal Information')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                // Profile Avatar Header
                Center(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: () => _showPhotoOptions(_PhotoTarget.avatar),
                            child: CircleAvatar(
                              radius: 46,
                              backgroundColor:
                                  theme.colorScheme.primaryContainer,
                              backgroundImage: avatarProvider,
                              onBackgroundImageError: avatarProvider != null
                                  ? (error, stackTrace) {}
                                  : null,
                              child: _processingTarget == _PhotoTarget.avatar
                                  ? const CircularProgressIndicator(
                                      strokeWidth: 2,
                                    )
                                  : avatarProvider == null
                                  ? ValueListenableBuilder<TextEditingValue>(
                                      valueListenable: _nameController,
                                      builder: (context, value, child) => Text(
                                        _initialLetter(value.text),
                                        style: TextStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w800,
                                          color: theme
                                              .colorScheme
                                              .onPrimaryContainer,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Material(
                              color: theme.colorScheme.primary,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () =>
                                    _showPhotoOptions(_PhotoTarget.avatar),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Icon(
                                    Iconsax.camera,
                                    size: 18,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          roleName,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 1. Personal Information
                GrihoSectionCard(
                  title: 'Personal Information',
                  subtitle: 'Details as per your National ID (NID)',
                  icon: Iconsax.user,
                  children: [
                    GrihoTextField(
                      controller: _nameController,
                      label: 'Name (As per NID)',
                      hint: 'Enter your full name',
                      prefixIcon: Iconsax.personalcard,
                      textCapitalization: TextCapitalization.words,
                      enabled: !_isSaving,
                      textInputAction: TextInputAction.next,
                      validator: GrihoValidators.name,
                    ),
                    const SizedBox(height: 16),
                    GrihoTextField(
                      controller: _nidController,
                      label: 'Your NID Number',
                      hint: '10, 13 or 17 digits (Optional)',
                      prefixIcon: Iconsax.card,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      maxLength: 17,
                      counterText: '',
                      validator: GrihoValidators.optionalNid,
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _isSaving ? null : _pickDateOfBirth,
                      child: InputDecorator(
                        isEmpty: _dateOfBirth == null,
                        decoration: const InputDecoration(
                          labelText: 'Date of Birth (DD/MM/YYYY)',
                          prefixIcon: Icon(
                            Iconsax.calendar_1,
                            color: GrihoColors.emerald,
                            size: 20,
                          ),
                          suffixIcon: Icon(Iconsax.calendar, size: 18),
                        ),
                        child: _dateOfBirth == null
                            ? const SizedBox.shrink()
                            : Text(
                                _formatDob(_dateOfBirth!),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GrihoPickerField<String>(
                      label: 'Select Occupation',
                      hint: 'Choose your occupation',
                      sheetTitle: 'Select Occupation',
                      searchHint: 'Search occupation...',
                      icon: Iconsax.briefcase,
                      items: _effectiveOccupations,
                      value: _occupation,
                      enabled: !_isSaving,
                      itemTitle: (item) => item,
                      onChanged: (val) => setState(() => _occupation = val),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Gender',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _RadioOptionCard(
                            label: 'Male',
                            selected: _gender == 'Male',
                            enabled: !_isSaving,
                            onTap: () => setState(() => _gender = 'Male'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _RadioOptionCard(
                            label: 'Female',
                            selected: _gender == 'Female',
                            enabled: !_isSaving,
                            onTap: () => setState(() => _gender = 'Female'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Marital Status',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _RadioOptionCard(
                            label: 'Married',
                            selected: _maritalStatus == 'Married',
                            enabled: !_isSaving,
                            onTap: () =>
                                setState(() => _maritalStatus = 'Married'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _RadioOptionCard(
                            label: 'Unmarried',
                            selected: _maritalStatus == 'Unmarried',
                            enabled: !_isSaving,
                            onTap: () =>
                                setState(() => _maritalStatus = 'Unmarried'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 2. Upload NID Photo
                GrihoSectionCard(
                  title: 'Upload NID Photo',
                  subtitle: 'Tap a card to view or upload clear NID photos',
                  icon: Iconsax.camera,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _NidPhotoBox(
                            label: 'Your NID Front Side',
                            imageProvider: nidFrontProvider,
                            isLoading:
                                _processingTarget == _PhotoTarget.nidFront,
                            enabled: !_isSaving && !_isProcessingPhoto,
                            onTap: () =>
                                _showPhotoOptions(_PhotoTarget.nidFront),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _NidPhotoBox(
                            label: 'Your NID Back Side',
                            imageProvider: nidBackProvider,
                            isLoading:
                                _processingTarget == _PhotoTarget.nidBack,
                            enabled: !_isSaving && !_isProcessingPhoto,
                            onTap: () =>
                                _showPhotoOptions(_PhotoTarget.nidBack),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 3. Account & Security (All 3 Permanently Locked)
                GrihoSectionCard(
                  title: 'Account & Security',
                  subtitle: 'Verified credentials cannot be modified',
                  icon: Iconsax.shield_tick,
                  children: [
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Griho Public ID',
                        prefixIcon: const Icon(
                          Iconsax.finger_scan,
                          color: GrihoColors.emerald,
                          size: 20,
                        ),
                        suffixIcon: publicId.isNotEmpty
                            ? IconButton(
                                tooltip: 'Copy ID',
                                icon: const Icon(Iconsax.copy, size: 19),
                                onPressed: () =>
                                    _copyToClipboard(publicId, 'Griho ID'),
                              )
                            : null,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                      ),
                      child: Text(
                        publicId.isNotEmpty ? publicId : 'Not assigned',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Email Address (Verified)',
                        prefixIcon: const Icon(
                          Iconsax.sms,
                          color: GrihoColors.emerald,
                          size: 20,
                        ),
                        suffixIcon: Icon(
                          Iconsax.lock,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                      ),
                      child: Text(
                        widget.user.email?.trim().isNotEmpty == true
                            ? widget.user.email!.trim()
                            : 'No email linked',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: const Icon(
                          Iconsax.call,
                          color: GrihoColors.emerald,
                          size: 20,
                        ),
                        suffixIcon: Icon(
                          Iconsax.lock,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                      ),
                      child: Text(
                        widget.user.phoneNumber?.trim().isNotEmpty == true
                            ? widget.user.phoneNumber!.trim()
                            : 'No phone linked',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                GrihoPrimaryButton(
                  label: _isSaving ? 'Saving Changes...' : 'Save Changes',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving || _isProcessingPhoto,
                  onPressed: _saveProfile,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioOptionCard extends StatelessWidget {
  const _RadioOptionCard({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? GrihoColors.emerald.withValues(alpha: 0.1)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? GrihoColors.emerald
                : theme.colorScheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? GrihoColors.emerald
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? GrihoColors.emerald
                      : theme.colorScheme.outline,
                  width: selected ? 5.5 : 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NidPhotoBox extends StatelessWidget {
  const _NidPhotoBox({
    required this.label,
    required this.imageProvider,
    required this.isLoading,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final ImageProvider? imageProvider;
  final bool isLoading;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = imageProvider != null;

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? onTap : null,
          child: Container(
            height: 130,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasImage
                    ? GrihoColors.emerald
                    : theme.colorScheme.outlineVariant,
                width: hasImage ? 1.5 : 1,
              ),
            ),
            child: isLoading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Image(
                          image: imageProvider!,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 28,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Iconsax.eye,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Icon(
                      Iconsax.camera,
                      size: 28,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
