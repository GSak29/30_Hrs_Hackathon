import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_panel.dart';
import '../services/translation_service.dart';
import 'login.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _db = FirebaseFirestore.instance;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  List<QueryDocumentSnapshot> _allNotifs = [];
  String _activeTab = 'unread'; // 'unread' or 'read'
  Set<String> _selectedIds = {};
  String? _expandedId;
  String _selectedLang = TranslationService.selectedLanguage;
  @override
  void initState() {
    super.initState();
    _listenNotifications();
  }

  void _listenNotifications() {
    _db
        .collection('notifications')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .listen((snapshot) {
          if (mounted) {
            setState(() {
              _allNotifs = snapshot.docs;
            });
          }
        });
  }

  Future<void> _handleLogout() async {
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _markAsRead(String notifId) async {
    try {
      await _db.collection('notifications').doc(notifId).update({
        'isRead': true,
        'read': true, // the React app sets both.
      });
      setState(() => _expandedId = null);
    } catch (e) {
      debugPrint("Error updating read status: $e");
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    try {
      WriteBatch batch = _db.batch();
      for (String id in _selectedIds) {
        batch.delete(_db.collection('notifications').doc(id));
      }
      await batch.commit();
      setState(() {
        _selectedIds.clear();
        _expandedId = null;
      });
    } catch (e) {
      debugPrint("Error deleting: $e");
    }
  }

  Future<void> _deleteAllRead() async {
    try {
      final readNotifs = _allNotifs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['isRead'] == true || data['read'] == true;
      }).toList();

      if (readNotifs.isEmpty) return;

      WriteBatch batch = _db.batch();
      for (var doc in readNotifs) {
        batch.delete(_db.collection('notifications').doc(doc.id));
      }
      await batch.commit();

      setState(() {
        _selectedIds.clear();
        _expandedId = null;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${readNotifs.length} read message(s) deleted.'),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error deleting all read: $e");
    }
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  List<QueryDocumentSnapshot> get _filteredList {
    return _allNotifs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final isRead = data['isRead'] == true;
      return _activeTab == 'unread' ? !isRead : isRead;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Notifications & Alerts',
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBase,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedLang,
                        icon: const Icon(LucideIcons.languages, size: 18),
                        onChanged: (String? newValue) async {
                          if (newValue != null) {
                            setState(() {
                              _selectedLang = newValue;
                            });
                            await TranslationService.setLanguage(newValue);
                          }
                        },
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'ta', child: Text('தமிழ்')),
                          DropdownMenuItem(value: 'hi', child: Text('हिंदी')),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Real-time system alerts and communication',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(LucideIcons.bell, color: AppColors.primaryBase, size: 20),
            const SizedBox(width: 8),
            Text(
              'Hardware Notification History',
              style: const TextStyle(
                fontFamily: 'Outfit',
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Tabs
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: ['unread', 'read'].map((t) {
                final count = _allNotifs
                    .where(
                      (doc) => t == 'read'
                          ? (doc.data() as Map)['isRead'] == true
                          : (doc.data() as Map)['isRead'] != true,
                    )
                    .length;
                return GestureDetector(
                  onTap: () => setState(() {
                    _activeTab = t;
                    _expandedId = null;
                    _selectedIds.clear();
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _activeTab == t
                              ? AppColors.primaryBase
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      '${t[0].toUpperCase()}${t.substring(1)} ($count)',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        color: _activeTab == t
                            ? AppColors.primaryBase
                            : AppColors.textSecondary,
                        fontWeight: _activeTab == t
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_activeTab == 'read') ...[
              if (_filteredList.isNotEmpty)
                IconButton(
                  onPressed: _deleteAllRead,
                  icon: const Icon(LucideIcons.listMinus, color: AppColors.dangerBase),
                  tooltip: 'Delete All Read',
                ),
              if (_filteredList.isNotEmpty)
                IconButton(
                  onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
                  icon: const Icon(LucideIcons.trash2, color: AppColors.dangerBase),
                  tooltip: 'Delete Selected',
                ),
            ],
          ],
        ),
        const Divider(),

        // Notifications list
        const SizedBox(height: 16),
        if (_filteredList.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32.0),
            child: Center(
              child: Text(
                'No notifications in this tab.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ..._filteredList.map((doc) => _buildNotifCard(doc)).toList(),
      ],
    );
  }

  Widget _buildNotifCard(QueryDocumentSnapshot docSnap) {
    final String id = docSnap.id;
    final Map<String, dynamic> data = docSnap.data() as Map<String, dynamic>;
    final bool isRead = data['isRead'] == true;
    final bool isExpanded = _expandedId == id;
    final bool isSelected = _selectedIds.contains(id);

    final String titleStr = data['title']?.toString() ?? 'Alert';
    final bool isAlert = titleStr.trim().toUpperCase() == 'ALERT';

    final Color backgroundColor = isAlert
        ? const Color(0x1AEF4444)
        : (isRead ? AppColors.surface : const Color(0x0D0EA5E9));
    final Color borderColor = isAlert ? AppColors.dangerBase : AppColors.border;
    final Color borderLeftColor = isAlert
        ? AppColors.dangerBase
        : (isRead ? AppColors.border : AppColors.primaryBase);

    return GestureDetector(
      onTap: () {
        setState(() {
          _expandedId = isExpanded ? null : id;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: borderLeftColor,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(12),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (_activeTab == 'read') ...[
                            Checkbox(
                              value: isSelected,
                              onChanged: (val) {
                                _toggleSelection(id);
                              },
                              activeColor: AppColors.primaryBase,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isRead
                                  ? const Color(0x1A94A3B8)
                                  : const Color(0x1A0EA5E9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              isRead ? 'Read' : 'New',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isRead
                                    ? AppColors.textMuted
                                    : AppColors.primaryBase,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (isAlert) ...[
                            const Icon(
                              LucideIcons.alertTriangle,
                              color: AppColors.dangerBase,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              TranslationService.translate(titleStr),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isAlert ? AppColors.dangerBase : null,
                              ),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${data['date'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                '${data['time'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        TranslationService.translate(data['message']?.toString() ?? ''),
                        maxLines: isExpanded ? null : 1,
                        overflow: isExpanded ? null : TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      if (isExpanded) ...[
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 8),
                        if (data['metadata'] != null) ...[
                          Text(
                            'Diagnostic Metadata',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0x0D0F172A),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              data['metadata'].toString(),
                              style: const TextStyle(
                                fontFamily: 'Courier',
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  setState(() => _expandedId = null),
                              icon: const Icon(LucideIcons.x, size: 16),
                              label: const Text('Close'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.secondaryBase,
                              ),
                            ),
                            if (!isRead) ...[
                              const SizedBox(width: 16),
                              ElevatedButton.icon(
                                onPressed: () => _markAsRead(id),
                                icon: const Icon(
                                  LucideIcons.checkCircle2,
                                  size: 16,
                                ),
                                label: const Text('Mark as Read'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryBase,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Icon(
                  isExpanded
                      ? LucideIcons.chevronDown
                      : LucideIcons.chevronRight,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
