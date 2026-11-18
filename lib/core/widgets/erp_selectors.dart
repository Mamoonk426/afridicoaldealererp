import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';

/// Item descriptor for [ErpSelectFormField].
class ErpSelectItem<T> {
  const ErpSelectItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.enabled = true,
  });

  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool enabled;
}

/// Adaptive modern selector component replacing intrusive mobile dropdown popups.
///
/// On mobile viewports (<600px), opens a bottom sheet with search, clear title,
/// comfortable touch targets, keyboard insets, and selected indicator.
/// On desktop viewports (>=600px), presents a clean Material 3 styled popup menu or dropdown.
class ErpSelectFormField<T> extends FormField<T> {
  ErpSelectFormField({
    super.key,
    super.initialValue,
    required String label,
    required List<ErpSelectItem<T>> items,
    ValueChanged<T?>? onChanged,
    super.validator,
    super.onSaved,
    bool isRequired = false,
    bool showFloatingLabel = false,
    super.enabled = true,
    String? hintText,
    String? helperText,
    IconData? prefixIcon,
    bool? searchable,
  }) : super(
         builder: (FormFieldState<T> field) {
           final state = field as _ErpSelectFormFieldState<T>;
           final selectedItem = items
               .where(
                 (item) =>
                     item.value == state.value ||
                     (state.value == null &&
                         (item.value == null || item.value == '')),
               )
               .firstOrNull;

           return LayoutBuilder(
             builder: (context, constraints) {
               final hasError = field.hasError;
               final isMobile =
                   constraints.maxWidth < 600 ||
                   MediaQuery.sizeOf(context).width < 600;
               final isFieldEnabled = field.widget.enabled;

               final effectiveDesktopValue = selectedItem?.value;

               if (!isMobile) {
                 return DropdownButtonFormField<T>(
                   initialValue: effectiveDesktopValue,
                   decoration: InputDecoration(
                     labelText: showFloatingLabel
                         ? (isRequired && !label.trim().endsWith('*')
                               ? '$label *'
                               : label)
                         : null,
                     hintText: hintText ?? 'Select $label',
                     helperText: helperText,
                     prefixIcon: prefixIcon != null
                         ? Icon(prefixIcon, size: 18, color: ErpColors.navy)
                         : null,
                     errorText: hasError ? field.errorText : null,
                     contentPadding: const EdgeInsets.symmetric(
                       horizontal: 14,
                       vertical: 12,
                     ),
                     enabled: isFieldEnabled,
                   ),
                   isExpanded: true,
                   items: items.map((item) {
                     return DropdownMenuItem<T>(
                       value: item.value,
                       enabled: item.enabled,
                       child: Row(
                         children: [
                           if (item.icon != null) ...[
                             Icon(item.icon, size: 16, color: ErpColors.navy),
                             const SizedBox(width: 8),
                           ],
                           Expanded(
                             child: Text(
                               item.label,
                               overflow: TextOverflow.ellipsis,
                             ),
                           ),
                         ],
                       ),
                     );
                   }).toList(),
                   onChanged: isFieldEnabled
                       ? (val) {
                           field.didChange(val);
                           onChanged?.call(val);
                         }
                       : null,
                   validator: validator,
                 );
               }

               void openSelector() async {
                 if (!field.widget.enabled) return;
                 FocusScope.of(context).unfocus();

                 final result = await showModalBottomSheet<T>(
                   context: context,
                   isScrollControlled: true,
                   backgroundColor: Colors.transparent,
                   builder: (ctx) => _ErpSelectBottomSheet<T>(
                     title: label,
                     items: items,
                     selectedValue: state.value,
                     searchable: searchable ?? (items.length > 5),
                   ),
                 );

                 if (result != null) {
                   field.didChange(result);
                   onChanged?.call(result);
                 }
               }

               return InkWell(
                 onTap: isFieldEnabled ? openSelector : null,
                 borderRadius: BorderRadius.circular(ErpRadii.control),
                 child: InputDecorator(
                   decoration: InputDecoration(
                     labelText: showFloatingLabel
                         ? (isRequired && !label.trim().endsWith('*')
                               ? '$label *'
                               : label)
                         : null,
                     hintText: hintText ?? 'Select $label',
                     helperText: helperText,
                     prefixIcon: prefixIcon != null
                         ? Icon(prefixIcon, size: 18, color: ErpColors.navy)
                         : null,
                     suffixIcon: const Icon(
                       LucideIcons.chevronDown,
                       size: 18,
                       color: ErpColors.muted,
                     ),
                     errorText: hasError ? field.errorText : null,
                     contentPadding: const EdgeInsets.symmetric(
                       horizontal: 14,
                       vertical: 12,
                     ),
                     enabled: isFieldEnabled,
                   ),
                   isEmpty: selectedItem == null,
                   child: Text(
                     selectedItem?.label ?? '',
                     style: TextStyle(
                       fontFamily: 'Inter',
                       fontSize: 14,
                       fontWeight: FontWeight.w500,
                       color: isFieldEnabled
                           ? ErpColors.charcoal
                           : ErpColors.muted,
                     ),
                     maxLines: 1,
                     overflow: TextOverflow.ellipsis,
                   ),
                 ),
               );
             },
           );
         },
       );

