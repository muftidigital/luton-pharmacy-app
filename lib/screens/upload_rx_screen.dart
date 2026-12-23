import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/prescription_record.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/prescriptions_provider.dart';
import '../widgets/luton_assistant_sheet.dart';

class UploadRxScreen extends ConsumerStatefulWidget {
  const UploadRxScreen({super.key});

  @override
  ConsumerState<UploadRxScreen> createState() => _UploadRxScreenState();
}

class _UploadRxScreenState extends ConsumerState<UploadRxScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _patientNoteController = TextEditingController();
  final TextEditingController _prescriberController = TextEditingController();

  String? _selectedFilePath;
  String? _selectedFileName;
  bool _checkPatientVisible = true;
  bool _checkDoctorSigned = true;
  bool _checkWithinDate = true;
  bool _consentAccepted = false;
  bool _isSubmitting = false;
  PrescriptionRecord? _lastSubmitted;

  @override
  void dispose() {
    _patientNoteController.dispose();
    _prescriberController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _selectedFilePath = picked.path;
        _selectedFileName = picked.name;
        _lastSubmitted = null;
      });
    } on PlatformException {
      _showPickerFallbackHint(source);
    } on MissingPluginException {
      _showPickerFallbackHint(source);
    } catch (_) {
      _showPickerFallbackHint(source);
    }
  }

  void _showPickerFallbackHint(ImageSource source) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${source == ImageSource.camera ? 'Camera' : 'Gallery'} permission or hardware is unavailable. Check app permissions and retry.',
          ),
        ),
      );
  }

  Future<void> _submitPrescription() async {
    final user = ref.read(authProvider).user;
    if (!user.isSignedIn) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Please sign in to upload your prescription to our pharmacist desk.',
            ),
            action: SnackBarAction(
              label: 'Sign In',
              textColor: const Color(0xFF86EFAC),
              onPressed: () => context.push('/auth?from=/upload-rx'),
            ),
          ),
        );
      return;
    }

    if (_selectedFilePath == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please capture or upload a prescription image first.'),
          ),
        );
      return;
    }

    if (!_checkPatientVisible || !_checkDoctorSigned || !_checkWithinDate) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Please confirm all 3 prescription clarity & validity checks.',
            ),
          ),
        );
      return;
    }

    if (!_consentAccepted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Please accept the pharmacist verification consent checkbox.',
            ),
          ),
        );
      return;
    }

    setState(() => _isSubmitting = true);

    final cartRxIds = ref
        .read(rxCartItemsProvider)
        .map((item) => item.product.id)
        .toList();

    PrescriptionRecord record;
    try {
      record = await ref.read(prescriptionsProvider.notifier).uploadPrescription(
            filePath: _selectedFilePath!,
            fileName: _selectedFileName ?? 'prescription_upload.jpg',
            patientNote: _patientNoteController.text,
            prescriberNote: _prescriberController.text,
            linkedProductIds: cartRxIds,
          );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }

    if (!mounted) return;

    if (ref.read(needsPrescriptionProvider)) {
      ref
          .read(cartProvider.notifier)
          .attachPrescriptionToPendingRx(record.effectiveFileRef);
    }

    setState(() {
      _isSubmitting = false;
      _lastSubmitted = record;
      _selectedFilePath = null;
      _selectedFileName = null;
      _patientNoteController.clear();
      _prescriberController.clear();
      _consentAccepted = false;
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Prescription ${record.prescriptionNumber} submitted • ${record.status.label}',
          ),
          action: SnackBarAction(
            label: 'View Cart',
            textColor: const Color(0xFF86EFAC),
            onPressed: () => context.push('/cart'),
          ),
        ),
      );
  }

  void _attachRecordToCart(PrescriptionRecord record) {
    final cartNotifier = ref.read(cartProvider.notifier);
    final needsRx = ref.read(needsPrescriptionProvider);

    if (needsRx) {
      cartNotifier.attachPrescriptionToPendingRx(record.effectiveFileRef);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Attached ${record.prescriptionNumber} to Rx items in your cart.',
            ),
            action: SnackBarAction(
              label: 'Checkout',
              textColor: const Color(0xFF86EFAC),
              onPressed: () => context.push('/cart'),
            ),
          ),
        );
      return;
    }

    var added = 0;
    final catalog = ref.read(catalogProvider);
    for (final productId in record.linkedProductIds) {
      final product = catalog.findProductById(productId);
      if (product != null) {
        cartNotifier.addItem(
          product,
          prescriptionFilePath: record.effectiveFileRef,
        );
        added++;
      }
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added > 0
                ? 'Added $added Rx medicine(s) with ${record.prescriptionNumber} attached.'
                : '${record.prescriptionNumber} ready — add Rx items to link automatically.',
          ),
          action: SnackBarAction(
            label: 'View Cart',
            textColor: const Color(0xFF86EFAC),
            onPressed: () => context.push('/cart'),
          ),
        ),
      );
  }

  Widget _buildImagePreview() {
    final path = _selectedFilePath!;
    if (kIsWeb) {
      return Image.network(
        path,
        height: 190,
        width: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _fileBadgeFallback(),
      );
    }
    final file = File(path);
    if (!file.existsSync()) {
      return _fileBadgeFallback();
    }
    return Image.file(
      file,
      height: 190,
      width: double.infinity,
      fit: BoxFit.contain,
    );
  }

  Widget _fileBadgeFallback() {
    return Container(
      height: 140,
      width: double.infinity,
      color: LutonColors.imageStageBg,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.description_outlined,
            size: 36,
            color: LutonColors.inkSecondary,
          ),
          const SizedBox(height: 6),
          Text(
            _selectedFileName ?? 'Prescription image ready',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: LutonColors.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final needsRx = ref.watch(needsPrescriptionProvider);
    final prescriptions = ref.watch(prescriptionsProvider);
    final cartCount = ref.watch(cartCountProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Upload Prescription',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'PPB ${LutonBrandInfo.licenceNumber} • Verified in 5–10 mins',
              style: TextStyle(
                fontSize: 10.5,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => LutonAssistantSheet.show(context),
            tooltip: 'Ask Pharmacist Assistant',
            icon: const Icon(
              Icons.support_agent_outlined,
              size: 22,
              color: LutonColors.inkPrimary,
            ),
          ),
          IconButton(
            onPressed: () => context.push('/cart'),
            tooltip: 'Open Cart',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.shopping_bag_outlined,
                  size: 22,
                  color: LutonColors.inkPrimary,
                ),
                if (cartCount > 0)
                  Positioned(
                    right: -5,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: LutonColors.accentRed,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$cartCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: LutonColors.inkPrimary,
        onRefresh: () =>
            ref.read(prescriptionsProvider.notifier).refreshPrescriptions(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Subtle 3-step clinical flow strip (clean white card, zero heavy green)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: const Row(
                children: [
                  _StepPill(number: '1', label: 'Upload Photo', active: true),
                  Expanded(
                    child: Divider(
                      color: LutonColors.hairline,
                      indent: 6,
                      endIndent: 6,
                    ),
                  ),
                  _StepPill(number: '2', label: 'Pharmacist Check'),
                  Expanded(
                    child: Divider(
                      color: LutonColors.hairline,
                      indent: 6,
                      endIndent: 6,
                    ),
                  ),
                  _StepPill(number: '3', label: 'Bolt / Pickup'),
                ],
              ),
            ),

            if (!user.isSignedIn) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.lock_person_outlined,
                        color: Color(0xFFB45309),
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sign in required for Rx uploads',
                            style: TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Prescriptions are linked to your patient account for pharmacist review.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: LutonColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => context.push('/auth?from=/upload-rx'),
                      style: FilledButton.styleFrom(
                        backgroundColor: LutonColors.inkPrimary,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (needsRx) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.medication_liquid_outlined,
                      color: LutonColors.accentRed,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Your cart contains Rx medicine(s). Upload a clear script below to unlock checkout automatically.',
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF991B1B),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_lastSubmitted != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: LutonColors.primaryGreen),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: LutonColors.primaryGreenTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: LutonColors.primaryGreenDark,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Received: ${_lastSubmitted!.prescriptionNumber}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Status: Pending Pharmacist Verification. Our dispensing team at China Centre, Ngong Road is reviewing your prescription.',
                      style: TextStyle(
                        fontSize: 12.3,
                        color: LutonColors.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => context.push('/cart'),
                      icon: const Icon(Icons.shopping_cart_checkout, size: 16),
                      label: const Text('Return to Cart'),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Main Upload Card — crisp white, clean photo dropzone
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Prescription Document',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Rx Encrypted',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: LutonColors.accentRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Capture a well-lit photo of your doctor\'s prescription or select an image from your gallery.',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: LutonColors.inkSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_selectedFilePath == null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFCBD5E1),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: LutonColors.hairline),
                            ),
                            child: const Icon(
                              Icons.document_scanner_outlined,
                              size: 24,
                              color: LutonColors.accentRed,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Add Prescription Image',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'JPG or PNG • Ensure full page & signature are readable',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: LutonColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: FilledButton.icon(
                                    onPressed: () =>
                                        _pickImage(ImageSource.camera),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: LutonColors.inkPrimary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Camera',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        _pickImage(ImageSource.gallery),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: LutonColors.inkPrimary,
                                      backgroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Color(0xFFCBD5E1),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Gallery',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          border: Border.all(color: LutonColors.hairline),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _buildImagePreview(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: LutonColors.primaryGreen,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _selectedFileName ?? 'prescription.jpg',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _pickImage(ImageSource.camera),
                          child: const Text('Retake'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _selectedFilePath = null;
                            _selectedFileName = null;
                          }),
                          style: TextButton.styleFrom(
                            foregroundColor: LutonColors.accentRed,
                          ),
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 16),
                  const Text(
                    'Optional Clinical Notes',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: LutonColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _prescriberController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Doctor / Clinic Name (Optional)',
                      hintText: 'e.g., Luton Hospital Outpatient',
                      prefixIcon: Icon(Icons.local_hospital_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _patientNoteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Patient / Dosage Note (Optional)',
                      hintText: 'Allergies, preferred brand, or pack quantity...',
                      prefixIcon: Icon(Icons.notes_rounded, size: 19),
                    ),
                  ),

                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: LutonColors.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Validity Checklist',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _ChecklistTile(
                          value: _checkPatientVisible,
                          label: 'Patient name & medicine dosage are clearly legible',
                          onChanged: (v) =>
                              setState(() => _checkPatientVisible = v),
                        ),
                        _ChecklistTile(
                          value: _checkDoctorSigned,
                          label: 'Prescriber signature & clinic stamp are visible',
                          onChanged: (v) =>
                              setState(() => _checkDoctorSigned = v),
                        ),
                        _ChecklistTile(
                          value: _checkWithinDate,
                          label: 'Prescription is current and not expired',
                          onChanged: (v) =>
                              setState(() => _checkWithinDate = v),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () =>
                        setState(() => _consentAccepted = !_consentAccepted),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _consentAccepted,
                              activeColor: LutonColors.primaryGreen,
                              onChanged: (v) => setState(
                                () => _consentAccepted = v ?? false,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'I authorize a licensed Luton Hospital pharmacist to verify this prescription and contact me if clinical clarification is needed.',
                              style: TextStyle(
                                fontSize: 12,
                                color: LutonColors.inkSecondary,
                                height: 1.38,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting ? null : _submitPrescription,
                      style: FilledButton.styleFrom(
                        backgroundColor: LutonColors.accentRed,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.upload_file_rounded, size: 19),
                      label: Text(
                        _isSubmitting
                            ? 'Uploading to Pharmacist Desk...'
                            : 'Submit Prescription for Review',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Recent Uploaded Prescriptions
            Row(
              children: [
                const Text(
                  'Recent Prescriptions',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: LutonColors.inkPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  '${prescriptions.length} on file',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: LutonColors.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (prescriptions.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: LutonColors.hairline),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.assignment_outlined,
                      size: 32,
                      color: LutonColors.inkMuted,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No prescriptions uploaded yet',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: LutonColors.inkPrimary,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Submitted scripts and pharmacist verification updates will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: LutonColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...prescriptions.map(
                (record) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecentPrescriptionCard(
                    record: record,
                    needsRxInCart: needsRx,
                    onAction: () => _attachRecordToCart(record),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.number,
    required this.label,
    this.active = false,
  });

  final String number;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? LutonColors.inkPrimary : const Color(0xFFF1F5F9),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : LutonColors.inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? LutonColors.inkPrimary : LutonColors.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: value,
                activeColor: LutonColors.primaryGreen,
                onChanged: (v) => onChanged(v ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.2,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentPrescriptionCard extends StatelessWidget {
  const _RecentPrescriptionCard({
    required this.record,
    required this.needsRxInCart,
    required this.onAction,
  });

  final PrescriptionRecord record;
  final bool needsRxInCart;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg) = switch (record.status) {
      PrescriptionStatus.approved => (
          LutonColors.otcBadgeBg,
          LutonColors.primaryDarkGreen,
        ),
      PrescriptionStatus.dispensed => (
          const Color(0xFFEFF6FF),
          const Color(0xFF1D4ED8),
        ),
      PrescriptionStatus.pending => (
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
        ),
      PrescriptionStatus.needsClarification || PrescriptionStatus.rejected => (
          LutonColors.rxBadgeBg,
          LutonColors.accentRed,
        ),
    };

    final formattedDate =
        DateFormat('dd MMM yyyy • HH:mm').format(record.uploadedAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LutonColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.description_outlined,
                size: 18,
                color: LutonColors.inkSecondary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  record.prescriptionNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: LutonColors.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  record.status.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            record.fileName,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: LutonColors.inkPrimary,
            ),
          ),
          Text(
            formattedDate,
            style: const TextStyle(
              fontSize: 11,
              color: LutonColors.inkMuted,
            ),
          ),
          if (record.prescriberNote.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              record.prescriberNote,
              style: const TextStyle(
                fontSize: 11.8,
                color: LutonColors.inkSecondary,
              ),
            ),
          ],
          if (record.pharmacistComment != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: LutonColors.hairline),
              ),
              child: Text(
                record.pharmacistComment!,
                style: const TextStyle(
                  fontSize: 11.8,
                  height: 1.35,
                  color: LutonColors.inkSecondary,
                ),
              ),
            ),
          ],
          if (record.isUsableForCheckout) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: LutonColors.primaryGreenDark,
                  side: const BorderSide(color: LutonColors.primaryGreen),
                ),
                icon: const Icon(Icons.link_rounded, size: 16),
                label: Text(
                  needsRxInCart ? 'Attach to Cart Rx' : 'Reorder Linked Items',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
