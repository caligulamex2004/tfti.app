import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/contact_resolver.dart';
import '../../services/contact_service.dart';
import '../../services/user_cache_repository.dart';
import '../shared/app_avatar.dart';

class TeamAvatarStack extends StatefulWidget {
  final String myUid;
  final String circleId;

  const TeamAvatarStack({
    super.key,
    required this.myUid,
    required this.circleId,
  });

  @override
  State<TeamAvatarStack> createState() => _TeamAvatarStackState();
}

class _TeamAvatarStackState extends State<TeamAvatarStack> {
  Stream<QuerySnapshot<Map<String, dynamic>>>? _friendsStream;
  Future<List<Map<String, dynamic>>>? _membersFuture;
  String? _lastDocsKey;
  List<Map<String, dynamic>>? _lastResolvedMembers;

  @override
  void initState() {
    super.initState();
    _initStream();
  }

  @override
  void didUpdateWidget(covariant TeamAvatarStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.myUid != widget.myUid ||
        oldWidget.circleId != widget.circleId) {
      _lastDocsKey = null;
      _membersFuture = null;
      _lastResolvedMembers = null;
      _initStream();
    }
  }

  void _initStream() {
    if (Firebase.apps.isEmpty) {
      _friendsStream = null;
      return;
    }
    _friendsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.myUid)
        .collection('friends')
        .where('circles', arrayContains: widget.circleId)
        .limit(10)
        .snapshots();
  }

  Future<List<Map<String, dynamic>>> _getValidFacepileMembers(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final ids = docs.map((d) => d.id).toList(growable: false);
    final profilesMap = await UserCacheRepository.instance.getUsers(ids);

    final List<Map<String, dynamic>> validProfiles = [];
    for (final doc in docs) {
      final profile = profilesMap[doc.id];
      if (profile != null) {
        final friendData = doc.data();
        final data = <String, dynamic>{
          'uid': doc.id,
          'displayName': profile.displayName,
          'avatarUrl': profile.avatarUrl,
          'avatarColor': profile.avatarColor ?? Colors.blue.toARGB32(),
          'phoneNumber': ContactHelper.pickPhone([
            friendData['phoneNumber'],
            profile.phoneNumber,
          ]),
        };
        validProfiles.add(data);
      }
      if (validProfiles.length >= 4) {
        break;
      }
    }
    _lastResolvedMembers = validProfiles;
    return validProfiles;
  }

  Future<List<Map<String, dynamic>>> _getOrCreateMembersFuture(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final key = docs.map((d) => d.id).join(',');
    if (_membersFuture == null || _lastDocsKey != key) {
      _lastDocsKey = key;
      _membersFuture = _getValidFacepileMembers(docs);
    }
    return _membersFuture!;
  }

  Widget _buildEmptyIcon(Color primaryColor) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: primaryColor.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      child: Icon(Symbols.circles, color: primaryColor, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    if (Firebase.apps.isEmpty || _friendsStream == null) {
      return _buildEmptyIcon(primaryColor);
    }

    return ListenableBuilder(
      listenable: ContactResolver.instance,
      builder: (context, _) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _friendsStream,
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return _buildEmptyIcon(primaryColor);
            }

            return FutureBuilder<List<Map<String, dynamic>>>(
              initialData: _lastResolvedMembers,
              future: _getOrCreateMembersFuture(snapshot.data!.docs),
              builder: (context, validSnap) {
                final validDocs = validSnap.data;
                if (validDocs == null || validDocs.isEmpty) {
                  return _buildEmptyIcon(primaryColor);
                }

                final int count = validDocs.length;
                final displayDocs = validDocs.take(3).toList();
                final bool hasMore = count > 3;

                return SizedBox(
                  width: 48,
                  height: 48,
                  child: Stack(
                    children: [
                      ...displayDocs.asMap().entries.map((entry) {
                        final index = entry.key;
                        final uData = entry.value;

                        final String displayName =
                            uData['displayName'] ?? "Unknown";
                        final String rawPhone = uData['phoneNumber'] ?? "";
                        final String name = ContactResolver.instance
                                .resolveFirstName(
                              rawPhone,
                              fallbackName: displayName,
                            ) ??
                            displayName;
                        final String? avatarUrl = uData['avatarUrl'];
                        final int avatarColor =
                            uData['avatarColor'] ?? Colors.blue.toARGB32();

                        final Widget avatar = Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? Colors.grey.shade900
                                  : Colors.white,
                              width: 2,
                            ),
                          ),
                          child: AppAvatar.fromColorValue(
                            avatarColor: avatarColor,
                            avatarUrl: avatarUrl,
                            displayName: name,
                            fontSize: count == 1 ? 20 : 11,
                          ),
                        );

                        if (count == 1) {
                          return Positioned.fill(child: avatar);
                        }
                        if (count == 2) {
                          if (index == 0) {
                            return Positioned(
                              top: 0,
                              right: 0,
                              width: 32,
                              height: 32,
                              child: avatar,
                            );
                          }
                          return Positioned(
                            bottom: 0,
                            left: 0,
                            width: 32,
                            height: 32,
                            child: avatar,
                          );
                        }
                        if (index == 0) {
                          return Positioned(
                            top: 0,
                            left: 10,
                            width: 28,
                            height: 28,
                            child: avatar,
                          );
                        }
                        if (index == 1) {
                          return Positioned(
                            bottom: 0,
                            left: 0,
                            width: 28,
                            height: 28,
                            child: avatar,
                          );
                        }
                        return Positioned(
                          bottom: 0,
                          right: 0,
                          width: 28,
                          height: 28,
                          child: avatar,
                        );
                      }),
                      if (hasMore)
                        Positioned(
                          bottom: -2,
                          right: -2,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Text(
                              "+",
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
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
  }
}
