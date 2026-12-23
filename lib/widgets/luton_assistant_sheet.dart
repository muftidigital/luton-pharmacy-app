import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../providers/catalog_provider.dart';

class _ChatEntry {
  const _ChatEntry({
    required this.isUser,
    required this.text,
    this.suggestions = const [],
    this.showUploadRxCta = false,
  });

  final bool isUser;
  final String text;
  final List<Product> suggestions;
  final bool showUploadRxCta;
}

/// Interactive Luton Pharmacy Assistant modal powered by live in-stock catalog
/// lookup, Rx triage guidance, and direct escalation to Luton licensed
/// pharmacists (0111 003 400).
class LutonAssistantSheet extends ConsumerStatefulWidget {
  const LutonAssistantSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LutonColors.cardWhite,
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
          'Hello! I\'m your Luton Hospital Pharmacy Assistant. Search any medicine, ask about Bolt Send delivery, or upload a prescription for our licensed pharmacists.',
    ),
  ];

  static const List<String> _quickPrompts = [
    'Pain & fever relief',
    'Prescription (Rx) upload',
    'Bolt Send delivery',
    'Heart / BP devices',
    'Talk to pharmacist',
  ];

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    _inputController.clear();

    final reply = _buildReply(text);
    setState(() {
      _messages.add(_ChatEntry(isUser: true, text: text));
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
    final products = ref.read(catalogProvider).inStockProducts;

    if (lower.contains('rx') ||
        lower.contains('prescription') ||
        lower.contains('antibiotic')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Prescription-only medicines require verification by a licensed Luton Hospital pharmacist (PPB ${LutonBrandInfo.licenceNumber}). Tap below to capture or upload your prescription photo—verification usually takes 5–10 minutes.',
        showUploadRxCta: true,
      );
    }

    if (lower.contains('bolt') ||
        lower.contains('deliver') ||
        lower.contains('shipping')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'Deliveries are dispatched from Luton Hospital Pharmacy, China Centre, Ngong Road via Bolt Send. Pin your exact location on the map during checkout to see live Bolt Send Motorbike / Car rates, or choose Free Counter Pickup.',
      );
    }

    if (lower.contains('pharmacist') ||
        lower.contains('call') ||
        lower.contains('whatsapp') ||
        lower.contains('human')) {
      return const _ChatEntry(
        isUser: false,
        text:
            'You can speak directly with our 24/7 Luton Hospital Pharmacy desk:\n• WhatsApp: ${LutonBrandInfo.whatsappDisplay}\n• Call: ${LutonBrandInfo.helpline}\n• Email: ${LutonBrandInfo.email}\n• Branch: ${LutonBrandInfo.address}',
      );
    }

    // Search live in-stock catalog by keywords.
    final tokens = lower
        .split(RegExp(r'[\s,/&]+'))
        .where((t) => t.length >= 3)
        .toList();

    final matches = products.where((p) {
      final hay =
          '${p.name} ${p.category} ${p.displayBrand} ${p.shortDescription}'
              .toLowerCase();
      if (lower.contains('pain') || lower.contains('fever') || lower.contains('headache')) {
        if (hay.contains('panadol') ||
            hay.contains('adol') ||
            hay.contains('brufen') ||
            hay.contains('brustan') ||
            hay.contains('gof') ||
            hay.contains('antiinflam') ||
            hay.contains('analges')) {
          return true;
        }
      }
      if (lower.contains('device') || lower.contains('bp') || lower.contains('heart')) {
        if (hay.contains('device') ||
            hay.contains('bp') ||
            hay.contains('monitor') ||
            hay.contains('cvs')) {
          return true;
        }
      }
      return tokens.any(hay.contains);
    }).take(4).toList();

    if (matches.isNotEmpty) {
      return _ChatEntry(
        isUser: false,
        text:
            'Here are live in-stock items matching "$query" at Luton Hospital Pharmacy. For clinical dosing advice, always consult our pharmacist on ${LutonBrandInfo.helpline}.',
        suggestions: matches,
      );
    }

    return const _ChatEntry(
      isUser: false,
      text:
          'I couldn\'t find an exact in-stock match for that query. Try searching by medicine name (e.g. Panadol, Brustan, BP Machine), upload a prescription, or call our pharmacist on ${LutonBrandInfo.helpline}.',
      showUploadRxCta: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            // Clean white clinical sheet header.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: LutonColors.primaryGreenTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: LutonColors.primaryGreen,
                      size: 19,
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
                          'Live stock search • Pharmacist line ${LutonBrandInfo.helpline}',
                          style: TextStyle(
                            fontSize: 11,
                            color: LutonColors.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Quick prompt chips.
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                itemCount: _quickPrompts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final prompt = _quickPrompts[index];
                  return ActionChip(
                    label: Text(
                      prompt,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () => _send(prompt),
                  );
                },
              ),
            ),

            // Chat message history.
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  return Align(
                    alignment: msg.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.84,
                      ),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? LutonColors.inkPrimary
                            : LutonColors.canvasGray,
                        borderRadius: BorderRadius.circular(14),
                        border: msg.isUser
                            ? null
                            : Border.all(color: LutonColors.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.text,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: msg.isUser
                                  ? Colors.white
                                  : LutonColors.inkPrimary,
                            ),
                          ),
                          if (msg.suggestions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ...msg.suggestions.map(
                              (p) => Container(
                                margin: const EdgeInsets.only(top: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border:
                                      Border.all(color: LutonColors.hairline),
                                ),
                                child: ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  title: Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${formatKsh(p.effectivePrice)} • In Stock (${p.stockQty})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: LutonColors.accentRed,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 13,
                                  ),
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    context.push('/product/${p.id}');
                                  },
                                ),
                              ),
                            ),
                          ],
                          if (msg.showUploadRxCta) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  context.push('/upload-rx');
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: LutonColors.accentRed,
                                  minimumSize: const Size(0, 38),
                                ),
                                icon: const Icon(
                                  Icons.upload_file_rounded,
                                  size: 16,
                                ),
                                label: const Text('Upload Prescription (Rx)'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Bottom composer bar.
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: const BoxDecoration(
                color: LutonColors.cardWhite,
                border: Border(top: BorderSide(color: LutonColors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: const InputDecoration(
                          hintText: 'Ask about a medicine, dosage, or delivery...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () => _send(_inputController.text),
                      style: IconButton.styleFrom(
                        backgroundColor: LutonColors.primaryGreen,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 19),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
