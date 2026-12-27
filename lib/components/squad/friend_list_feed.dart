import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:tftiapp/models/team_model.dart';
import 'package:tftiapp/services/app_toast.dart';
import 'package:tftiapp/services/team_service.dart';
import 'package:tftiapp/services/user_cache_repository.dart';
import 'package:tftiapp/services/contact_resolver.dart';
import 'package:tftiapp/services/contact_service.dart';
import 'package:tftiapp/utils/event_service.dart';
import '../teams/assign_teams_sheet.dart';
import 'friend_list_tile.dart';

class FriendListFeed extends StatefulWidget {
  final String myUid;
  final bool isDark;
  final Color primaryColor;
  final bool sortByScore;
  final Set<String> removedFriendUids;
  final VoidCallback onToggleSort;
  final Function(String) onFriendRemoved;
  final List<Widget> headerSlivers;

  const FriendListFeed({
    super.key,
    required this.myUid,
    required this.isDark,
    required this.primaryColor,
    required this.sortByScore,
    required this.removedFriendUids,
    required this.onToggleSort,
    required this.onFriendRemoved,
    this.headerSlivers = const [],
  });

  @override
  State<FriendListFeed> createState() => _FriendListFeedState();
}

class _FriendListFeedState extends State<FriendListFeed> {
  late Stream<DocumentSnapshot> _myUserStream;
  late Stream<List<TeamCircle>> _teamsStream;
  late Stream<QuerySnapshot> _friendsStream;