  @override
  FormFieldState<T> createState() => _ErpSelectFormFieldState<T>();
}

class _ErpSelectFormFieldState<T> extends FormFieldState<T> {
  @override
  void didUpdateWidget(covariant FormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}

class _ErpSelectBottomSheet<T> extends StatefulWidget {
  const _ErpSelectBottomSheet({
    required this.title,
    required this.items,
    this.selectedValue,
    this.searchable = true,
  });

  final String title;
  final List<ErpSelectItem<T>> items;
  final T? selectedValue;
  final bool searchable;

  @override
  State<_ErpSelectBottomSheet<T>> createState() =>
      _ErpSelectBottomSheetState<T>();
}

class _ErpSelectBottomSheetState<T> extends State<_ErpSelectBottomSheet<T>> {
  final TextEditingController _searchController = TextEditingController();
  late List<ErpSelectItem<T>> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.items;
    _searchController.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filtered = widget.items;
      } else {
        _filtered = widget.items.where((item) {
          final labelMatch = item.label.toLowerCase().contains(query);
          final subMatch =
              item.subtitle?.toLowerCase().contains(query) ?? false;
          return labelMatch || subMatch;
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.82;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ErpRadii.dialog),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x1a0f172a),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: ErpColors.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Row
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),

            // Search Bar (if searchable)
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.title.toLowerCase()}...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 16),
                            onPressed: () => _searchController.clear(),
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),

            const Divider(height: 1, color: ErpColors.border),

            // Options List
            Flexible(
              child: _filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 36,
                        horizontal: 20,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.searchX,
                            size: 32,
                            color: ErpColors.muted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No matching options found',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Try typing a different search query.',
                            style: TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _filtered.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: ErpColors.border),
                      itemBuilder: (context, index) {
                        final item = _filtered[index];
                        final isSelected = item.value == widget.selectedValue;

                        return InkWell(
                          onTap: item.enabled
                              ? () => Navigator.of(context).pop(item.value)
                              : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            color: isSelected
                                ? ErpColors.amber.withValues(alpha: 0.08)
                                : null,
                            child: Row(
                              children: [
                                if (item.icon != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: ErpColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(
                                        ErpRadii.small,
                                      ),
                                    ),
                                    child: Icon(
                                      item.icon,
                                      size: 16,
                                      color: isSelected
                                          ? ErpColors.amberDark
                                          : ErpColors.navy,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.label,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 14,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: !item.enabled
                                              ? ErpColors.muted
                                              : isSelected
                                              ? ErpColors.amberDark
                                              : ErpColors.charcoal,
                                        ),
                                      ),
                                      if (item.subtitle != null &&
                                          item.subtitle!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.subtitle!,
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            color: ErpColors.muted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    LucideIcons.check,
                                    size: 18,
                                    color: ErpColors.amberDark,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
