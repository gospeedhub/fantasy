import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../controllers/admin/awards_management_controller.dart';
import '../../../models/admin/award_model.dart';
import '../../../services/toast_service.dart';
import '../../../services/admin/admin_auth_service.dart';

/// Award management screen with responsive design
class AwardsListScreen extends StatefulWidget {
  const AwardsListScreen({super.key});

  @override
  State<AwardsListScreen> createState() => _AwardsListScreenState();
}

class _AwardsListScreenState extends State<AwardsListScreen> with SingleTickerProviderStateMixin {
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
                padding: Responsive.responsivePadding(context),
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
                            onTap: () => controller.loadAwards(category: 'weekly'),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            label: 'Season',
                            isSelected: controller.selectedCategory == 'season',
                            onTap: () => controller.loadAwards(category: 'season'),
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
                            isSelected: controller.winnersType.value == 'weekly',
                            onTap: () => controller.switchWinnersType('weekly'),
                          ),
                          const SizedBox(width: 8),
                          _buildWinnersTypeChip(
                            context,
                            label: 'Season',
                            isSelected: controller.winnersType.value == 'season',
                            onTap: () => controller.switchWinnersType('season'),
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

  Widget _buildHeader(BuildContext context, AwardsManagementController controller) {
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
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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

  Widget _buildAwardsList(BuildContext context, AwardsManagementController controller) {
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
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
              ),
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
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: Colors.grey[200],
              ),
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
        border: Border(
          bottom: BorderSide(color: Colors.grey[300]!, width: 1),
        ),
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
    
    final titleController = TextEditingController(text: existingAward?.title ?? '');
    final subtitleController = TextEditingController(text: existingAward?.subtitle ?? '');
    final prizeController = TextEditingController(text: existingAward?.prize ?? '');
    final notesController = TextEditingController(text: existingAward?.notes ?? '');
    
    final rulesController = TextEditingController(
      text: existingAward?.rules.join('\n') ?? '',
    );
    
    String selectedCategory = existingAward?.category ?? 'weekly';
    String selectedIconCode = _getIconName(existingAward?.iconCode ?? 0xe227);
    int? selectedPosition = existingAward?.position;
    // Use constant color - AppTheme.accentColor for all awards
    final constantColorHex = '#${AppTheme.accentColor.value.toRadixString(16).substring(2).toUpperCase()}';
    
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
          content: SingleChildScrollView(
            child: SizedBox(
              width: Responsive.isDesktop(context) ? 500 : double.maxFinite,
      child: Column(
                mainAxisSize: MainAxisSize.min,
        children: [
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    style: const TextStyle(color: Colors.black87),
                    dropdownColor: Colors.white,
                    icon: Icon(Icons.arrow_drop_down, color: Colors.black87),
                    items: const [
                      DropdownMenuItem(
                        value: 'weekly',
                        child: Text('Weekly', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'season',
                        child: Text('Season', style: TextStyle(color: Colors.black87)),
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
                      helperText: 'Select which rank this award is for (1st, 2nd, or 3rd)',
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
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
                  TextField(
                    controller: titleController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Title',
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Subtitle
                  TextField(
                    controller: subtitleController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Subtitle',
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  // Prize
                  TextField(
                    controller: prizeController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Prize',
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Rules
                  TextField(
                    controller: rulesController,
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      labelText: 'Rules (one per line)',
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    maxLines: 4,
                  ),
                  const SizedBox(height: 16),
                  // Notes
                  TextField(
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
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
                        borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
                      ),
                    ),
                    style: const TextStyle(color: Colors.black87),
                    dropdownColor: Colors.white,
                    icon: Icon(Icons.arrow_drop_down, color: Colors.black87),
                    items: const [
                      DropdownMenuItem(
                        value: 'emoji_events',
                        child: Text('Trophy', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'star',
                        child: Text('Star', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'trending_up',
                        child: Text('Trending Up', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'shield',
                        child: Text('Shield', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'swap_horiz',
                        child: Text('Swap', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'star_border',
                        child: Text('Star Border', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'new_releases',
                        child: Text('New Releases', style: TextStyle(color: Colors.black87)),
                      ),
                      DropdownMenuItem(
                        value: 'calendar_today',
                        child: Text('Calendar', style: TextStyle(color: Colors.black87)),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => selectedIconCode = value!);
                    },
                  ),
                ],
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
                final rules = rulesController.text
                    .split('\n')
                    .where((r) => r.trim().isNotEmpty)
                    .toList();
                
                if (titleController.text.isEmpty ||
                    subtitleController.text.isEmpty ||
                    prizeController.text.isEmpty ||
                    rules.isEmpty) {
                  ToastService.showError('Please fill in all required fields');
                  return;
                }
                
                final award = AwardModel.fromScreenFormat(
                  id: existingAward?.id ?? 'award_${DateTime.now().millisecondsSinceEpoch}',
                  title: titleController.text.trim(),
                  subtitle: subtitleController.text.trim(),
                  iconCode: _getIconCode(selectedIconCode),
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

  /// Helper method to convert icon name to icon code
  int _getIconCode(String iconName) {
    const iconMap = {
      'emoji_events': 0xe227,
      'star': 0xe838,
      'trending_up': 0xe8e5,
      'shield': 0xe9e0,
      'swap_horiz': 0xe8d4,
      'star_border': 0xe83a,
      'new_releases': 0xe031,
      'calendar_today': 0xe935,
    };
    return iconMap[iconName] ?? 0xe227; // Default to emoji_events
  }

  /// Helper method to convert icon code to icon name
  String _getIconName(int iconCode) {
    const iconMap = {
      0xe227: 'emoji_events',
      0xe838: 'star',
      0xe8e5: 'trending_up',
      0xe9e0: 'shield',
      0xe8d4: 'swap_horiz',
      0xe83a: 'star_border',
      0xe031: 'new_releases',
      0xe935: 'calendar_today',
    };
    return iconMap[iconCode] ?? 'emoji_events'; // Default to emoji_events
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
  Widget _buildWinnersTab(BuildContext context, AwardsManagementController controller) {
    return Column(
      children: [
        // Winners header with filters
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
              const Spacer(),
              // Season status indicator (only for seasonal)
              if (controller.winnersType.value == 'season')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: controller.isSeasonComplete.value 
                        ? Colors.green[50] 
                        : Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: controller.isSeasonComplete.value 
                          ? Colors.green[300]! 
                          : Colors.blue[300]!,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        controller.isSeasonComplete.value 
                            ? Icons.check_circle 
                            : Icons.trending_up,
                        size: 16,
                        color: controller.isSeasonComplete.value 
                            ? Colors.green[700] 
                            : Colors.blue[700],
                      ),
                      const SizedBox(width: 6),
                      Text(
                        controller.isSeasonComplete.value 
                            ? 'Season Complete' 
                            : 'Season Ongoing',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: controller.isSeasonComplete.value 
                              ? Colors.green[700] 
                              : Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                ),
              // Week filter (only for weekly)
              if (controller.winnersType.value == 'weekly')
                Row(
                  children: [
                    Text(
                      'Week: ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: DropdownButton<int>(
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
                              'GW $gw',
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

  Widget _buildWinnersList(BuildContext context, AwardsManagementController controller) {
    final winners = controller.winnersType.value == 'weekly'
        ? controller.weeklyWinners
        : controller.seasonalWinners;

    if (winners.isEmpty) {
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
              'No winners found',
                        style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                          color: Colors.grey[900],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              controller.winnersType.value == 'weekly'
                  ? controller.selectedGameweek.value == 0
                      ? 'Please select a gameweek'
                      : 'No winners for this gameweek yet'
                  : controller.isSeasonComplete.value
                      ? 'Season complete - Winner will appear here'
                      : 'Season ongoing - Top contenders will appear here',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
              ),
            ),
          ],
        ),
      );
    }

    final isSeasonal = controller.winnersType.value == 'season';
    final isSeasonComplete = controller.isSeasonComplete.value;

    // FPL-style card design for winners
    return Container(
      margin: Responsive.responsivePadding(context),
      child: isSeasonal && !isSeasonComplete && winners.length > 1
          ? _buildContendersCards(context, controller, winners)
          : _buildWinnerCard(context, controller, winners.isNotEmpty ? winners[0] : null),
    );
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
    final isSeasonComplete = controller.isSeasonComplete.value;
    final displayName = winner['displayName'] as String? ?? 'Unknown User';
    final teamName = winner['teamName'] as String? ?? 'Unknown Team';
    final points = winner['points'] as int? ?? winner['gameweekPoints'] as int? ?? winner['totalPoints'] as int? ?? 0;
    final gameweek = winner['gameweek'] as int?;
    final rank = winner['rank'] as int? ?? 1;
    
    // Get the award for this position and category
    final category = isSeasonal ? 'season' : 'weekly';
    final award = controller.getAwardForPosition(rank, category);
    
    final title = isSeasonal && isSeasonComplete
        ? 'Season Champion'
        : isSeasonal
            ? 'Current Leader'
            : 'Week ${controller.selectedGameweek.value} Winner';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            // Title
            Row(
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  color: Colors.grey[700],
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 20,
                        tablet: 22,
                        desktop: 24,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[900],
                    ),
                  ),
                ),
                if (gameweek != null)
          Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'GW $gameweek',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            // Winner info
            Row(
              children: [
                // Trophy icon
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.emoji_events_outlined,
                    size: 32,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(width: 20),
                // User details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 22,
                            tablet: 24,
                            desktop: 26,
                          ),
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[900],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        teamName,
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 16,
                            tablet: 17,
                            desktop: 18,
                          ),
                          fontWeight: FontWeight.w400,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                // Award badge (Prize) - in the middle
                if (award != null) ...[
                  const SizedBox(width: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.accentColor.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Prize',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              award.icon,
                              size: 16,
                              color: AppTheme.accentColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    award.title,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey[900],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    award.prize,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
                // Points
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey[200]!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$points',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 24,
                            tablet: 26,
                            desktop: 28,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[900],
                        ),
                      ),
                      Text(
                        'Points',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Build cards for top 3 contenders (season ongoing)
  Widget _buildContendersCards(
    BuildContext context,
    AwardsManagementController controller,
    List<Map<String, dynamic>> winners,
  ) {
    return Column(
      children: winners.asMap().entries.map((entry) {
        final index = entry.key;
        final winner = entry.value;
        final rank = winner['rank'] as int? ?? (index + 1);
        final displayName = winner['displayName'] as String? ?? 'Unknown User';
        final teamName = winner['teamName'] as String? ?? 'Unknown Team';
        final points = winner['points'] as int? ?? winner['totalPoints'] as int? ?? 0;
        
        // Get the award for this position and category (seasonal)
        final award = controller.getAwardForPosition(rank, 'season');

        // Different styling for top 3 positions
        Color cardColor;
        Color textColor;
        IconData medalIcon;
        Color medalColor;

        if (rank == 1) {
          cardColor = Colors.amber[50]!;
          textColor = Colors.amber[900]!;
          medalIcon = Icons.emoji_events;
          medalColor = Colors.amber[700]!;
        } else if (rank == 2) {
          cardColor = Colors.grey[100]!;
          textColor = Colors.grey[800]!;
          medalIcon = Icons.emoji_events;
          medalColor = Colors.grey[500]!;
        } else {
          cardColor = Colors.brown[50]!;
          textColor = Colors.brown[800]!;
          medalIcon = Icons.emoji_events;
          medalColor = Colors.brown[400]!;
        }

        return Container(
          margin: EdgeInsets.only(
            bottom: index < winners.length - 1 ? 16 : 0,
          ),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: rank == 1 ? Colors.amber[300]! : Colors.grey[300]!,
              width: rank == 1 ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Rank badge
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: rank == 1 
                        ? Colors.amber[100] 
                        : rank == 2 
                            ? Colors.grey[200] 
                            : Colors.brown[100],
                    shape: BoxShape.circle,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        medalIcon,
                        color: medalColor,
                    size: 28,
                  ),
                      Text(
                        '#$rank',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                // User info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 20,
                            tablet: 22,
                            desktop: 24,
                          ),
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        teamName,
                        style: TextStyle(
                          fontSize: 16,
                          color: textColor.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                // Award badge (if award exists for this position)
                if (award != null) ...[
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.accentColor.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          award.icon,
                          size: 14,
                          color: AppTheme.accentColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                award.title,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                award.prize,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: textColor.withOpacity(0.7),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // Points
                      Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$points',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 26,
                            tablet: 28,
                            desktop: 30,
                          ),
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'Points',
                        style: TextStyle(
                          fontSize: 13,
                          color: textColor.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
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
                          widget.award.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 13,
                            color: widget.award.category == 'weekly'
                                ? Colors.blue.shade700 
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
                    widget.award.position != null
                        ? _getPositionShortLabel(widget.award.position!)
                        : 'N/A',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: widget.award.position != null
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
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[700],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Actions - only show if user has manage_awards permission
                Builder(
                  builder: (context) {
                    final adminAuth = Get.find<AdminAuthService>();
                    final canManageAwards = adminAuth.hasPermission('manage_awards');
                    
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
                  _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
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
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Rules section
                if (widget.award.rules.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.rule,
                        size: 18,
                      color: Colors.grey[700],
                    ),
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
                  ...widget.award.rules.map((rule) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(top: 6, right: 12),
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
                  )).toList(),
                  const SizedBox(height: 16),
                ],
                // Notes section
                if (widget.award.notes != null && widget.award.notes!.isNotEmpty) ...[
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
          Icon(
            icon,
            size: 14,
            color: color ?? Colors.grey[600],
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color ?? Colors.grey[700],
            ),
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
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w700,
          ),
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
