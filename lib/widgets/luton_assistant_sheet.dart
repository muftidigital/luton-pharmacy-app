import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/contact_launcher.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import 'product_image_box.dart';

class _ChatEntry {
  const _ChatEntry({
    required this.isUser,
    required this.text,
    this.products = const [],
    this.showUploadRxAction = false,
    this.showWhatsAppAction = false,
  });

  final bool isUser;
  final String text;
  final List<Product> products;
  final bool showUploadRxAction;
  final bool showWhatsAppAction;
}

/// Rich conversational Luton Hospital Pharmacy Assistant powered by the live
/// in-stock catalog, therapeutic symptom mapping, Bolt Send & M-Pesa help,
/// and 1-tap escalation to licensed pharmacists on WhatsApp (0726 510 000).
class LutonAssistantSheet extends ConsumerStatefulWidget {
  const LutonAssistantSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const LutonAssistantSheet(),
    );
  }

  @override
  ConsumerState<LutonAssistantSheet> createState() =>
      _LutonAssistantSheetState();
}

class _LutonAssistantSheetState extends ConsumerState<LutonAssistantSheet> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatEntry> _messages = [
    const _ChatEntry(
      isUser: false,
      text:
          'Habari! I\'m your Luton Hospital Pharmacy Assistant.\n\n'
          'Ask me about symptoms (pain, fever, flu, allergy, acidity, deworming, skin care, vitamins, BP monitors), check medicine prices & alternatives, or ask about Bolt Send delivery, M-Pesa payments, and prescription uploads.',
    ),
  ];

  static const List<String> _quickPrompts = [
    'Headache & pain relief',
    'Cold, flu & allergy',
    'Stomach acid & ulcer',
    'Vitamins & pregnancy',
    'Skin care & lotions',
    'BP monitor & devices',
    'How Bolt Send works',
    'Upload prescription',
    'WhatsApp pharmacist',
  ];

  static const Map<String, (String guidance, List<String> keywords)> _topics = {
    'pain': (
      'For mild-to-moderate pain, headache, or fever, common OTC options include paracetamol (e.g., Panadol, Adol) or NSAIDs like ibuprofen (Gofen, Brustan) taken after food. Always confirm age/weight dosing and avoid NSAIDs if you have stomach ulcers or kidney issues.',
      ['paracetamol', 'adol', 'panadol', 'ibuprofen', 'gofen', 'brustan', 'antiinflammatory', 'pain', 'fever'],
    ),
    'flu': (
      'For cold, flu, blocked nose, or cough symptoms, supportive OTC care includes analgesics/antipyretics, antihistamines, warm fluids, and vitamin C/zinc. If fever persists beyond 3 days or you have chest tightness, please consult a doctor.',
      ['cold', 'flu', 'panadol cold', 'cetirizine', 'antihistamine', 'cough', 'syrup', 'vitamin'],
    ),
    'allergy': (
      'For sneezing, watery eyes, hives, or mild allergic rashes, non-drowsy antihistamines and soothing topical creams are commonly used. Seek urgent emergency care for any facial swelling or breathing difficulty.',
      ['antihistamine', 'cetirizine', 'loratadine', 'allergy', 'cream', 'topical', 'itch'],
    ),
    'stomach': (
      'For heartburn, excess stomach acid, or indigestion, antacids (like Rennie) offer quick relief, while probiotics (like Bioflor) help restore gut flora after tummy upsets. Persistent or severe pain requires clinical evaluation.',
      ['antacid', 'rennie', 'bioflor', 'gut', 'stomach', 'omeprazole', 'probiotic', 'acid'],
    ),
    'worm': (
      'Deworming treatments such as albendazole (ABZ 400mg tablets for adults/older children, or ABZ suspension for younger children) are usually taken as a single dose. Always verify age and pregnancy safety with our pharmacist.',
      ['abz', 'albendazole', 'worm', 'deworm', 'antiparasitic'],
    ),
    'vitamin': (
      'We stock verified daily multivitamins, iron/blood tonics (Tot Hema, Ranferon), prenatal support (Pregnacare), joint care (Cartimove, Patojoint), and nutritional shakes (PentaSure). Here are popular in-stock choices:',
      ['pregnacare', 'wellwoman', 'pentasure', 'tot hema', 'cartimove', 'patojoint', 'ideos', 'vitamin', 'supplement', 'iron'],
    ),
    'skin': (
      'For daily hydration, sensitive skin, or acne care, gentle dermatologist-trusted moisturizers and cleansers (such as CeraVe, Aqueous Cream, and Zelaton) help restore the skin barrier.',
      ['cerave', 'aqueous', 'zelaton', 'lotion', 'cream', 'cleanser', 'rejuglow', 'topical', 'skin'],
    ),
    'device': (
      'Monitoring health at home is easy with genuine clinical devices (digital BP monitors, thermometers, glucometers). Here is what we currently have in stock:',
      ['bp', 'machine', 'monitor', 'thermometer', 'device', 'glucometer', 'cvs'],
    ),
  };

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendPrompt(String raw) {
    final query = raw.trim();
    if (query.isEmpty) return;

    _inputController.clear();
    final reply = _buildReply(query);
    setState(() {
      _messages.add(_ChatEntry(isUser: true, text: query));
      _messages.add(reply);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  _ChatEntry _buildReply(String query) {
    final lower = query.toLowerCase();
    final catalog = ref.read(catalogProvider);
    final inStock = catalog.inStockProducts;

    // 1. Prescription / Rx / Antibiotics guidance
    if (lower.contains('rx') ||
        lower.contains('prescription') ||
        lower.contains('antibiotic') ||
        lower.contains('refill') ||
        lower.contains('upload')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Prescription-Only Medicines (Rx) — including antibiotics and chronic-care scripts — require verification by our PPB-licensed pharmacists (${LutonBrandInfo.licenceNumber}).\n\n'
            'How it works:\n'
            '1. Tap "Upload Rx" below and take a clear photo of your signed prescription.\n'
            '2. Our dispensing team at China Centre, Ngong Road verifies it in 5–10 minutes.\n'
            '3. Pay via M-Pesa STK Push and choose Bolt Send delivery or free counter pickup.',
        showUploadRxAction: true,
        showWhatsAppAction: true,
      );
    }

    // 2. Delivery, Bolt Send & Location
    if (lower.contains('bolt') ||
        lower.contains('deliver') ||
        lower.contains('pickup') ||
        lower.contains('location') ||
        lower.contains('where') ||
        lower.contains('branch') ||
        lower.contains('ngong')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Delivery & Pickup at Luton Hospital Pharmacy:\n\n'
            '• Flagship Branch: ${LutonBrandInfo.address}\n'
            '• Counter Pickup: FREE once your order is confirmed.\n'
            '• Bolt Send Delivery: At Checkout, tap "Use My Location" (GPS) or search your apartment, office, or estate to get live Bolt Send Motorbike & Car rates calculated from China Centre, Ngong Road.',
      );
    }

    // 3. Payment, M-Pesa, Refund, Returns
    if (lower.contains('mpesa') ||
        lower.contains('m-pesa') ||
        lower.contains('pay') ||
        lower.contains('refund') ||
        lower.contains('return') ||
        lower.contains('cancel')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Payments & Refunds:\n\n'
            '• M-Pesa STK Push: Enter your Safaricom number at Checkout and approve the PIN popup on your phone. Your order is confirmed immediately once Safaricom verifies payment.\n'
            '• Cancelled prompt? Your cart stays saved so you can retry anytime from Cart or My Account.\n'
            '• Returns & Refunds: Unopened, non-cold-chain items follow our Returns Policy (accessible in My Account → Returns & Refund Policy).',
        showWhatsAppAction: true,
      );
    }

    // 4. Direct Human Pharmacist / WhatsApp / Contact
    if (lower.contains('pharmacist') ||
        lower.contains('doctor') ||
        lower.contains('call') ||
        lower.contains('whatsapp') ||
        lower.contains('contact') ||
        lower.contains('human') ||
        lower.contains('help')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Our licensed Luton Hospital Pharmacy team is ready to assist you directly:\n\n'
            '• WhatsApp: ${LutonBrandInfo.whatsappDisplay} (fastest for prescription & dosage questions)\n'
            '• Call 24/7: ${LutonBrandInfo.helpline}\n'
            '• Email: ${LutonBrandInfo.email}\n'
            '• Location: ${LutonBrandInfo.address}',
        showWhatsAppAction: true,
      );
    }

    // 5. Greeting
    if (lower == 'hi' ||
        lower == 'hello' ||
        lower == 'habari' ||
        lower == 'hey' ||
        lower == 'jambo') {
      return const _ChatEntry(
        isUser: false,
        text:
            'Hello! Welcome to Luton Hospital Pharmacy (China Centre, Ngong Road). Tell me the medicine name or symptom you\'re looking for (e.g., "Panadol", "headache", "stomach acid", "vitamins", "BP monitor") and I\'ll check live stock and prices for you.',
      );
    }

    // 6. Therapeutic topic match + synonym catalog search
    String? clinicalNote;
    final expandedTokens = <String>{
      ...lower.split(RegExp(r'[\s,/&?]+')).where((t) => t.length >= 2),
    };

    for (final entry in _topics.entries) {
      final hit = lower.contains(entry.key) ||
          entry.value.$2.any((kw) => lower.contains(kw)) ||
          (entry.key == 'pain' &&
              (lower.contains('headache') || lower.contains('ache'))) ||
          (entry.key == 'stomach' &&
              (lower.contains('ulcer') || lower.contains('heartburn'))) ||
          (entry.key == 'vitamin' &&
              (lower.contains('pregnan') ||
                  lower.contains('immunity') ||
                  lower.contains('joint')));
      if (hit) {
        clinicalNote = entry.value.$1;
        expandedTokens.addAll(entry.value.$2);
        break;
      }
    }

    final scored = <({Product product, int score})>[];
    for (final p in inStock) {
      final hay =
          '${p.name} ${p.description} ${p.category} ${p.brand} ${p.dosage}'
              .toLowerCase();
      var score = 0;
      if (hay.contains(lower)) score += 10;
      for (final token in expandedTokens) {
        if (token.length >= 3 && hay.contains(token)) {
          score += p.name.toLowerCase().contains(token) ? 4 : 2;
        }
      }
      if (score > 0) {
        scored.add((product: p, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final matches = scored.map((e) => e.product).take(5).toList();

    if (matches.isNotEmpty) {
      final prefix = clinicalNote != null
          ? '$clinicalNote\n\nHere are verified in-stock options from Luton Pharmacy:'
          : 'I found ${matches.length} in-stock match(es) & alternatives for "$query". Tap any product to view dosage details or add to cart:';
      return _ChatEntry(
        isUser: false,
        text: prefix,
        products: matches,
        showWhatsAppAction: true,
      );
    }

    if (clinicalNote != null) {
      return _ChatEntry(
        isUser: false,
        text:
            '$clinicalNote\n\nFor personalised dosing or an exact brand check, chat with our pharmacist on WhatsApp (${LutonBrandInfo.whatsappDisplay}).',
        showWhatsAppAction: true,
      );
    }

    return _ChatEntry(
      isUser: false,
      text:
          'I couldn\'t find an exact in-stock match for "$query" right now. Try searching by generic ingredient (e.g. paracetamol, albendazole, antacid, CeraVe) or tap WhatsApp below — our dispensing pharmacist at China Centre can check special stock and safe alternatives for you.',
      showUploadRxAction: true,
      showWhatsAppAction: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: Column(
            children: [
              // Clean white clinical header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: LutonColors.primaryGreenTint,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: LutonColors.primaryGreenDark,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Luton Pharmacy Assistant',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          Text(
                            'Live stock, alternatives & pharmacist help • PPB ${LutonBrandInfo.licenceNumber}',
                            style: TextStyle(
                              fontSize: 10.8,
                              color: LutonColors.primaryGreenDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => ContactLauncher.openWhatsApp(context),
                      tooltip: 'WhatsApp Pharmacist',
                      icon: const Icon(
                        Icons.chat_outlined,
                        color: LutonColors.primaryGreen,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: LutonColors.hairline),

              // Quick suggestion chips
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  itemCount: _quickPrompts.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 7),
                  itemBuilder: (context, index) {
                    final prompt = _quickPrompts[index];
                    return InkWell(
                      onTap: () => _sendPrompt(prompt),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F6F4),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: LutonColors.hairline),
                        ),
                        child: Text(
                          prompt,
                          style: const TextStyle(
                            fontSize: 11.4,
                            fontWeight: FontWeight.w700,
                            color: LutonColors.inkPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Conversation list
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final entry = _messages[index];
                    return Align(
                      alignment: entry.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.86,
                        ),
                        decoration: BoxDecoration(
                          color: entry.isUser
                              ? LutonColors.primaryGreen
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: entry.isUser
                              ? null
                              : Border.all(color: LutonColors.hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.text,
                              style: TextStyle(
                                fontSize: 12.8,
                                height: 1.45,
                                color: entry.isUser
                                    ? Colors.white
                                    : LutonColors.inkPrimary,
                              ),
                            ),
                            if (entry.products.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              ...entry.products.map(
                                (p) => Container(
                                  margin: const EdgeInsets.only(bottom: 7),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: LutonColors.hairline),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      Navigator.of(context).pop();
                                      context.push('/product/${p.id}');
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 44,
                                            height: 44,
                                            child: ProductImageBox(
                                              imageUrl: p.imageUrl,
                                              borderRadius: BorderRadius.circular(7),
                                              padding: const EdgeInsets.all(3),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  p.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.2,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        LutonColors.inkPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  '${formatKsh(p.effectivePrice)} • ${p.requiresPrescription ? 'Rx' : 'OTC'} • Stock: ${p.stockQty}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        LutonColors.accentRed,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'Add to cart',
                                            onPressed: () {
                                              ref
                                                  .read(cartProvider.notifier)
                                                  .addItem(p);
                                              ScaffoldMessenger.of(context)
                                                ..hideCurrentSnackBar()
                                                ..showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      '${p.name} added to cart',
                                                    ),
                                                  ),
                                                );
                                            },
                                            icon: const Icon(
                                              Icons.add_shopping_cart_rounded,
                                              size: 18,
                                              color: LutonColors.primaryGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (entry.showUploadRxAction ||
                                entry.showWhatsAppAction) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (entry.showWhatsAppAction)
                                    FilledButton.icon(
                                      onPressed: () =>
                                          ContactLauncher.openWhatsApp(context),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            LutonColors.primaryGreen,
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.chat_rounded,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'WhatsApp 0726 510 000',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  if (entry.showUploadRxAction)
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        context.push('/upload-rx');
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: LutonColors.accentRed,
                                        side: const BorderSide(
                                          color: LutonColors.accentRed,
                                        ),
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.upload_file_rounded,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Upload Rx',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom input bar
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: LutonColors.hairline)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _sendPrompt,
                        decoration: InputDecoration(
                          hintText:
                              'Ask about a medicine, symptom, or delivery...',
                          hintStyle: const TextStyle(fontSize: 13),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF3F6F4),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _sendPrompt(_inputController.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: LutonColors.primaryGreen,
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(12),
                        minimumSize: const Size(44, 44),
                      ),
                      child: const Icon(Icons.send_rounded, size: 19),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
