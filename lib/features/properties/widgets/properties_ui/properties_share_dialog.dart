import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/api/dio_client.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../../../core/utils/budget_formatter.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../models/property_model.dart';
import '../property_pdf_content_selection_dialog.dart';
import 'properties_tokens.dart';

/// Share properties modal and `Share link ready` dialog matching `properties.html`
/// (`assets/share.js`), while preserving `PropertyPdfContentSelectionDialog` for PDF export.
class PvSharePropertiesDialog extends StatefulWidget {
  final List<PropertyModel> initialProperties;
  final String Function(PropertyModel p) headlineBuilder;

  const PvSharePropertiesDialog({
    super.key,
    required this.initialProperties,
    required this.headlineBuilder,
  });

  static Future<void> show(
    BuildContext context, {
    required List<PropertyModel> properties,
    required String Function(PropertyModel p) headlineBuilder,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => PvSharePropertiesDialog(
        initialProperties: properties,
        headlineBuilder: headlineBuilder,
      ),
    );
  }

  @override
  State<PvSharePropertiesDialog> createState() =>
      _PvSharePropertiesDialogState();
}

class _PvSharePropertiesDialogState extends State<PvSharePropertiesDialog> {
  late List<PropertyModel> _selected;
  bool _isGeneratingLink = false;
  String? _error;
  String? _generatedLink;
  late TextEditingController _messageController;

