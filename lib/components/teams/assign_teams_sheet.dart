import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../models/team_model.dart';
import '../../services/app_toast.dart';
import '../../services/friend_service.dart';
import '../../services/team_service.dart';
import '../../utils/theme_provider.dart';
import '../shared/app_avatar.dart';
import 'create_team_sheet.dart';
import 'team_avatar_stack.dart';

/// Modal bottom sheet allowing a user to assign or unassign a squadmate
/// across multiple Teams in a single atomic save, with inline team creation.
class AssignTeamsSheet extends StatefulWidget {
  final String myUid;
  final String friendUid;
  final String friendName;
  final String? friendAvatarUrl;
  final Color friendAvatarColor;

  /// Optional pre-loaded teams (primarily for testing or avoiding redundant reads).
  final List<TeamCircle>? initialTeams;

  /// Optional pre-loaded circle IDs the friend currently belongs to.
  final Set<String>? initialSelectedCircleIds;

  /// Optional override for creating a new team (defaults to [TeamService.createTeam]).
  final Future<String> Function(String name)? onCreateTeam;

  /// Optional override for persisting team selections (defaults to [FriendService.updateFriendCircles]).
  final Future<void> Function(List<String> circleIds)? onSave;

  /// Optional callback invoked after changes are saved.
  final ValueChanged<List<String>>? onSaved;

  const AssignTeamsSheet({
    super.key,
    required this.myUid,
    required this.friendUid,
    required this.friendName,
    this.friendAvatarUrl,
    required this.friendAvatarColor,
    this.initialTeams,
    this.initialSelectedCircleIds,
    this.onCreateTeam,
    this.onSave,
    this.onSaved,
  });

  /// Presents the [AssignTeamsSheet] modal bottom sheet and returns the saved
  /// list of circle IDs, or `null` if dismissed without saving.
  static Future<List<String>?> show(
    BuildContext context, {
    required String myUid,
    required String friendUid,
    required String friendName,
    String? friendAvatarUrl,
    required Color friendAvatarColor,
    List<TeamCircle>? initialTeams,
    Set<String>? initialSelectedCircleIds,
    Future<String> Function(String name)? onCreateTeam,
    Future<void> Function(List<String> circleIds)? onSave,
    ValueChanged<List<String>>? onSaved,
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => AssignTeamsSheet(
        myUid: myUid,
        friendUid: friendUid,
        friendName: friendName,
        friendAvatarUrl: friendAvatarUrl,
        friendAvatarColor: friendAvatarColor,
        initialTeams: initialTeams,
        initialSelectedCircleIds: initialSelectedCircleIds,
        onCreateTeam: onCreateTeam,
        onSave: onSave,
        onSaved: onSaved,
      ),
    );
  }

  @override
  State<AssignTeamsSheet> createState() => _AssignTeamsSheetState();
}

