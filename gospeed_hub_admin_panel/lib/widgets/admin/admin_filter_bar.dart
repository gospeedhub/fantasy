import 'package:flutter/material.dart';
import '../../utils/responsive.dart';
import '../../theme/theme.dart';

/// Reusable filter bar widget for admin screens
class AdminFilterBar extends StatelessWidget {
  final List<FilterOption> filters;
  final Function(String, dynamic)? onFilterChanged;
  final String? searchQuery;
  final Function(String)? onSearchChanged;

  const AdminFilterBar({
    super.key,
    required this.filters,
    this.onFilterChanged,
    this.searchQuery,
    this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Search bar
          if (onSearchChanged != null)
            TextField(
              decoration: InputDecoration(
                hintText: 'Search...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchQuery != null && searchQuery!.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => onSearchChanged!(''),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: onSearchChanged,
            ),
          if (onSearchChanged != null && filters.isNotEmpty)
            const SizedBox(height: 12),
          // Filter chips
          if (filters.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: filters.map((filter) {
                return FilterChip(
                  label: Text(filter.label),
                  selected: filter.isSelected,
                  onSelected: (selected) {
                    if (onFilterChanged != null) {
                      onFilterChanged!(filter.key, selected);
                    }
                  },
                  selectedColor: AppTheme.accentColor.withOpacity(0.2),
                  checkmarkColor: AppTheme.accentColor,
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class FilterOption {
  final String key;
  final String label;
  final bool isSelected;

  FilterOption({
    required this.key,
    required this.label,
    this.isSelected = false,
  });
}

