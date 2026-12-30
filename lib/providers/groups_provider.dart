import 'dart:typed_data';

import 'package:eme_app_sdk/eme_app_sdk.dart'
    show EmeProfileModel, LibraryCollectionModel, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../services/mediadb_service.dart' show MediadbException;
import 'portal_provider.dart';

/// An image chosen as a group's logo.
typedef PickedLogo = ({String name, Uint8List bytes});

/// Asks for an image file; null when cancelled.
final logoPickerProvider = Provider<Future<PickedLogo?> Function()>(
  (_) => () async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    return file == null
        ? null
        : (name: file.name, bytes: await file.readAsBytes());
  },
);

/// Absolute address of a group's logo, which the server may send as a path.
String? groupLogoUrl(LibraryCollectionModel group) {
  final url = group.logoUrl;
  if (url == null) return null;
  return url.startsWith('/') ? '$emeServer$url' : url;
}

/// The groups the user owns or is a member of, by name. A group is a
/// `librarycollection`; its members are `librarycollectionusers` rows with
/// `ontheteam`.
class GroupsNotifier extends AsyncNotifier<List<LibraryCollectionModel>> {
  /// Whether the user may remove members from groups of others too. Loaded with
  /// the groups.
  bool canEditAllMembers = false;

  @override
  Future<List<LibraryCollectionModel>> build() async {
    final data = await ref
        .watch(mediadbServiceProvider)
        .collection('viewprojects');
    final response = data['response'];
    canEditAllMembers = response is Map && response['canviewsettings'] == true;
    return [
      for (final row in data['results'] as List? ?? const [])
        LibraryCollectionModel.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
  }

  /// Creates a group with the user as its owner and first member. Returns its
  /// id.
  Future<String> create({
    required String name,
    required String description,
    PickedLogo? logo,
  }) async {
    final data = await ref
        .read(mediadbServiceProvider)
        .collection(
          'create',
          fields: {
            'name': name,
            if (description.isNotEmpty) 'collectivedescription': description,
            // User defined: viewprojects leaves out other types.
            'collectiontype': '1',
            // (sic) The default, community, lets everyone find and join it.
            'priviacylevel': 'commercial',
          },
          files: _logoFile(logo),
        );
    ref.invalidateSelf();
    final id = '${(data['response'] as Map)['id'] ?? ''}';
    if (id.isEmpty || id.startsWith(r'$')) {
      throw const MediadbException('The server did not create the group');
    }
    return id;
  }

  /// Saves the details; without a [logo] the group keeps the one it has.
  Future<void> save(
    String id, {
    required String name,
    required String description,
    PickedLogo? logo,
  }) async {
    await ref
        .read(mediadbServiceProvider)
        .collection(
          'update',
          params: {'collectionid': id},
          fields: {'name': name, 'collectivedescription': description},
          files: _logoFile(logo),
        );
    ref.invalidateSelf();
  }

  Future<void> addMember(String id, String userId) async {
    await ref
        .read(mediadbServiceProvider)
        .collection(
          'addteammember',
          params: {'collectionid': id, 'userid': userId},
        );
    ref.invalidateSelf();
  }

  /// [memberId] is the membership's id, not the user's.
  Future<void> removeMember(String id, String memberId) async {
    await ref
        .read(mediadbServiceProvider)
        .collection(
          'updateteammember',
          params: {
            'collectionid': id,
            'memberid': memberId,
            'ontheteam': 'false',
          },
        );
    ref.invalidateSelf();
  }

  Map<String, MultipartFile> _logoFile(PickedLogo? logo) => {
    if (logo != null)
      'assetportrait': MultipartFile.fromBytes(logo.bytes, filename: logo.name),
  };
}

final groupsProvider =
    AsyncNotifierProvider<GroupsNotifier, List<LibraryCollectionModel>>(
      GroupsNotifier.new,
    );

/// Users who are not in the group yet and match the query (name or email); the
/// server sends at most 100.
final groupCandidatesProvider = FutureProvider.autoDispose
    .family<List<EmeProfileModel>, ({String groupId, String query})>((
      ref,
      search,
    ) async {
      final data = await ref
          .watch(mediadbServiceProvider)
          .collection(
            'teamcandidates',
            params: {
              'collectionid': search.groupId,
              if (search.query.isNotEmpty) 'query': search.query,
            },
          );
      return [
        for (final user in data['users'] as List? ?? const [])
          EmeProfileModel.fromUserJson(Map<String, dynamic>.from(user as Map)),
      ];
    });