class _AssignTeamsSheetState extends State<AssignTeamsSheet> {
  List<TeamCircle> _teams = [];
  Set<String> _initialSelectedIds = {};
  final Set<String> _selectedIds = {};
  final Set<String> _newlyCreatedIds = {};

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.initialTeams != null && widget.initialSelectedCircleIds != null) {
      _applyLoadedData(
        widget.initialTeams!,
        widget.initialSelectedCircleIds!,
      );
    } else {
      _loadTeamsAndMembership();
    }
  }

  void _applyLoadedData(List<TeamCircle> teams, Set<String> selectedIds) {
    final sortedTeams = List<TeamCircle>.from(teams)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final validTeamIds = sortedTeams.map((t) => t.id).toSet();
    final filteredSelected = selectedIds.intersection(validTeamIds);

    _teams = sortedTeams;
    _initialSelectedIds = Set<String>.from(filteredSelected);
    _selectedIds
      ..clear()
      ..addAll(filteredSelected);
    _isLoading = false;
    _loadError = null;
  }

  Future<void> _loadTeamsAndMembership() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final results = await Future.wait([
        if (widget.initialTeams == null)
          firestore
              .collection('users')
              .doc(widget.myUid)
              .collection('circles')
              .orderBy('name')
              .get(),
        if (widget.initialSelectedCircleIds == null)
          firestore
              .collection('users')
              .doc(widget.myUid)
              .collection('friends')
              .doc(widget.friendUid)
              .get(),
      ]);

      int idx = 0;
      final List<TeamCircle> loadedTeams;
      if (widget.initialTeams != null) {
        loadedTeams = widget.initialTeams!;
      } else {
        final circlesSnap = results[idx++] as QuerySnapshot;
        loadedTeams =
            circlesSnap.docs.map((d) => TeamCircle.fromFirestore(d)).toList();
      }

      final Set<String> loadedSelected;
      if (widget.initialSelectedCircleIds != null) {
        loadedSelected = widget.initialSelectedCircleIds!;
      } else {
        final friendDoc = results[idx] as DocumentSnapshot;
        final data = friendDoc.data() as Map<String, dynamic>? ?? {};
        loadedSelected = data['circles'] is List
            ? Set<String>.from(data['circles'] as List)
            : <String>{};
      }

      if (!mounted) return;
      setState(() {
        _applyLoadedData(loadedTeams, loadedSelected);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = "Couldn't load teams. Tap to retry.";
      });
    }
  }

  bool get _hasChanges {
    if (_selectedIds.length != _initialSelectedIds.length) return true;
    return !_selectedIds.containsAll(_initialSelectedIds);
  }

  String get _subtitleText {
    if (_isLoading) return "Loading teams...";
    if (_loadError != null) return "Could not load teams";
    if (_teams.isEmpty) return "Create a team to group your squad";
    if (_selectedIds.isEmpty) return "Not in any teams yet";
    if (_selectedIds.length == 1) {
      final teamId = _selectedIds.first;
      final match = _teams.where((t) => t.id == teamId);
      if (match.isNotEmpty) {
        return "In ${match.first.name}";
      }
      return "In 1 team";
    }
    return "In ${_selectedIds.length} teams";
  }

  String get _saveButtonLabel {
    if (!_hasChanges) return "Save Changes";
    if (_selectedIds.isEmpty) return "Remove from All Teams";
    final count = _selectedIds.length;
    return "Save ($count ${count == 1 ? 'Team' : 'Teams'})";
  }

  Future<void> _handleCreateNewTeam() async {
    String? createdName;
    final newCircleId = await CreateTeamSheet.showCreate<String>(
      context: context,
      onCreated: (name) async {
        createdName = name.trim();
        if (widget.onCreateTeam != null) {
          return await widget.onCreateTeam!(createdName!);
        }
        return await TeamService.createTeam(
          uid: widget.myUid,
          name: createdName!,
        );
      },
    );

    if (newCircleId == null || !mounted) return;

    final resolvedName =
        (createdName != null && createdName!.isNotEmpty)
            ? createdName!
            : 'New Team';

    HapticFeedback.lightImpact();
    setState(() {
      final exists = _teams.any((t) => t.id == newCircleId);
      if (!exists) {
        _teams.add(TeamCircle(id: newCircleId, name: resolvedName));
        _teams.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      }
      _selectedIds.add(newCircleId);
      _newlyCreatedIds.add(newCircleId);
    });
  }

  Future<void> _handleSave() async {
    if (!_hasChanges || _isSaving) return;

    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);

    final orderedIds = _teams
        .where((t) => _selectedIds.contains(t.id))
        .map((t) => t.id)
        .toList();

    try {
      if (widget.onSave != null) {
        await widget.onSave!(orderedIds);
      } else {
        await FriendService.updateFriendCircles(
          myUid: widget.myUid,
          friendUid: widget.friendUid,
          circleIds: orderedIds,
        );
      }

      if (!mounted) return;
      widget.onSaved?.call(orderedIds);

      final String toastMessage;
      if (orderedIds.isEmpty) {
        toastMessage = "Removed ${widget.friendName} from all teams.";
      } else if (orderedIds.length == 1) {
        final teamName =
            _teams.firstWhere((t) => t.id == orderedIds.first).name;
        toastMessage = "${widget.friendName} is now in $teamName!";
      } else {
        toastMessage =
            "${widget.friendName} is now in ${orderedIds.length} teams!";
      }

      Navigator.pop(context, orderedIds);
      AppToast.success(toastMessage);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppToast.error("Could not update teams. Please try again.");
    }
  }

  void _toggleTeam(String circleId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedIds.contains(circleId)) {
        _selectedIds.remove(circleId);
      } else {
        _selectedIds.add(circleId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: widget.friendAvatarColor.withValues(alpha: 0.4),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: AppAvatar(
                      radius: 24,
                      avatarColor: widget.friendAvatarColor,
                      avatarUrl: widget.friendAvatarUrl,
                      displayName: widget.friendName,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Assign ${widget.friendName}",
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            letterSpacing: -0.4,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitleText,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _selectedIds.isNotEmpty
                                ? primaryColor
                                : (isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!_isLoading && _teams.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: _isSaving ? null : _handleCreateNewTeam,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, size: 16, color: primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              "New",
                              style: TextStyle(
                                color: primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(),
              )
            else if (_loadError != null)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 40,
                        color:
                            isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLoading = true;
                            _loadError = null;
                          });
                          _loadTeamsAndMembership();
                        },
                        child: const Text(
                          "Retry",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_teams.isEmpty)
              Flexible(
                child: SingleChildScrollView(
                  child: _buildEmptyState(isDark, primaryColor),
                ),
              )
            else ...[
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: _teams.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final team = _teams[index];
                    final isSelected = _selectedIds.contains(team.id);
                    final isNew = _newlyCreatedIds.contains(team.id);

                    return _buildTeamRow(
                      context: context,
                      team: team,
                      isSelected: isSelected,
                      isNew: isNew,
                      isDark: isDark,
                      primaryColor: primaryColor,
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: (_hasChanges && !_isSaving) ? _handleSave : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: themeProvider.onPrimaryColor,
                      disabledBackgroundColor: isDark
                          ? Colors.grey.shade800
                          : Colors.grey.shade200,
                      disabledForegroundColor: isDark
                          ? Colors.grey.shade500
                          : Colors.grey.shade500,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: _hasChanges ? 2 : 0,
                    ),
                    child: _isSaving
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: themeProvider.onPrimaryColor,
                            ),
                          )
                        : Text(
                            _saveButtonLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, Color primaryColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Symbols.circles,
              size: 40,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "No Teams Yet",
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Group your squad into teams to invite the right crew in one tap.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton.icon(
              onPressed: _handleCreateNewTeam,
              icon: const Icon(Icons.add),
              label: const Text(
                "Create Your First Team",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: themeProvider.onPrimaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamRow({
    required BuildContext context,
    required TeamCircle team,
    required bool isSelected,
    required bool isNew,
    required bool isDark,
    required Color primaryColor,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${team.name}, ${isSelected ? 'selected' : 'not selected'}',
      child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: isSelected
            ? primaryColor.withValues(alpha: isDark ? 0.16 : 0.08)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? primaryColor.withValues(alpha: 0.65)
              : (isDark ? Colors.grey.shade800 : Colors.grey.shade200),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isSaving ? null : () => _toggleTeam(team.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                TeamAvatarStack(myUid: widget.myUid, circleId: team.id),
                const SizedBox(width: 14),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          team.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isNew) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "NEW",
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check_circle,
                          key: const ValueKey('selected'),
                          color: primaryColor,
                          size: 28,
                        )
                      : Icon(
                          Icons.circle_outlined,
                          key: const ValueKey('unselected'),
                          color: isDark
                              ? Colors.grey.shade600
                              : Colors.grey.shade400,
                          size: 28,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
