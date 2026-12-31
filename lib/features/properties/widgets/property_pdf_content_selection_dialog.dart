import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../requirements/widgets/pdf_option_selection_dialog.dart';
import '../models/property_model.dart';
import '../models/property_pdf_filter_config.dart';

class PropertyPdfContentSelectionDialog extends StatefulWidget {
  final List<PropertyModel> properties;
  final String? recipientPhone;
  final String? customMessage;

  const PropertyPdfContentSelectionDialog({
    super.key,
    required this.properties,
    this.recipientPhone,
    this.customMessage,
  });

  static Future<bool?> show(
    BuildContext context, {
    required List<PropertyModel> properties,
    String? recipientPhone,
    String? customMessage,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (context) => PropertyPdfContentSelectionDialog(
        properties: properties,
        recipientPhone: recipientPhone,
        customMessage: customMessage,
      ),
    );
  }

  @override
  State<PropertyPdfContentSelectionDialog> createState() => _PropertyPdfContentSelectionDialogState();
}

class _PropertyPdfContentSelectionDialogState extends State<PropertyPdfContentSelectionDialog> {
  final Set<String> _selectedSections = {};
  final Set<String> _selectedFields = {};
  final Set<String> _selectedAmenities = {};
  final Set<String> _availableAmenities = {};
  final Map<String, bool> _expandedSections = {};

  @override
  void initState() {
    super.initState();

    // Collect all amenities available in the given properties
    for (final p in widget.properties) {
      for (final a in p.amenities) {
        final clean = a.trim();
        if (clean.isNotEmpty) {
          _availableAmenities.add(clean);
        }
      }
    }

    // Default: select all sections and all fields
    for (final s in PropertyPdfFilterConfig.defaultSections) {
      _selectedSections.add(s.id);
      _expandedSections[s.id] = true;
      for (final f in s.fields) {
        _selectedFields.add(f.id);
      }
    }

    // Default: select all property amenities
    _selectedAmenities.addAll(_availableAmenities);
  }

  void _toggleAll(bool selectAll) {
    setState(() {
      if (selectAll) {
        for (final s in PropertyPdfFilterConfig.defaultSections) {
          _selectedSections.add(s.id);
          for (final f in s.fields) {
            _selectedFields.add(f.id);
          }
        }
        _selectedAmenities.addAll(_availableAmenities);
      } else {
        _selectedSections.clear();
        _selectedFields.clear();
        _selectedAmenities.clear();
      }
    });
  }

  void _toggleSection(String sectionId, bool value) {
    setState(() {
      final section = PropertyPdfFilterConfig.defaultSections.firstWhere((s) => s.id == sectionId);
      if (value) {
        _selectedSections.add(sectionId);
        for (final f in section.fields) {
          _selectedFields.add(f.id);
        }
        if (sectionId == 'amenities') {
          _selectedAmenities.addAll(_availableAmenities);
        }
      } else {
        _selectedSections.remove(sectionId);
        for (final f in section.fields) {
          _selectedFields.remove(f.id);
        }
        if (sectionId == 'amenities') {
          _selectedAmenities.clear();
        }
      }
    });
  }

  void _toggleField(String sectionId, String fieldId, bool value) {
    setState(() {
      final section = PropertyPdfFilterConfig.defaultSections.firstWhere((s) => s.id == sectionId);
      if (value) {
        _selectedFields.add(fieldId);
        _selectedSections.add(sectionId);
        if (sectionId == 'amenities') {
          _selectedAmenities.addAll(_availableAmenities);
        }
      } else {
        _selectedFields.remove(fieldId);
        if (sectionId == 'amenities') {
          _selectedAmenities.clear();
        }
        // If all fields of this section are unchecked, uncheck the section
        final anyChecked = section.fields.any((f) => _selectedFields.contains(f.id));
        if (!anyChecked) {
          _selectedSections.remove(sectionId);
        }
      }
    });
  }

  void _toggleAmenity(String amenity, bool value) {
    setState(() {
      if (value) {
        _selectedAmenities.add(amenity);
        _selectedSections.add('amenities');
        _selectedFields.add('amenities_all');
      } else {
        _selectedAmenities.remove(amenity);
        if (_selectedAmenities.isEmpty) {
          _selectedFields.remove('amenities_all');
          _selectedSections.remove('amenities');
        }
      }
    });
  }