  Future<List<Map<String, dynamic>>>? _sortedFriendsFuture;
  String? _lastFriendsKey;
  List<Map<String, dynamic>>? _lastResolvedFriends;

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  @override
  void didUpdateWidget(covariant FriendListFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.myUid != widget.myUid) {
      _lastFriendsKey = null;
      _sortedFriendsFuture = null;
      _lastResolvedFriends = null;
      _initStreams();
    } else if (oldWidget.sortByScore != widget.sortByScore) {
      _lastFriendsKey = null;
    }
  }

  void _initStreams() {
    _myUserStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.myUid)
        .snapshots();
    _teamsStream = TeamService.teamsStream(widget.myUid);
    _friendsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.myUid)
        .collection('friends')
        .snapshots();
  }

  Future<List<Map<String, dynamic>>> _fetchAndSortFriends(
    List<DocumentSnapshot> docs,
  ) async {
    final uids = docs.map((doc) => doc.id).toList();
    final userMap = await UserCacheRepository.instance.getUsers(uids);

    final List<Map<String, dynamic>> list = [];
    for (final doc in docs) {
      final profile = userMap[doc.id];
      if (profile != null) {
        final data = profile.toMap();
        data['uid'] = doc.id;
        final docData = doc.data() as Map<String, dynamic>? ?? {};
        data['isGoated'] = docData['isGoated'] ?? false;
        data['circles'] = docData['circles'] is List
            ? List<String>.from(docData['circles'] as List)
            : <String>[];
        final phone = ContactHelper.pickPhone([
          docData['phoneNumber'],
          data['phoneNumber'],
        ]);
        data['phoneNumber'] = phone;
        list.add(data);
      }
    }

    String getEffectiveName(Map<String, dynamic> item) {
      final phone = item['phoneNumber'] as String?;
      final fallback = (item['displayName'] ?? '').toString();
      final resolvedName = ContactResolver.instance.resolveMiniProfileName(
        phone,
        fallbackName: fallback,
      );
      if (resolvedName != null && resolvedName.trim().isNotEmpty) {
        return resolvedName.trim().toLowerCase();
      }
      return fallback.toLowerCase();
    }

    if (widget.sortByScore) {
      list.sort((a, b) {
        final double scoreA = ((a['hp'] ?? 0) * 0.6) + ((a['mana'] ?? 0) * 0.4);
        final double scoreB = ((b['hp'] ?? 0) * 0.6) + ((b['mana'] ?? 0) * 0.4);
        int result = scoreB.compareTo(scoreA);
        if (result == 0) {
          return getEffectiveName(a).compareTo(getEffectiveName(b));
        }
        return result;
      });
    } else {
      list.sort((a, b) => getEffectiveName(a).compareTo(getEffectiveName(b)));
    }
    _lastResolvedFriends = list;
    return list;
  }

  Future<List<Map<String, dynamic>>> _getOrCreateSortedFuture(
    List<DocumentSnapshot> docs,
  ) {
    final keyBuffer = StringBuffer()
      ..write(widget.sortByScore ? 'score|' : 'az|')
      ..write(ContactResolver.instance.miniProfileFormat.index)
      ..write('|');
    for (final doc in docs) {
      final d = doc.data() as Map<String, dynamic>? ?? const {};
      final circles = d['circles'] is List
          ? (d['circles'] as List).join(',')
          : '';
      keyBuffer
        ..write(doc.id)
        ..write(':')
        ..write(d['isGoated'] == true ? '1' : '0')
        ..write(':')
        ..write(circles)
        ..write(';');
    }
    final key = keyBuffer.toString();
    if (_sortedFriendsFuture == null || _lastFriendsKey != key) {
      _lastFriendsKey = key;
      _sortedFriendsFuture = _fetchAndSortFriends(docs);
    }
    return _sortedFriendsFuture!;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ContactResolver.instance,
      builder: (context, _) {
        return StreamBuilder<DocumentSnapshot>(
          stream: _myUserStream,
          builder: (context, myUserSnap) {
            List<String> blockedUids = [];
            if (myUserSnap.hasData && myUserSnap.data!.exists) {
              final data = myUserSnap.data!.data() as Map<String, dynamic>?;
              if (data != null && data['blockedUids'] != null) {
                blockedUids = List<String>.from(data['blockedUids']);
              }
            }

            return StreamBuilder<List<TeamCircle>>(
              stream: _teamsStream,
              builder: (context, teamsSnap) {
                final List<TeamCircle> myTeams = teamsSnap.data ?? const [];
                final bool hasTeamsLoaded = teamsSnap.hasData;
                final Map<String, String> teamNameById = {
                  for (final t in myTeams) t.id: t.name,
                };

                return StreamBuilder<QuerySnapshot>(
                  stream: _friendsStream,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    return FutureBuilder<List<Map<String, dynamic>>>(
                      initialData: _lastResolvedFriends,
                      future: _getOrCreateSortedFuture(snapshot.data!.docs),
                      builder: (context, friendsSnap) {
                        if (!friendsSnap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final List<Map<String, dynamic>> friends = friendsSnap
                            .data!
                            .where(
                              (friend) => !widget.removedFriendUids
                                  .contains(friend['uid']),
                            )
                            .toList();

                        if (friends.isEmpty) {
                          return RefreshIndicator(
                            onRefresh: () async {
                              await ContactResolver.instance.refresh();
                              if (mounted) {
                                setState(() => _lastFriendsKey = null);
                              }
                            },
                            child: CustomScrollView(
                              slivers: [
                                ...widget.headerSlivers,
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.person_add_alt_1,
                                          size: 60,
                                          color: widget.isDark
                                              ? Colors.grey.shade700
                                              : Colors.grey.shade300,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          "Your squad is empty.",
                                          style: TextStyle(
                                            color: widget.isDark
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade600,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return RefreshIndicator(
                          onRefresh: () async {
                            await ContactResolver.instance.refresh();
                            await UserCacheRepository.instance.getUsers(
                              snapshot.data!.docs.map((d) => d.id),
                              forceRefresh: true,
                            );
                            if (mounted) {
                              setState(() => _lastFriendsKey = null);
                            }
                          },
                          child: CustomScrollView(
                            slivers: [
                              ...widget.headerSlivers,
                              SliverAppBar(
                                pinned: true,
                                toolbarHeight: 48,
                                primary: false,
                                backgroundColor: Theme.of(context)
                                    .scaffoldBackgroundColor
                                    .withValues(alpha: 0.95),
                                automaticallyImplyLeading: false,
                                elevation: 0,
                                scrolledUnderElevation: 0,
                                flexibleSpace: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "Squad List (${friends.length})",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: widget.isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: widget.onToggleSort,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8.0,
                                            vertical: 4.0,
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                widget.sortByScore
                                                    ? Icons.leaderboard
                                                    : Icons.sort_by_alpha,
                                                size: 16,
                                                color: widget.primaryColor,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                widget.sortByScore
                                                    ? "Ranked"
                                                    : "A-Z",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: widget.primaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.only(bottom: 12),
                                sliver: SliverList.builder(
                                  itemCount: friends.length,
                                  itemBuilder: (context, index) {
                                    final Map<String, dynamic> userData =
                                        Map<String, dynamic>.from(
                                          friends[index],
                                        );
                                    final String uid =
                                        userData['uid'] as String;

                                    Widget? rankIcon;
                                    if (widget.sortByScore) {
                                      if (index == 0) {
                                        rankIcon = const Padding(
                                          padding: EdgeInsets.only(right: 6.0),
                                          child: Icon(
                                            Icons.workspace_premium,
                                            color: Colors.amber,
                                            size: 22,
                                          ),
                                        );
                                      } else if (index == 1) {
                                        rankIcon = Padding(
                                          padding: const EdgeInsets.only(
                                            right: 6.0,
                                          ),
                                          child: Icon(
                                            Icons.workspace_premium,
                                            color: Colors.grey.shade400,
                                            size: 22,
                                          ),
                                        );
                                      } else if (index == 2) {
                                        rankIcon = const Padding(
                                          padding: EdgeInsets.only(right: 6.0),
                                          child: Icon(
                                            Icons.workspace_premium,
                                            color: Color(0xFFCD7F32),
                                            size: 22,
                                          ),
                                        );
                                      }
                                    }

                                    final String displayName =
                                        userData['displayName'] ?? "No Name";
                                    final String rawPhone =
                                        userData['phoneNumber'] ?? "";
                                    final String resolvedFriendName =
                                        ContactResolver.instance
                                            .resolveMiniProfileName(
                                              rawPhone,
                                              fallbackName: displayName,
                                            ) ??
                                        ContactResolver.instance
                                            .formatMiniProfileFallback(
                                              displayName,
                                            );
                                    final List<String> friendCircleIds =
                                        List<String>.from(
                                          userData['circles'] ?? const [],
                                        );
                                    final List<String> friendTeamNames =
                                        friendCircleIds
                                            .map((id) => teamNameById[id])
                                            .whereType<String>()
                                            .toList()
                                          ..sort(
                                            (a, b) => a
                                                .toLowerCase()
                                                .compareTo(b.toLowerCase()),
                                          );
                                    final Color avatarColor =
                                        userData['avatarColor'] is int
                                            ? Color(userData['avatarColor'])
                                            : Colors.blue.shade100;

                                    return FriendListTile(
                                      key: ValueKey(uid),
                                      userData: userData,
                                      currentUserId: widget.myUid,
                                      isGoated: userData['isGoated'] == true,
                                      isBlocked: blockedUids.contains(uid),
                                      sortByScore: widget.sortByScore,
                                      rankIcon: rankIcon,
                                      teamNames: friendTeamNames,
                                      onManageTeams: () {
                                        AssignTeamsSheet.show(
                                          context,
                                          myUid: widget.myUid,
                                          friendUid: uid,
                                          friendName: resolvedFriendName,
                                          friendAvatarUrl:
                                              userData['avatarUrl'] as String?,
                                          friendAvatarColor: avatarColor,
                                          initialTeams:
                                              hasTeamsLoaded ? myTeams : null,
                                          initialSelectedCircleIds:
                                              hasTeamsLoaded
                                                  ? friendCircleIds.toSet()
                                                  : null,
                                        );
                                      },
                                      confirmDismiss: (direction) async {
                                        HapticFeedback.mediumImpact();
                                        return await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                title: const Text(
                                                  "Remove Squad Mate?",
                                                ),
                                                content: Text(
                                                  "Are you sure you want to remove $resolvedFriendName from your squad?",
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          ctx,
                                                          false,
                                                        ),
                                                    child: const Text("Cancel"),
                                                  ),
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          ctx,
                                                          true,
                                                        ),
                                                    style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          Colors.red,
                                                    ),
                                                    child: const Text(
                                                      "Remove",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ) ??
                                            false;
                                      },
                                      onDismissed: (direction) {
                                        widget.onFriendRemoved(uid);

                                        FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(widget.myUid)
                                            .collection('friends')
                                            .doc(uid)
                                            .delete()
                                            .then((_) {
                                              EventService
                                                  .syncActiveEventsForUser(
                                                    widget.myUid,
                                                  );
                                              AppToast.info(
                                                "$resolvedFriendName was removed from your squad.",
                                              );
                                            })
                                            .catchError((Object e) {
                                              debugPrint(
                                                'Failed to remove friend $uid: $e',
                                              );
                                              AppToast.error(
                                                'Could not remove $resolvedFriendName. Please try again.',
                                              );
                                            });
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