  @override
  void initState() {
    super.initState();
    _selected = List<PropertyModel>.from(widget.initialProperties);
    _messageController = TextEditingController();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _buildDefaultMessage(List<PropertyModel> list) {
    final header = list.length > 1
        ? '🏠 ${list.length} properties for you'
        : '🏠 ${widget.headlineBuilder(list.first)} for you';
    final lines = List<String>.generate(list.length, (i) {
      final p = list[i];
      final isRent = p.listingTypeName.toLowerCase() == 'rent';
      final headline = widget.headlineBuilder(p);
      final titlePart = p.title.trim().isNotEmpty ? ' · ${p.title.trim()}' : '';
      final pricePart = '₹${BudgetFormatter.format(p.price)}${isRent ? '/mo' : ''}';
      return '${i + 1}. $headline$titlePart · $pricePart';
    });
    return '$header\n${lines.join('\n')}';
  }

  Future<void> _generateLink() async {
    if (_selected.isEmpty || _isGeneratingLink) return;
    setState(() {
      _isGeneratingLink = true;
      _error = null;
    });
    try {
      final response = await DioClient.dio.post(
        '/share-sessions',
        data: {
          'property_ids': _selected.map((p) => p.id).toList(),
          'expiry_days': 7,
        },
      );
      if (!mounted) return;
      if (response.data != null && response.data['success'] == true) {
        final sessionId = response.data['data']['session']['id'];
        String? currentAgentName;
        String? currentAgentMobile;
        try {
          final authState = context.read<AuthBloc>().state;
          if (authState is Authenticated) {
            currentAgentName = authState.user.fullName;
            currentAgentMobile = authState.user.mobile;
          }
        } catch (_) {}

        var link = '${AppConfig.shareLinkBase}/$sessionId';
        final queryParams = <String>[];
        if (currentAgentName != null && currentAgentName.isNotEmpty) {
          queryParams.add('agentName=${Uri.encodeComponent(currentAgentName)}');
        }
        if (currentAgentMobile != null && currentAgentMobile.isNotEmpty) {
          queryParams
              .add('agentMobile=${Uri.encodeComponent(currentAgentMobile)}');
        }
        if (queryParams.isNotEmpty) {
          link += '?${queryParams.join('&')}';
        }
        _messageController.text = _buildDefaultMessage(_selected);
        setState(() {
          _generatedLink = link;
          _isGeneratingLink = false;
        });
      } else {
        setState(() {
          _error = 'Failed to generate link.';
          _isGeneratingLink = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to generate link.';
        _isGeneratingLink = false;
      });
    }
  }

  Future<void> _openSharePdf() async {
    if (_selected.isEmpty) return;
    await PropertyPdfContentSelectionDialog.show(
      context,
      properties: _selected,
      recipientPhone: _selected.length == 1 ? _selected.first.ownerMobile : null,
    );
  }

  Future<void> _copyLink() async {
    if (_generatedLink == null) return;
    await Clipboard.setData(ClipboardData(text: _generatedLink!));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Link copied to clipboard!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _sendOnWhatsApp() async {
    if (_generatedLink == null) return;
    final body = _messageController.text.trim();
    final fullText =
        body.isEmpty ? _generatedLink! : '$body\n\n$_generatedLink';
    final uri =
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(fullText)}');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isLinkReady = _generatedLink != null;
    final n = _selected.length;
    final dark = PvTokens.isDark(context);

    return Dialog(
      backgroundColor: PvTokens.panelBg(context),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: PvTokens.line(context)),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SizedBox(
        width: (MediaQuery.sizeOf(context).width - 32).clamp(280.0, 620.0),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: isLinkReady
              ? _buildLinkReadyContent(context, n, dark)
              : _buildSelectShareMethodContent(context, n, dark),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: PvTokens.emeraldPillBg(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 18,
            color: PvTokens.emeraldPillText(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: PvTokens.ink(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: PvTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: () => Navigator.of(context).pop(),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: PvTokens.line(context)),
            ),
            child: Icon(
              Icons.close_rounded,
              size: 16,
              color: PvTokens.muted(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectShareMethodContent(
    BuildContext context,
    int n,
    bool dark,
  ) {
    final title = n > 1 ? 'Share $n properties' : 'Share property';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          context,
          icon: Icons.share_outlined,
          title: title,
          subtitle: 'Send as a PDF brochure or as a link the client can open',
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: dark ? PvTokens.redBgDark : PvTokens.redBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: PvTokens.redBorder),
            ),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: PvTokens.red),
            ),
          ),
          const SizedBox(height: 12),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: _selected.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final p = _selected[index];
              final isRent = p.listingTypeName.toLowerCase() == 'rent';
              final headline = widget.headlineBuilder(p);
              final priceStr =
                  '₹${BudgetFormatter.format(p.price)}${isRent ? '/mo' : ''}';
              final subParts = <String>[
                if (p.title.trim().isNotEmpty) p.title.trim(),
                priceStr,
                if (p.propertyCode.trim().isNotEmpty) p.propertyCode.trim(),
              ];
              final hasImg = p.images.isNotEmpty;

              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PvTokens.line(context)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 52,
                        height: 38,
                        color: PvTokens.softBg(context),
                        child: hasImg
                            ? CrmNetworkImage(
                                url: p.images.first,
                                fit: BoxFit.cover,
                                width: 52,
                                height: 38,
                                cacheLogicalWidth: 120,
                                error: (_) => Icon(
                                  Icons.home_outlined,
                                  size: 18,
                                  color: PvTokens.emeraldPillText(context),
                                ),
                              )
                            : Icon(
                                Icons.home_outlined,
                                size: 18,
                                color: PvTokens.emeraldPillText(context),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            headline,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subParts.join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (_selected.length > 1)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Remove',
                        onPressed: () {
                          setState(() {
                            _selected.removeAt(index);
                          });
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: PvTokens.muted(context),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: _isGeneratingLink
                  ? null
                  : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                side: BorderSide(color: PvTokens.line(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                foregroundColor: PvTokens.ink(context),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            OutlinedButton.icon(
              onPressed:
                  (_selected.isEmpty || _isGeneratingLink) ? null : _openSharePdf,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                side: BorderSide(color: PvTokens.line(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                foregroundColor: PvTokens.ink(context),
              ),
              icon: Icon(
                Icons.description_outlined,
                size: 15,
                color: PvTokens.muted(context),
              ),
              label: const Text(
                'Share PDF',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton.icon(
              onPressed:
                  (_selected.isEmpty || _isGeneratingLink) ? null : _generateLink,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                backgroundColor: PvTokens.green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _isGeneratingLink
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.link_rounded, size: 15),
              label: Text(
                _isGeneratingLink ? 'Generating...' : 'Generate link',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLinkReadyContent(
    BuildContext context,
    int n,
    bool dark,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          context,
          icon: Icons.link_rounded,
          title: 'Share link ready',
          subtitle: '$n ${n == 1 ? 'property' : 'properties'}',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: PvTokens.ink(context),
                    width: 1.5,
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText(
                    _generatedLink ?? '',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PvTokens.ink(context),
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _copyLink,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                side: BorderSide(color: PvTokens.line(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                foregroundColor: PvTokens.ink(context),
              ),
              child: const Text(
                'Copy',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Message',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: PvTokens.ink2(context),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _messageController,
          minLines: 4,
          maxLines: 6,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: PvTokens.ink(context),
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: PvTokens.panelBg(context),
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: PvTokens.line(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: PvTokens.line(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PvTokens.green, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                side: BorderSide(color: PvTokens.line(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                foregroundColor: PvTokens.ink(context),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _sendOnWhatsApp,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                backgroundColor: PvTokens.green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Send on WhatsApp',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