  void _proceedToPdfDesign() async {
    final activeSections = Set<String>.from(_selectedSections);
    final activeFields = _selectedFields.where((f) {
      final s = PropertyPdfFilterConfig.fieldToSection[f];
      return s != null && activeSections.contains(s);
    }).toSet();
    final activeAmenities = activeSections.contains('amenities')
        ? Set<String>.from(_selectedAmenities)
        : <String>{};

    final filterConfig = PropertyPdfFilterConfig(
      enabledSections: activeSections,
      enabledFields: activeFields,
      enabledAmenities: activeAmenities,
    );

    // Show Option Selection Dialog
    final result = await PdfOptionSelectionDialog.show(
      context,
      properties: widget.properties,
      filterConfig: filterConfig,
      recipientPhone: widget.recipientPhone,
      customMessage: widget.customMessage,
    );

    if (result == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final isDesktop = screenWidth >= 768;

    final totalSectionsCount = PropertyPdfFilterConfig.defaultSections.length;
    final selectedSectionsCount = _selectedSections.length;
    final isAllSelected = selectedSectionsCount == totalSectionsCount;
    final hasAnySelection = _selectedSections.isNotEmpty;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: screenHeight * 0.88,
        ),
        child: Column(
          children: [
            // Header Bar
            _buildDialogHeader(context, isAllSelected, isDesktop),

            // Toolbar: Select all / Clear all + counter
            Padding(
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 20 : 14,
                0,
                isDesktop ? 20 : 14,
                10,
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    onPressed: () => _toggleAll(true),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                      foregroundColor: const Color(0xFF0F172A),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFE5E7EB)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Select all'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _toggleAll(false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                      foregroundColor: const Color(0xFF0F172A),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFE5E7EB)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Clear all'),
                  ),
                  const Spacer(),
                  Text(
                    '${_selectedFields.length} details · ${_selectedSections.length} sections',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),

            // Content Body (Scrollable Sections & Fields)
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 20 : 14,
                  2,
                  isDesktop ? 20 : 14,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final section in PropertyPdfFilterConfig.defaultSections) ...[
                      _buildSectionCard(context, section, isDesktop),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),

            // Footer Actions
            _buildDialogFooter(context, hasAnySelection, isDesktop),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogHeader(BuildContext context, bool isAllSelected, bool isDesktop) {
    final subtitleText = widget.properties.length == 1
        ? '${widget.properties.first.title} · ${widget.properties.first.propertyCode} · only ticked details are printed.'
        : '${widget.properties.length} properties · only ticked details are printed.';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 20 : 14,
        16,
        isDesktop ? 16 : 10,
        12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.download_rounded,
              color: Color(0xFF047857),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Choose what goes in the PDF',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => Navigator.pop(context, false),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF6B7280)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context,
    PropertyPdfSectionItem section,
    bool isDesktop,
  ) {
    final isSectionSelected = _selectedSections.contains(section.id);
    final isExpanded = _expandedSections[section.id] ?? true;

    // Count selected fields in this section
    final isAmenities = section.id == 'amenities' && _availableAmenities.isNotEmpty;
    final totalFieldsCount = isAmenities ? _availableAmenities.length : section.fields.length;
    int selectedFieldsCount = 0;
    if (isAmenities) {
      selectedFieldsCount = _selectedAmenities.length;
    } else {
      for (final f in section.fields) {
        if (_selectedFields.contains(f.id)) selectedFieldsCount++;
      }
    }

    final bool? checkboxVal = (selectedFieldsCount == 0)
        ? false
        : (selectedFieldsCount == totalFieldsCount && isSectionSelected ? true : null);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header Tile
          InkWell(
            onTap: () {
              setState(() {
                _expandedSections[section.id] = !isExpanded;
              });
            },
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(12),
              bottom: isExpanded ? Radius.zero : const Radius.circular(12),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(
                  top: const Radius.circular(11),
                  bottom: isExpanded ? Radius.zero : const Radius.circular(11),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Checkbox(
                      value: checkboxVal,
                      tristate: true,
                      activeColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (val) {
                        final shouldSelect = selectedFieldsCount < totalFieldsCount;
                        _toggleSection(section.id, shouldSelect);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    section.icon,
                    size: 16,
                    color: const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            section.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$selectedFieldsCount/$totalFieldsCount',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F7A55),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    isExpanded ? 'Hide' : 'Show',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Collapsible Details Grid
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: section.id == 'amenities'
                  ? _buildAmenitiesFieldView(context)
                  : _buildStandardFieldsGrid(context, section, isDesktop),
            ),
        ],
      ),
    );
  }

