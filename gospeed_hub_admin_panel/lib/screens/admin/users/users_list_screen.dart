import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../controllers/admin/users_management_controller.dart';
import '../../../services/admin/admin_services_init.dart';
import '../../../models/admin/admin_invite_model.dart';
import 'user_detail_view.dart';

/// User management screen with responsive design
class UsersListScreen extends StatefulWidget {
  const UsersListScreen({super.key});

  @override
  State<UsersListScreen> createState() => _UsersListScreenState();
}

class _UsersListScreenState extends State<UsersListScreen> {
  String? _selectedUserId;
  bool _selectedUserIsAdmin = false;
  Map<String, dynamic>? _selectedUserData;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Ensure controller loads data on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = Get.find<UsersManagementController>();
      _searchController.text = controller.searchQuery.value;
      controller.loadUsers();
      controller.loadUserCounts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectUser(Map<String, dynamic> user) {
    setState(() {
      _selectedUserId = user['id'] as String?;
      _selectedUserIsAdmin = user['isAdmin'] == true;
      _selectedUserData = user;
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedUserId = null;
      _selectedUserIsAdmin = false;
      _selectedUserData = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    Get.put(UsersManagementController());

    return GetX<UsersManagementController>(
      builder: (controller) {
        // Show user detail if selected, otherwise show list
        if (_selectedUserId != null) {
          return _buildUserDetailView(context);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User counts and filter buttons
              _buildUserStatsAndFilters(context, controller),
              const SizedBox(height: 24),
              // Search bar
              _buildSearchBar(context, controller),
              const SizedBox(height: 16),
              // Online users indicator
              _buildOnlineUsersIndicator(context, controller),
              const SizedBox(height: 24),
              // Pending Admin Invitations
              // The pending invites section is now opened via a modal button below.
              const SizedBox(height: 24),
              // Users list
              // Only show loading indicator on initial load, not during search
              Obx(() {
                if (controller.isLoading.value && controller.users.isEmpty) {
                  // Only show loading if we have no users (initial load)
                  return const Center(child: CircularProgressIndicator());
                }
                return _buildUsersList(context, controller);
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserStatsAndFilters(
    BuildContext context,
    UsersManagementController controller,
  ) {
    final adminAuth = getAdminAuthService();
    final canInvite = adminAuth.hasRole('super_admin');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Total users count
        Text(
          'Total Users: ${controller.totalUsers.value}',
          style: TextStyle(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 18,
              tablet: 20,
              desktop: 22,
            ),
            fontWeight: FontWeight.bold,
            color: Colors.grey[900],
          ),
        ),
        const SizedBox(height: 16),
        // Filter buttons
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildFilterChip(
              context,
              label: 'All (${controller.totalUsers.value})',
              isSelected: controller.selectedFilter.value == 'all',
              onTap: () => controller.setFilter('all'),
            ),
            _buildFilterChip(
              context,
              label: 'Admin (${controller.adminUsers.value})',
              isSelected: controller.selectedFilter.value == 'admin',
              onTap: () => controller.setFilter('admin'),
            ),
            _buildFilterChip(
              context,
              label: 'Normal (${controller.normalUsers.value})',
              isSelected: controller.selectedFilter.value == 'normal',
              onTap: () => controller.setFilter('normal'),
            ),
            _buildFilterChip(
              context,
              label: 'Online (${controller.onlineUsers.length})',
              isSelected: controller.selectedFilter.value == 'online',
              onTap: () => controller.setFilter('online'),
            ),
          ],
        ),
        if (canInvite) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ElevatedButton.icon(
                onPressed: () => _showInviteDialog(context, controller),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Invite Admin'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade50,
                  foregroundColor: Colors.blue.shade700,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showCreateAdminDialog(context, controller),
                icon: const Icon(Icons.person_add),
                label: const Text('Create Admin User'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade50,
                  foregroundColor: Colors.green.shade700,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              Obx(() => Stack(
                clipBehavior: Clip.none,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _showPendingInvitesDialog(context, controller),
                    icon: const Icon(Icons.mail_lock_outlined),
                    label: const Text('Pending Invites'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo.shade50,
                      foregroundColor: Colors.indigo.shade700,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                  if (controller.pendingInvites.isNotEmpty)
                    Positioned(
                      top: -5,
                      right: -5,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        child: Text(
                          '${controller.pendingInvites.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              )),
              PopupMenuButton<String>(
                onSelected: controller.exportUsers,
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'all',
                    child: ListTile(
                      leading: Icon(Icons.group),
                      title: Text('Export All Users'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'admin',
                    child: ListTile(
                      leading: Icon(Icons.admin_panel_settings),
                      title: Text('Export Admins Only'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'online',
                    child: ListTile(
                      leading: Icon(Icons.online_prediction),
                      title: Text('Export Online Only'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'normal',
                    child: ListTile(
                      leading: Icon(Icons.person_outline),
                      title: Text('Export Normal Users Only'),
                    ),
                  ),
                ],
                child: AbsorbPointer(
                  child: ElevatedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.download),
                    label: const Text('Export Excel'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade50,
                      foregroundColor: Colors.orange.shade700,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChip(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: Theme.of(context).colorScheme.primaryContainer,
      checkmarkColor: Theme.of(context).colorScheme.onPrimaryContainer,
    );
  }

  void _showPendingInvitesDialog(
    BuildContext context,
    UsersManagementController controller,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 800),
          padding: const EdgeInsets.all(24),
          child: Obx(() {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.mail_lock_outlined, color: Colors.indigo.shade700),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Pending Admin Invitations',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                Flexible(
                  child: controller.isLoadingInvites.value
                    ? const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
                    : controller.pendingInvites.isEmpty
                        ? Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.mail_outline, size: 48, color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                Text('No pending invitations', style: TextStyle(color: Colors.grey.shade500)),
                              ],
                            ),
                          ),
                        )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: controller.pendingInvites.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final invite = controller.pendingInvites[index];
                              return _buildPendingInviteItem(context, controller, invite);
                            },
                          ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildPendingInviteItem(
    BuildContext context,
    UsersManagementController controller,
    AdminInvite invite,
  ) {
    final dateStr = '${invite.createdAt.day}/${invite.createdAt.month}/${invite.createdAt.year}';
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.indigo.shade50,
            child: Icon(Icons.person_outline, color: Colors.indigo.shade400),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  invite.email,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        invite.role.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Sent: $dateStr',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _confirmCancelInvite(context, controller, invite),
            icon: const Icon(Icons.delete_outline, size: 20),
            color: Colors.red.shade600,
            tooltip: 'Revoke Invitation',
            style: IconButton.styleFrom(
              backgroundColor: Colors.red.shade50,
              padding: const EdgeInsets.all(8),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmCancelInvite(
    BuildContext context,
    UsersManagementController controller,
    AdminInvite invite,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Invitation'),
        content: Text('Are you sure you want to cancel the invitation for ${invite.email}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              controller.cancelAdminInvite(invite);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(

    BuildContext context,
    UsersManagementController controller,
  ) {
    if (_searchController.text != controller.searchQuery.value) {
      _searchController.value = TextEditingValue(
        text: controller.searchQuery.value,
        selection: TextSelection.collapsed(
          offset: controller.searchQuery.value.length,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Search Users',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _searchController,
          style: const TextStyle(color: Colors.black87, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search by name or email',
            hintStyle: const TextStyle(color: Colors.black54, fontSize: 14),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: controller.searchQuery.value.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      controller.search('');
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          onChanged: controller.search,
        ),
      ],
    );
  }

  Widget _buildOnlineUsersIndicator(
    BuildContext context,
    UsersManagementController controller,
  ) {
    return Obx(
      () => Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: const BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${controller.onlineUsers.length} Online',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(context),
              fontWeight: FontWeight.w500,
              color: Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsersList(
    BuildContext context,
    UsersManagementController controller,
  ) {
    return Obx(() {
      final users = controller.pagedUsers;
      // Don't show loading indicator during search - just show empty state or results
      if (controller.users.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(48.0),
            child: Text(
              'No users found',
              style: TextStyle(
                fontSize: Responsive.responsiveFontSize(context),
                color: Colors.grey[600],
              ),
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Users (${controller.users.length})',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.grey[900],
            ),
          ),
          const SizedBox(height: 16),
          ...users.map((user) {
            final isOnline = controller.onlineUsers.any(
              (u) => u['id'] == user['id'],
            );
            final isAdmin = user['isAdmin'] == true;
            final userRole = user['role'] as String?;
            final displayName = _resolveDisplayName(
              user,
              fallbackEmail: user['email'],
            );
            final email = user['email'] ?? '';

            return InkWell(
              onTap: () => _selectUser(user),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: user['photoURL'] != null
                          ? NetworkImage(user['photoURL'])
                          : null,
                      child: user['photoURL'] == null
                          ? Text(
                              displayName
                                  .toString()
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (isAdmin)
                                Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    userRole ?? 'Admin',
                                    style: const TextStyle(
                                      color: Colors.blue,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (isOnline)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const [
                                      CircleAvatar(
                                        radius: 4,
                                        backgroundColor: Colors.green,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Online',
                                        style: TextStyle(
                                          color: Colors.green,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            email,
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                      onSelected: (value) async {
                        if (value == 'delete') {
                          _confirmDeleteUser(context, controller, user);
                        } else if (value == 'copy') {
                          final email = user['email'] ?? '';
                          if (email.isNotEmpty) {
                            await Clipboard.setData(ClipboardData(text: email));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Email copied to clipboard'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        }
                      },
                      itemBuilder: (context) {
                        final adminAuth = getAdminAuthService();
                        final canManageUsers = adminAuth.hasPermission(
                          'manage_users',
                        );

                        final items = [
                          const PopupMenuItem(
                            value: 'copy',
                            child: Text('Copy email'),
                          ),
                        ];

                        // Only show delete option if user has manage_users permission
                        // AND it's NOT the current admin themselves
                        final currentAdminId = adminAuth.adminDocumentId;
                        if (canManageUsers && user['id'] != currentAdminId) {
                          items.add(
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Delete user',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          );
                        }

                        return items;
                      },
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
          const SizedBox(height: 16),
          _buildPaginationControls(context, controller),
        ],
      );
    });
  }

  Widget _buildPaginationControls(
    BuildContext context,
    UsersManagementController controller,
  ) {
    return Obx(() {
      if (controller.users.isEmpty) {
        return const SizedBox.shrink();
      }
      return Row(
        children: [
          Text(
            'Showing ${controller.pageStart}-${controller.pageEnd} of ${controller.users.length}',
            style: const TextStyle(color: Colors.black54),
          ),
          const Spacer(),
          IconButton(
            onPressed: controller.hasPreviousPage
                ? controller.goToPreviousPage
                : null,
            icon: const Icon(Icons.navigate_before),
          ),
          IconButton(
            onPressed: controller.hasNextPage ? controller.goToNextPage : null,
            icon: const Icon(Icons.navigate_next),
          ),
        ],
      );
    });
  }

  void _showCreateAdminDialog(
    BuildContext context,
    UsersManagementController controller,
  ) {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final displayNameController = TextEditingController();
    String selectedRole = 'admin';
    bool obscurePassword = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(24),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.person_add,
                          color: Colors.green.shade700,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Create Admin User',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Create a new admin user account with email and password',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Display Name Field
                    TextFormField(
                      controller: displayNameController,
                      decoration: InputDecoration(
                        labelText: 'Display Name *',
                        hintText: 'Enter display name',
                        prefixIcon: const Icon(Icons.person_outline),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.blue.shade400,
                            width: 2,
                          ),
                        ),
                        labelStyle: TextStyle(color: Colors.grey.shade700),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a display name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Email Field
                    TextFormField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email *',
                      hintText: 'admin@gospeedhub.com',
                        prefixIcon: const Icon(Icons.email_outlined),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.blue.shade400,
                            width: 2,
                          ),
                        ),
                        labelStyle: TextStyle(color: Colors.grey.shade700),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter an email';
                        }
                        if (!GetUtils.isEmail(value.trim())) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Password Field
                    TextFormField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Temporary Password *',
                        hintText: 'Enter temporary password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: () {
                            setState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.blue.shade400,
                            width: 2,
                          ),
                        ),
                        labelStyle: TextStyle(color: Colors.grey.shade700),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a password';
                        }
                        if (value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Role Dropdown
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: InputDecoration(
                        labelText: 'Role *',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.blue.shade400,
                            width: 2,
                          ),
                        ),
                        labelStyle: TextStyle(color: Colors.grey.shade700),
                      ),
                      style: const TextStyle(color: Colors.black87),
                      items: const [
                        DropdownMenuItem(
                          value: 'support',
                          child: Text('Support'),
                        ),
                        DropdownMenuItem(
                          value: 'moderator',
                          child: Text('Moderator'),
                        ),
                        DropdownMenuItem(value: 'admin', child: Text('Admin')),
                        DropdownMenuItem(
                          value: 'super_admin',
                          child: Text('Super Admin'),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          selectedRole = value ?? 'admin';
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () {
                            emailController.dispose();
                            passwordController.dispose();
                            displayNameController.dispose();
                            Navigator.of(ctx).pop();
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.grey.shade700,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        Obx(
                          () => ElevatedButton(
                            onPressed: controller.isCreatingAdmin.value
                                ? null
                                : () async {
                                    if (formKey.currentState?.validate() ??
                                        false) {
                                      final success = await controller
                                          .createAdminUser(
                                            email: emailController.text.trim(),
                                            password: passwordController.text,
                                            displayName: displayNameController
                                                .text
                                                .trim(),
                                            role: selectedRole,
                                          );
                                      if (success) {
                                        emailController.dispose();
                                        passwordController.dispose();
                                        displayNameController.dispose();
                                        Navigator.of(ctx).pop();
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: controller.isCreatingAdmin.value
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text('Create Admin'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showInviteDialog(
    BuildContext context,
    UsersManagementController controller,
  ) {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    String selectedRole = 'admin';

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(24),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.mail_outline,
                        color: Colors.blue.shade700,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Invite Admin',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Send an invitation email to create a new admin account',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: 'Admin Email *',
                      hintText: 'admin@example.com',
                      prefixIcon: const Icon(Icons.email_outlined),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.blue.shade400,
                          width: 2,
                        ),
                      ),
                      labelStyle: TextStyle(color: Colors.grey.shade700),
                    ),
                    style: const TextStyle(color: Colors.black87),
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter an email';
                      }
                      if (!GetUtils.isEmail(value.trim())) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedRole,
                    decoration: InputDecoration(
                      labelText: 'Role *',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.blue.shade400,
                          width: 2,
                        ),
                      ),
                      labelStyle: TextStyle(color: Colors.grey.shade700),
                    ),
                    style: const TextStyle(color: Colors.black87),
                    dropdownColor: Colors.white,
                    items: const [
                      DropdownMenuItem(
                        value: 'support',
                        child: Text('Support'),
                      ),
                      DropdownMenuItem(
                        value: 'moderator',
                        child: Text('Moderator'),
                      ),
                      DropdownMenuItem(value: 'admin', child: Text('Admin')),
                      DropdownMenuItem(
                        value: 'super_admin',
                        child: Text('Super Admin'),
                      ),
                    ],
                    onChanged: (value) {
                      selectedRole = value ?? 'admin';
                    },
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          emailController.dispose();
                          Navigator.of(ctx).pop();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.grey.shade700,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      Obx(
                        () => ElevatedButton(
                          onPressed: controller.isInviting.value
                              ? null
                              : () async {
                                  if (formKey.currentState?.validate() ??
                                      false) {
                                    final success = await controller
                                        .inviteAdmin(
                                          emailController.text,
                                          selectedRole,
                                        );
                                    if (success) {
                                      emailController.dispose();
                                      Navigator.of(ctx).pop();
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: controller.isInviting.value
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Text('Send Invite'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserDetailView(BuildContext context) {
    if (_selectedUserId == null) return const SizedBox.shrink();

    return UserDetailView(
      userId: _selectedUserId!,
      isAdminUser: _selectedUserIsAdmin,
      initialUserData: _selectedUserData,
      onBack: _clearSelection,
    );
  }

  void _confirmDeleteUser(
    BuildContext context,
    UsersManagementController controller,
    Map<String, dynamic> user,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Remove User'),
          content: Text(
            'Are you sure you want to remove ${_resolveDisplayName(user)}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await controller.deleteUser(user);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );
  }
}

String _resolveDisplayName(Map<String, dynamic> user, {dynamic fallbackEmail}) {
  final raw = (user['displayName'] ?? '').toString().trim();
  if (raw.isNotEmpty) {
    return raw;
  }

  final email = (fallbackEmail ?? user['email'] ?? '').toString().trim();
  if (email.isNotEmpty) {
    return email;
  }

  return 'Unnamed user';
}
