import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../controllers/admin/awards_management_controller.dart';
import '../../../models/admin/award_model.dart';
import '../../../services/admin/admin_auth_service.dart';

/// Award management screen with responsive design
class AwardsListScreen extends StatefulWidget {
  const AwardsListScreen({super.key});

  @override
  State<AwardsListScreen> createState() => _AwardsListScreenState();
}

class _AwardsListScreenState extends State<AwardsListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging || !_tabController.indexIsChanging) {
        setState(() {}); // Rebuild when tab changes to show/hide filters
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Get.put(AwardsManagementController());

    return Container(
      color: Colors.grey[50],
      child: GetX<AwardsManagementController>(
        builder: (controller) {
          return Column(
            children: [
              // Header with add button
              _buildHeader(context, controller),
              // Tab bar with filters on the same row
              Container(
                color: Colors.white,
                padding: Responsive.isMobile(context)
                    ? const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      )
                    : Responsive.responsivePadding(context),
                child: Row(
                  children: [
                    // Tabs
                    Expanded(
                      child: TabBar(
                        controller: _tabController,
                        onTap: (index) {
                          setState(() {}); // Rebuild to show/hide filters
                          if (index == 1) {
                            // Winners tab selected
                            if (controller.winnersType.value == 'weekly') {
                              controller.loadWeeklyWinners();
                            } else if (controller.winnersType.value ==
                                'tournament') {
                              controller.loadBracketWinners();
                            } else {
                              controller.loadSeasonalWinners();
                            }
                          }
                        },
                        indicatorColor: AppTheme.accentColor,
                        indicatorWeight: 3,
                        labelColor: AppTheme.accentColor,
                        unselectedLabelColor: Colors.grey[600],
                        labelStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        tabs: const [
                          Tab(text: 'Awards'),
                          Tab(text: 'Winners'),
                        ],
                      ),
                    ),
                    // Filters - show on the right side based on active tab
                    if (_tabController.index == 0)
                      // Awards tab filters
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          _buildFilterChip(
                            context,
                            label: 'All',
                            isSelected: controller.selectedCategory == null,
                            onTap: () => controller.loadAwards(),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            label: 'Weekly',
                            isSelected: controller.selectedCategory == 'weekly',
                            onTap: () =>
                                controller.loadAwards(category: 'weekly'),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            label: 'Season',
                            isSelected: controller.selectedCategory == 'season',
                            onTap: () =>
                                controller.loadAwards(category: 'season'),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            label: 'Prediction',
                            isSelected:
                                controller.selectedCategory == 'prediction',
                            onTap: () =>
                                controller.loadAwards(category: 'prediction'),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            label: 'FIFA World Cup 2026',
                            isSelected:
                                controller.selectedCategory == 'tournament',
                            onTap: () =>
                                controller.loadAwards(category: 'tournament'),
                          ),
                        ],
                      ),
                    if (_tabController.index == 1)
                      // Winners tab filters
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          _buildWinnersTypeChip(
                            context,
                            label: 'Weekly',
                            isSelected:
                                controller.winnersType.value == 'weekly',
                            onTap: () => controller.switchWinnersType('weekly'),
                          ),
                          const SizedBox(width: 8),
                          _buildWinnersTypeChip(
                            context,
                            label: 'Season',
                            isSelected:
                                controller.winnersType.value == 'season',
                            onTap: () => controller.switchWinnersType('season'),
                          ),
                          const SizedBox(width: 8),
                          _buildWinnersTypeChip(
                            context,
                            label: 'FIFA World Cup 2026',
                            isSelected:
                                controller.winnersType.value == 'tournament',
                            onTap: () =>
                                controller.switchWinnersType('tournament'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Awards tab
                    controller.isLoading.value
                        ? const Center(child: CircularProgressIndicator())
                        : _buildAwardsList(context, controller),
                    // Winners tab
                    _buildWinnersTab(context, controller),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Colors.white,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Award Management',
                style: TextStyle(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 24,
                    tablet: 28,
                    desktop: 32,
                  ),
                  fontWeight: FontWeight.bold,
                ),
              ),
              // Only show Add Award button if user has manage_awards permission
              Obx(() {
                final adminAuth = Get.find<AdminAuthService>();
                if (!adminAuth.hasPermission('manage_awards')) {
                  return const SizedBox.shrink();
                }
                return ElevatedButton.icon(
                  onPressed: () => _showCreateAwardDialog(context, controller),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Add Award'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    elevation: 2,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      backgroundColor: Colors.white,
      selectedColor: AppTheme.accentColor,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isSelected ? AppTheme.accentColor : Colors.grey[300]!,
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }

  Widget _buildAwardsList(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    if (controller.awards.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.emoji_events_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No awards found',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.grey[900],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              controller.selectedCategory != null
                  ? 'Try selecting a different category'
                  : 'Click "Add Award" to create your first award',
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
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
          // Table Header
          _buildTableHeader(context),
          // Table Rows
          Expanded(
            child: ListView.separated(
              itemCount: controller.awards.length,
              separatorBuilder: (context, index) =>
                  Divider(height: 1, color: Colors.grey[200]),
              itemBuilder: (context, index) {
                final award = controller.awards[index];
                return _buildExpandableTableRow(context, award, controller);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        border: Border(bottom: BorderSide(color: Colors.grey[300]!, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'Award Type',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Position',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'Title',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'Prize',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
            ),
          ),
          SizedBox(
            width: 100,
            child: Text(
              'Actions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[900],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableTableRow(
    BuildContext context,
    AwardModel award,
    AwardsManagementController controller,
  ) {
    return _ExpandableAwardRow(
      award: award,
      controller: controller,
      onEdit: (award) => _showAwardFormDialog(context, award, controller),
    );
  }

  void _showCreateAwardDialog(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    _showAwardFormDialog(context, null, controller);
  }

  void _showAwardFormDialog(
    BuildContext context,
    AwardModel? existingAward,
    AwardsManagementController controller,
  ) {
    final isEditing = existingAward != null;

    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(
      text: existingAward?.title ?? '',
    );
    final subtitleController = TextEditingController(
      text: existingAward?.subtitle ?? '',
    );
    final prizeController = TextEditingController(
      text: existingAward?.prize ?? '',
    );
    final notesController = TextEditingController(
      text: existingAward?.notes ?? '',
    );

    final rulesController = TextEditingController(
      text: existingAward?.rules.join('\n') ?? '',
    );

    String selectedCategory = existingAward?.category ?? 'weekly';
    String selectedIconCode = existingAward?.iconCodeString ?? 'emoji_events';
    int? selectedPosition = existingAward?.position;
    // Use constant color - AppTheme.accentColor for all awards
    final constantColorHex =
        '#${AppTheme.accentColor.value.toRadixString(16).substring(2).toUpperCase()}';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            isEditing ? 'Edit Award' : 'Create Award',
            style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: SizedBox(
                width: Responsive.isDesktop(context) ? 500 : double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    // Category
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      dropdownColor: Colors.white,
                      icon: Icon(Icons.arrow_drop_down, color: Colors.black87),
                      items: const [
                        DropdownMenuItem(
                          value: 'weekly',
                          child: Text(
                            'Weekly',
                            style: TextStyle(color: Colors.black87),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'season',
                          child: Text(
                            'Season',
                            style: TextStyle(color: Colors.black87),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'prediction',
                          child: Text(
                            'Prediction',
                            style: TextStyle(color: Colors.black87),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'tournament',
                          child: Text(
                            'FIFA 2026 ',
                            style: TextStyle(color: Colors.black87),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => selectedCategory = value!);
                      },
                    ),
                    const SizedBox(height: 16),
                    // Position (Rank)
                    DropdownButtonFormField<int>(
                      value: selectedPosition ?? 1,
                      decoration: InputDecoration(
                        labelText: 'Position (Rank)',
                        helperText:
                            'Select which rank this award is for (1st, 2nd, or 3rd)',
                        helperStyle: TextStyle(color: Colors.grey[600]),
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      dropdownColor: Colors.white,
                      icon: Icon(Icons.arrow_drop_down, color: Colors.black87),
                      items: [
                        DropdownMenuItem<int>(
                          value: 1,
                          child: Text(
                            _getPositionLabel(1),
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ),
                        DropdownMenuItem<int>(
                          value: 2,
                          child: Text(
                            _getPositionLabel(2),
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ),
                        DropdownMenuItem<int>(
                          value: 3,
                          child: Text(
                            _getPositionLabel(3),
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => selectedPosition = value);
                      },
                    ),
                    const SizedBox(height: 16),
                    // Title
                    TextFormField(
                      controller: titleController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Title *',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Title is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Subtitle
                    TextFormField(
                      controller: subtitleController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Subtitle *',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      maxLines: 2,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Subtitle is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Prize
                    TextFormField(
                      controller: prizeController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Prize *',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Prize is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Rules
                    TextFormField(
                      controller: rulesController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Rules (one per line) *',
                        labelStyle: const TextStyle(color: Colors.black87),
                        helperText: 'Enter each rule on a new line',
                        helperStyle: TextStyle(color: Colors.grey[600]),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      maxLines: 4,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Rules are required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Notes
                    TextFormField(
                      controller: notesController,
                      style: const TextStyle(color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Notes (optional)',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    // Icon selection
                    DropdownButtonFormField<String>(
                      value: selectedIconCode,
                      decoration: InputDecoration(
                        labelText: 'Icon',
                        labelStyle: const TextStyle(color: Colors.black87),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppTheme.accentColor,
                            width: 2,
                          ),
                        ),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      dropdownColor: Colors.white,
                      icon: Icon(Icons.arrow_drop_down, color: Colors.black87),
                      items: _availableIcons.entries.map((entry) {
                        return DropdownMenuItem<String>(
                          value: entry.key,
                          child: Row(
                            children: [
                              Icon(
                                entry.value,
                                size: 20,
                                color: Colors.blue[700],
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _getDisplayIconName(entry.key),
                                style: const TextStyle(color: Colors.black87),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => selectedIconCode = value!);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.black87),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) {
                  return;
                }

                final rules = rulesController.text
                    .split('\n')
                    .where((r) => r.trim().isNotEmpty)
                    .toList();

                final award = AwardModel.fromScreenFormat(
                  id:
                      existingAward?.id ??
                      'award_${DateTime.now().millisecondsSinceEpoch}',
                  title: titleController.text.trim(),
                  subtitle: subtitleController.text.trim(),
                  iconCode: selectedIconCode,
                  colorHex: constantColorHex, // Use constant color
                  prize: prizeController.text.trim(),
                  rules: rules,
                  notes: notesController.text.trim().isEmpty
                      ? null
                      : notesController.text.trim(),
                  category: selectedCategory,
                  position: selectedPosition,
                  displayOrder: existingAward?.displayOrder ?? 0,
                  isActive: existingAward?.isActive ?? true,
                  createdAt: existingAward?.createdAt,
                  updatedAt: DateTime.now(),
                );

                if (isEditing) {
                  // existingAward is guaranteed to be non-null when isEditing is true
                  controller.updateAward(existingAward.id, award);
                } else {
                  controller.createAward(award);
                }

                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
                foregroundColor: Colors.white,
              ),
              child: Text(isEditing ? 'Update' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }

  /// Map of available icons for awards
  static const Map<String, IconData> _availableIcons = {
    'emoji_events': Icons.emoji_events,
    'star': Icons.star,
    'shield': Icons.shield,
  };

  /// Helper method to get display name for an icon key
  String _getDisplayIconName(String iconKey) {
    switch (iconKey) {
      case 'emoji_events':
        return 'Trophy';
      case 'star':
        return 'Star';
      case 'shield':
        return 'Shield';
      default:
        return 'Award';
    }
  }

  /// Helper method to format position label (1st, 2nd, 3rd, etc.)
  String _getPositionLabel(int position) {
    if (position >= 11 && position <= 13) {
      return '${position}th Position';
    }
    switch (position % 10) {
      case 1:
        return '${position}st Position';
      case 2:
        return '${position}nd Position';
      case 3:
        return '${position}rd Position';
      default:
        return '${position}th Position';
    }
  }

  /// Build winners tab
  Widget _buildWinnersTab(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    return Column(
      children: [
        // Winners header with filters and finalize button
        Container(
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: Colors.grey[300]!, width: 1),
            ),
          ),
          child: Row(
            children: [
              // Finalize Winner button — only for admins with manage_awards permission
              Obx(() {
                final adminAuth = Get.find<AdminAuthService>();
                if (!adminAuth.hasPermission('manage_awards')) {
                  return const SizedBox.shrink();
                }
                final isLoading = controller.isTriggeringWinner.value;
                final isWeekly = controller.winnersType.value == 'weekly';
                final isSeason = controller.winnersType.value == 'season';
                final isTournament =
                    controller.winnersType.value == 'tournament';

                final isWinnerFinalized = controller.isWinnerFinalized.value;
                final isSeasonComplete = controller.isSeasonComplete.value;
                final isBracketFinalized = controller.bracketWinners.isNotEmpty;

                // Hide once already finalized
                if (isWinnerFinalized || (isTournament && isBracketFinalized))
                  return const SizedBox.shrink();

                // Hide season button if season is ongoing (but show weekly regardless if not finalized)
                if (isSeason && !isSeasonComplete) {
                  return const SizedBox.shrink();
                }

                final gw = controller.selectedGameweek.value;
                return ElevatedButton.icon(
                  onPressed:
                      isLoading || controller.isTriggeringBracketWinner.value
                      ? null
                      : () {
                          if (isWeekly) {
                            controller.triggerWeeklyWinner();
                          } else if (isSeason) {
                            controller.triggerSeasonWinner();
                          } else if (isTournament) {
                            controller.triggerBracketWinner();
                          }
                        },
                  icon: isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isWeekly
                              ? Icons.how_to_vote_outlined
                              : Icons.emoji_events,
                          size: 18,
                        ),
                  label: Text(
                    isLoading || controller.isTriggeringBracketWinner.value
                        ? 'Processing...'
                        : isWeekly
                        ? 'Finalize Week $gw Winner'
                        : isSeason
                        ? 'Finalize Season Winner'
                        : 'Run FIFA 2026 Winner Selection',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isWeekly
                        ? AppTheme.accentColor
                        : isSeason
                        ? Colors.amber[700]
                        : Colors.blue[700],
                    foregroundColor: Colors.white,
                    elevation: 2,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                );
              }),
              const SizedBox(width: 12),
              const Spacer(),
              // Season status indicator (only for seasonal)
              Obx(() {
                if (controller.winnersType.value != 'season') {
                  return const SizedBox.shrink();
                }

                final isComplete = controller.isSeasonComplete.value;
                final isFinalized = controller.isWinnerFinalized.value;

                Color bgColor = Colors.blue[50]!;
                Color borderColor = Colors.blue[300]!;
                Color textColor = Colors.blue[700]!;
                IconData icon = Icons.trending_up;
                String text = 'Season Ongoing';

                if (isFinalized) {
                  bgColor = Colors.green[50]!;
                  borderColor = Colors.green[300]!;
                  textColor = Colors.green[700]!;
                  icon = Icons.check_circle;
                  text = 'Season Complete';
                } else if (isComplete) {
                  bgColor = Colors.amber[50]!;
                  borderColor = Colors.amber[300]!;
                  textColor = Colors.amber[800]!;
                  icon = Icons.timer_outlined;
                  text = 'Season Finished (Pending)';
                }

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: textColor),
                      const SizedBox(width: 6),
                      Text(
                        text,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              // Week filter (only for weekly)
              if (controller.winnersType.value == 'weekly')
                Row(
                  children: [
                    Text(
                      'Select Week: ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: DropdownButton<int>(
                        isDense: true,
                        value: controller.selectedGameweek.value == 0
                            ? null
                            : controller.selectedGameweek.value,
                        hint: Text(
                          'Select Week',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        underline: const SizedBox(),
                        dropdownColor: Colors.white,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 14,
                        ),
                        icon: Icon(
                          Icons.arrow_drop_down,
                          color: Colors.grey[700],
                        ),
                        items: controller.availableGameweeks.map((gw) {
                          return DropdownMenuItem<int>(
                            value: gw,
                            child: Text(
                              'Week $gw',
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 14,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            controller.changeGameweek(value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        // Winners list
        Expanded(
          child: controller.isLoadingWinners.value
              ? const Center(child: CircularProgressIndicator())
              : _buildWinnersList(context, controller),
        ),
      ],
    );
  }

  Widget _buildWinnersTypeChip(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      backgroundColor: Colors.white,
      selectedColor: AppTheme.accentColor,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isSelected ? AppTheme.accentColor : Colors.grey[300]!,
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }

  Widget _buildWinnersList(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    final winners = controller.winnersType.value == 'weekly'
        ? controller.weeklyWinners
        : controller.winnersType.value == 'season'
        ? controller.seasonalWinners
        : controller.bracketWinners;
    final isSeasonal = controller.winnersType.value == 'season';
    final isTournament = controller.winnersType.value == 'tournament';

    // If no main winners yet, show empty state (plus prediction section for season)
    if (winners.isEmpty) {
      return SingleChildScrollView(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 40),
            Icon(
              Icons.emoji_events_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No winners found',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.grey[900],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isSeasonal
                  ? 'The season rankings will appear here as the season progresses.'
                  : isTournament
                  ? 'Click "Run FIFA 2026 Winner Selection" to record the tournament bracket winner.'
                  : 'Click "Finalize Week Winner" to record the winner for this gameweek.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            // Show prediction section even if no main winner yet
            if (isSeasonal) ...[
              const SizedBox(height: 32),
              _buildPredictionWinnerSection(context, controller),
            ],
          ],
        ),
      );
    }

    // Weekly & Seasonal Finalized: show all winners (typically top 3) in a scrollable list
    return SingleChildScrollView(
      padding: Responsive.responsivePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // If finalized, show winners list with clear status. If ongoing, show live contenders.
          controller.isWinnerFinalized.value
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Finalized Status Header
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          color: Colors.green[700],
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isSeasonal
                              ? 'Final Season Rankings'
                              : 'Final Week ${controller.selectedGameweek.value} Winners',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey[900],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSeasonal
                          ? 'The official top 3 winners for the 2025/26 season.'
                          : 'Official prize winners for Week ${controller.selectedGameweek.value}.',
                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 20),
                    ...winners.map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _buildWinnerCard(context, controller, w),
                      ),
                    ),
                  ],
                )
              : isTournament
              ? _buildBracketWinnerSection(context, controller)
              : _buildContendersCards(context, controller, winners),
          const SizedBox(height: 32),
          // Prediction winner section — ONLY for seasonal
          if (isSeasonal) _buildPredictionWinnerSection(context, controller),
        ],
      ),
    );
  }

  /// Tournament Bracket Winner Section
  Widget _buildBracketWinnerSection(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    final winners = controller.bracketWinners;

    final hasSelectionResult = controller.lastBracketSelectionResult.isNotEmpty;

    if (winners.isEmpty && !hasSelectionResult) {
      return Center(
        child: Column(
          children: [
            const SizedBox(height: 40),
            Icon(
              Icons.emoji_events_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No FIFA 2026 winner yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Run the bracket selection engine to finalize the FIFA 2026 winner.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.stars, color: Colors.blue[700], size: 24),
            const SizedBox(width: 8),
            Text(
              'FIFA World Cup 2026 Bracket Winner',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[900],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Selection Summary
        Obx(() {
          final res = controller.lastBracketSelectionResult;
          if (res.isEmpty) return const SizedBox.shrink();

          final summary = res['summary'] as Map<String, dynamic>?;
          if (summary == null) return const SizedBox.shrink();

          return Container(
            margin: const EdgeInsets.only(bottom: 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue[100]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Last Selection Summary',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSummaryStat(
                      'Participants',
                      summary['totalParticipants']?.toString() ?? '0',
                    ),
                    _buildSummaryStat(
                      'Correct Winner',
                      summary['correctWinnerCount']?.toString() ?? '0',
                    ),
                    _buildSummaryStat(
                      'Top Score',
                      summary['topOverallScore']?.toString() ?? '0',
                    ),
                    _buildSummaryStat(
                      'Pool Size',
                      summary['selectionPoolSize']?.toString() ?? '0',
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
        ...winners.map((w) => _buildWinnerCard(context, controller, w)),

        // Top Performers / Best Losers (New)
        Obx(() {
          final res = controller.lastBracketSelectionResult;
          final top = res['topParticipants'] as List<dynamic>?;
          if (top == null || top.isEmpty) return const SizedBox.shrink();

          final isNoWinner = (res['summary']?['correctWinnerCount'] ?? 0) == 0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Text(
                isNoWinner
                    ? 'Top Performers (No one got final winner)'
                    : 'Other Top Performers',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ...top
                  .take(5)
                  .map(
                    (p) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_outline, size: 20),
                        ),
                        title: Text(p['displayName'] ?? 'Unknown'),
                        subtitle: Text(p['teamName'] ?? 'No Team'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${p['accuracyScore']} pts',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${p['participationCount']} pred',
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildSummaryStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Colors.blueGrey),
        ),
      ],
    );
  }

  /// Season Prediction Winner — shows finalized winner or input form to trigger selection
  Widget _buildPredictionWinnerSection(
    BuildContext context,
    AwardsManagementController controller,
  ) {
    return Obx(() {
      final isLoading = controller.isLoadingPredictionWinner.value;
      final isTriggering = controller.isTriggeringPredictionWinner.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Row(
            children: [
              Icon(
                Icons.psychology_outlined,
                color: Colors.grey[700],
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Seasonal Prediction Winner',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey[900],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Users who correctly predicted the Premier League champion.',
            style: TextStyle(fontSize: 13, color: Colors.grey[600]),
          ),
          const SizedBox(height: 16),

          // ── Finalized winner card ────────────────────────────────────────
          if (isLoading)
            const Center(child: CircularProgressIndicator())
          else if (controller.predictionWinners.isNotEmpty) ...[
            ...controller.predictionWinners
                .map(
                  (pw) => Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.psychology,
                              color: Colors.grey[700],
                              size: 32,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pw['winnerDisplayName'] ?? 'Unknown',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    pw['winnerTeamName'] ?? '',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.purple[700],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Prediction Winner',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Rank badge for prediction
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Rank ${pw['rank'] ?? 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[800],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Prize display for prediction
                        Builder(
                          builder: (context) {
                            final award = controller.getAwardForPosition(
                              pw['rank'] ?? 1,
                              'prediction',
                            );
                            if (award == null) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Winner's Award:",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[50],
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey[200]!,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        award.icon,
                                        size: 20,
                                        color: Colors.grey[700],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              award.title,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey[800],
                                              ),
                                            ),
                                            Text(
                                              award.prize,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const Divider(height: 1),
                        const SizedBox(height: 12),
                        _predictionInfoRow(
                          Icons.flag_outlined,
                          'Predicted Team',
                          pw['winnerPredictedTeam'] ??
                              pw['actualWinnerTeamName'] ??
                              'Unknown',
                          Colors.grey[700]!,
                        ),
                        const SizedBox(height: 8),
                        if ((pw['winnerPredictedAt'] as String? ?? '')
                            .isNotEmpty)
                          _predictionInfoRow(
                            Icons.schedule_outlined,
                            'Predicted on',
                            _formatDate(pw['winnerPredictedAt'] as String),
                            Colors.grey[700]!,
                          ),
                        const SizedBox(height: 8),
                        _predictionInfoRow(
                          Icons.group_outlined,
                          'Correct predictors',
                          '${pw['totalCorrectPredictors'] ?? 1} ${(pw['totalCorrectPredictors'] ?? 1) == 1 ? 'user' : 'users'} predicted correctly',
                          Colors.grey[700]!,
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            const SizedBox(height: 12),
            // Re-run button
            OutlinedButton.icon(
              onPressed: isTriggering
                  ? null
                  : () => controller.loadPredictionWinner(),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.grey[700],
                side: BorderSide(color: Colors.grey[300]!),
              ),
            ),
          ] else ...[
            // ── No winner yet — single button, champion auto-detected ────
            Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Click below to detect the Premier League champion from '
                    'standings and find who predicted it correctly.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ElevatedButton.icon(
                      onPressed: isTriggering
                          ? null
                          : () => controller.triggerPredictionWinner(),
                      icon: isTriggering
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.psychology, size: 18),
                      label: Text(
                        isTriggering
                            ? 'Processing...'
                            : 'Finalize Prediction Winner',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple[700],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 24,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _predictionInfoRow(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(String isoString) {
    try {
      final dt = DateTime.parse(isoString).toLocal();
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return isoString;
    }
  }

  /// Build FPL-style hero card for single winner (weekly or season champion)
  Widget _buildWinnerCard(
    BuildContext context,
    AwardsManagementController controller,
    Map<String, dynamic>? winner,
  ) {
    if (winner == null) {
      return const SizedBox.shrink();
    }

    final isSeasonal = controller.winnersType.value == 'season';
    final isTournament = controller.winnersType.value == 'tournament';
    final isSeasonComplete = controller.isSeasonComplete.value;
    final displayName = winner['displayName'] as String? ?? 'Unknown User';
    final teamName = winner['teamName'] as String? ?? 'No Team';
    final points =
        winner['points'] as int? ??
        winner['gameweekPoints'] as int? ??
        winner['totalPoints'] as int? ??
        0;
    final gameweek = winner['gameweek'] as int?;
    final rank = winner['rank'] as int? ?? 1;

    // Get the award for this position and category
    final category = isTournament
        ? 'tournament'
        : (isSeasonal ? 'season' : 'weekly');
    final award = controller.getAwardForPosition(rank, category);

    final title = isTournament
        ? 'FIFA World Cup 2026 Champion'
        : isSeasonal && isSeasonComplete
        ? 'Season Champion'
        : isSeasonal
        ? 'Current Seasonal Leader'
        : controller.isWinnerFinalized.value
        ? 'Final Week ${controller.selectedGameweek.value} Winner'
        : 'Weekly Leader (Live)';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Rank Badge
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: rank == 1 ? Colors.amber[100] : Colors.grey[100],
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: rank == 1 ? Colors.amber[900] : Colors.grey[700],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // User Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    teamName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: Colors.grey[600],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (award != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            award.icon,
                            size: 12,
                            color: AppTheme.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              award.prize,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Points display (Hidden for Tournament)
            if (!isTournament)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey[100]!),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$points',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[900],
                      ),
                    ),
                    Text(
                      'Points',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Current Seasonal Leaders — shows top 3 users currently leading (ongoing)
  Widget _buildContendersCards(
    BuildContext context,
    AwardsManagementController controller,
    List<Map<String, dynamic>> winners,
  ) {
    if (winners.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Row(
          children: [
            Icon(Icons.stars_outlined, color: Colors.amber[700], size: 22),
            const SizedBox(width: 8),
            Text(
              controller.winnersType.value == 'season'
                  ? 'Current Seasonal Leaders'
                  : 'Weekly Contenders (Live)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.grey[900],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          controller.winnersType.value == 'season'
              ? 'Top 3 users currently leading the seasonal rankings.'
              : 'Real-time leaders for Week ${controller.selectedGameweek.value}. These rankings may change until the week is finalized.',
          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
        ),
        const SizedBox(height: 20),
        ...winners
            .take(3)
            .map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildWinnerCard(context, controller, w),
              ),
            ),
      ],
    );
  }
}

/// Expandable table row widget for awards
class _ExpandableAwardRow extends StatefulWidget {
  final AwardModel award;
  final AwardsManagementController controller;
  final Function(AwardModel) onEdit;

  const _ExpandableAwardRow({
    required this.award,
    required this.controller,
    required this.onEdit,
  });

  @override
  State<_ExpandableAwardRow> createState() => _ExpandableAwardRowState();
}

class _ExpandableAwardRowState extends State<_ExpandableAwardRow> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Main table row
        InkWell(
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            color: _isExpanded ? Colors.grey[50] : Colors.white,
            child: Row(
              children: [
                // Award Type
                Expanded(
                  flex: 2,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: widget.award.category == 'weekly'
                              ? Colors.blue.shade50
                              : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          widget.award.category == 'tournament'
                              ? 'FIFA 2026'
                              : widget.award.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 13,
                            color: widget.award.category == 'weekly'
                                ? Colors.blue.shade700
                                : widget.award.category == 'tournament'
                                    ? Colors.purple.shade700
                                    : Colors.orange.shade700,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Position
                Expanded(
                  flex: 2,
                  child: Text(
                    widget.award.category == 'prediction'
                        ? 'Winner'
                        : widget.award.position != null
                        ? _getPositionShortLabel(widget.award.position!)
                        : '',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color:
                          widget.award.position != null ||
                              widget.award.category == 'prediction'
                          ? Colors.grey[800]
                          : Colors.grey[400],
                    ),
                  ),
                ),
                // Title - with icon
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Icon(
                        widget.award.icon,
                        size: 20,
                        color: widget.award.color,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.award.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[900],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                // Prize
                Expanded(
                  flex: 3,
                  child: Text(
                    widget.award.prize,
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Actions - only show if user has manage_awards permission
                Builder(
                  builder: (context) {
                    final adminAuth = Get.find<AdminAuthService>();
                    final canManageAwards = adminAuth.hasPermission(
                      'manage_awards',
                    );

                    if (!canManageAwards) {
                      return const SizedBox(width: 100);
                    }

                    return SizedBox(
                      width: 100,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.accentColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: IconButton(
                              icon: Icon(
                                Icons.edit,
                                size: 18,
                                color: AppTheme.accentColor,
                              ),
                              onPressed: () => widget.onEdit(widget.award),
                              tooltip: 'Edit',
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.delete,
                                size: 18,
                                color: Colors.red,
                              ),
                              onPressed: () => _showDeleteDialog(
                                context,
                                widget.award,
                                widget.controller,
                              ),
                              tooltip: 'Delete',
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                // Expand icon
                Icon(
                  _isExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Colors.grey[600],
                ),
              ],
            ),
          ),
        ),
        // Expanded details
        if (_isExpanded)
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[50],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Eligibility section
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 18,
                      color: Colors.grey[700],
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Eligibility',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[900],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 26),
                  child: Text(
                    widget.award.subtitle,
                    style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                  ),
                ),
                const SizedBox(height: 16),
                // Rules section
                if (widget.award.rules.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(Icons.rule, size: 18, color: Colors.grey[700]),
                      const SizedBox(width: 8),
                      Text(
                        'Rules',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[900],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...widget.award.rules
                      .map(
                        (rule) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(
                                  top: 6,
                                  right: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  rule,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[700],
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  const SizedBox(height: 16),
                ],
                // Notes section
                if (widget.award.notes != null &&
                    widget.award.notes!.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Colors.grey[700],
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Notes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[900],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Text(
                      widget.award.notes!,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[700],
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                // Additional info
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoChip(
                      context,
                      icon: Icons.calendar_today,
                      label: 'Created: ${_formatDate(widget.award.createdAt)}',
                    ),
                    const SizedBox(width: 12),
                    _buildInfoChip(
                      context,
                      icon: Icons.update,
                      label: 'Updated: ${_formatDate(widget.award.updatedAt)}',
                    ),
                    const SizedBox(width: 12),
                    _buildInfoChip(
                      context,
                      icon: widget.award.isActive
                          ? Icons.check_circle
                          : Icons.cancel,
                      label: widget.award.isActive ? 'Active' : 'Inactive',
                      color: widget.award.isActive ? Colors.green : Colors.red,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInfoChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color ?? Colors.grey[600]),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color ?? Colors.grey[700]),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _showDeleteDialog(
    BuildContext context,
    AwardModel award,
    AwardsManagementController controller,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Delete Award',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Are you sure you want to delete "${award.title}"?',
          style: const TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.black87),
            ),
          ),
          TextButton(
            onPressed: () {
              controller.deleteAward(award.id);
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// Helper method to format position short label (1st, 2nd, 3rd, etc.) without "Position"
  String _getPositionShortLabel(int position) {
    if (position >= 11 && position <= 13) {
      return '${position}th';
    }
    switch (position % 10) {
      case 1:
        return '${position}st';
      case 2:
        return '${position}nd';
      case 3:
        return '${position}rd';
      default:
        return '${position}th';
    }
  }
}