  Widget _buildStandardFieldsGrid(
    BuildContext context,
    PropertyPdfSectionItem section,
    bool isDesktop,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final int crossAxisCount = width > 520 ? 3 : (width > 340 ? 2 : 1);
        final double itemWidth = (width - ((crossAxisCount - 1) * 8)) / crossAxisCount;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: section.fields.map((field) {
            final isFieldSelected = _selectedFields.contains(field.id);
            return SizedBox(
              width: itemWidth,
              child: InkWell(
                onTap: () {
                  _toggleField(section.id, field.id, !isFieldSelected);
                },
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: const Color(0xFFE5E7EB),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: Checkbox(
                          value: isFieldSelected,
                          activeColor: const Color(0xFF2563EB),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onChanged: (val) {
                            _toggleField(section.id, field.id, val ?? false);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          field.label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: isFieldSelected
                                ? const Color(0xFF0F172A)
                                : const Color(0xFF6B7280),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildAmenitiesFieldView(BuildContext context) {
    if (_availableAmenities.isEmpty) {
      return Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: _selectedFields.contains('amenities_all'),
              activeColor: CRMColors.primaryOf(context),
              onChanged: (val) {
                _toggleField('amenities', 'amenities_all', val ?? false);
              },
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Include All Property Amenities',
            style: CRMTypography.bodyMedium.copyWith(fontSize: 12),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Select Specific Amenities:',
              style: CRMTypography.captionBold.copyWith(
                color: CRMColors.textSecondaryOf(context),
                fontSize: 11,
              ),
            ),
            InkWell(
              onTap: () {
                final allSelected = _selectedAmenities.length == _availableAmenities.length;
                setState(() {
                  if (allSelected) {
                    _selectedAmenities.clear();
                    _selectedFields.remove('amenities_all');
                    _selectedSections.remove('amenities');
                  } else {
                    _selectedAmenities.addAll(_availableAmenities);
                    _selectedFields.add('amenities_all');
                    _selectedSections.add('amenities');
                  }
                });
              },
              child: Text(
                _selectedAmenities.length == _availableAmenities.length ? 'Deselect All' : 'Select All',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: CRMColors.primaryOf(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _availableAmenities.map((amenity) {
            final isAmenityChecked = _selectedAmenities.contains(amenity);
            return FilterChip(
              label: Text(
                amenity,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isAmenityChecked ? FontWeight.w600 : FontWeight.normal,
                  color: isAmenityChecked ? CRMColors.primaryOf(context) : CRMColors.textOf(context),
                ),
              ),
              selected: isAmenityChecked,
              showCheckmark: true,
              checkmarkColor: CRMColors.primaryOf(context),
              selectedColor: CRMColors.primaryOf(context).withOpacity(0.12),
              backgroundColor: CRMColors.backgroundOf(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isAmenityChecked
                      ? CRMColors.primaryOf(context).withOpacity(0.4)
                      : CRMColors.borderOf(context).withOpacity(0.5),
                  width: 0.8,
                ),
              ),
              onSelected: (val) {
                _toggleAmenity(amenity, val);
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDialogFooter(BuildContext context, bool hasAnySelection, bool isDesktop) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 20 : 14,
        8,
        isDesktop ? 20 : 14,
        16,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              foregroundColor: const Color(0xFF0F172A),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE5E7EB)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: hasAnySelection ? _proceedToPdfDesign : null,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 38),
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            child: const Text('Next: choose design →'),
          ),
        ],
      ),
    );
  }
}
