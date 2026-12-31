import 'dart:async';

import 'package:eme_app_sdk/eme_app_sdk.dart'
    show
        ChatMergeOutcome,
        ChatMessage,
        ChatSocketService,
        SocketConnectionState,
        chatSocketServiceProvider,
        currentUserProvider,
        mergeChatMessage;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/goal.dart';
import '../services/mediadb_service.dart';
import 'goals_provider.dart' show goalsProvider;
import 'portal_provider.dart';

/// A message of the user that the server has not sent back yet.
class PendingMessage {
  const PendingMessage(this.id, this.text, {this.failed = false});

  final int id;
  final String text;

  /// The server did not confirm it in time.
  final bool failed;
}

class GroupChat {
  const GroupChat({
    required this.channel,
    required this.messages,
    this.names = const {},
    this.attachments = const {},
    this.goals = const {},
    this.canEdit = false,
    this.pending = const [],
    this.page = 1,
    this.pages = 1,
    this.connected = false,
  });

  final String channel;

  /// Oldest first.
  final List<ChatMessage> messages;

  /// Names of the people who wrote, by user id.
  final Map<String, String> names;

  /// Names of the attached files, by message id.
  final Map<String, List<String>> attachments;

  /// The goals made from messages, by message id.
  final Map<String, Goal> goals;

  /// Whether the user is on the team, which may change the goals.
  final bool canEdit;
  final List<PendingMessage> pending;

  /// How many pages of the history are loaded, and how many there are.
  final int page;
  final int pages;

  /// New messages arrive, and messages can be sent.
  final bool connected;

  GroupChat copyWith({
    List<ChatMessage>? messages,
    Map<String, String>? names,
    Map<String, List<String>>? attachments,
    Map<String, Goal>? goals,
    List<PendingMessage>? pending,
    int? page,
    int? pages,
    bool? connected,
  }) => GroupChat(
    channel: channel,
    messages: messages ?? this.messages,
    names: names ?? this.names,
    attachments: attachments ?? this.attachments,
    goals: goals ?? this.goals,
    canEdit: canEdit,
    pending: pending ?? this.pending,
    page: page ?? this.page,
    pages: pages ?? this.pages,
    connected: connected ?? this.connected,
  );
}

/// What was typed but not sent, by group. Gone when the user signs out.
final chatDraftsProvider = Provider<Map<String, String>>((ref) {
  ref.watch(currentUserProvider.select((user) => user?.username));
  return {};
});

/// The chat of one group: the same channel as the project chat page of the
/// website, so both show the same messages.
final groupChatProvider = AsyncNotifierProvider.autoDispose
    .family<GroupChatNotifier, GroupChat, String>(GroupChatNotifier.new);

class GroupChatNotifier extends AsyncNotifier<GroupChat> {
  GroupChatNotifier(this.groupId);

  final String groupId;

  static const _pageSize = 100;
  static const _confirmWithin = Duration(seconds: 15);

  late ChatSocketService _socket;
  String _me = '';
  int _lastPending = 0;
  final _timers = <int, Timer>{};
  Future<void>? _refreshing;
  bool _refreshAgain = false;

  @override
  Future<GroupChat> build() async {
    final socket = _socket = ref.watch(chatSocketServiceProvider);
    final mediadb = ref.watch(mediadbServiceProvider);
    _me = ref.watch(currentUserProvider.select((u) => u?.username)) ?? '';

    final connection = await mediadb.collection(
      'connectchat',
      params: {'collectionid': groupId},
    );
    final channel = '${connection['channel'] ?? ''}';
    if (channel.isEmpty) {
      throw const MediadbException('The server did not open the chat');
    }
    final chat = _merge(
      GroupChat(
        channel: channel,
        messages: const [],
        canEdit: connection['caneditcollection'] == true,
      ),
      await _history(mediadb, 1),
    );
    if (!ref.mounted) return chat;

    final messages = socket.messageStream.listen(_onMessage);
    final states = socket.connectionStream.listen(_onConnection);
    ref.onDispose(() {
      messages.cancel();
      states.cancel();
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
      // The socket is shared: another group may have it by now.
      if (socket.currentChannelId == channel) socket.disconnect();
    });
    unawaited(
      socket.connect(channel: channel, channelType: 'emeteamchat', userId: _me),
    );
    return chat;
  }

  Future<Map<String, dynamic>> _history(MediadbService mediadb, int page) =>
      mediadb.collection(
        'viewmessages',
        params: {
          'collectionid': groupId,
          'page': '$page',
          'hitsperpage': '$_pageSize',
        },
      );

  /// Adds a page of the history to [chat].
  GroupChat _merge(GroupChat chat, Map<String, dynamic> data) {
    final messages = [...chat.messages];
    final attachments = {...chat.attachments};
    final goals = {...chat.goals};
    var pending = chat.pending;
    // The newest is first.
    for (final row in (data['results'] as List? ?? const []).reversed) {
      final json = _flat(row as Map);
      goals.remove('${json['id']}'); // it may be deleted
      final message = ChatMessage.fromJson(json);
      // The server sends the messages of all channels of the group.
      if (message.channel != chat.channel || _isHidden(message)) continue;
      if (mergeChatMessage(messages, message) == ChatMergeOutcome.added) {
        pending = _confirm(pending, message);
      }
      final files = [
        for (final file in json['attachments'] as List? ?? const [])
          _fileName(file as Map),
      ];
      if (files.isNotEmpty) attachments[message.messageId] = files;
    }
    for (final row in data['goals'] as List? ?? const []) {
      final goal = Goal.fromJson(row as Map);
      goals[goal.messageId] = goal;
    }
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final response = data['response'];
    return chat.copyWith(
      messages: messages,
      attachments: attachments,
      goals: goals,
      pending: pending,
      pages: int.tryParse('${response is Map ? response['pages'] : ''}'),
      names: {
        ...chat.names,
        for (final user in data['users'] as List? ?? const [])
          if (_userName(user as Map) case final name when name.isNotEmpty)
            '${user['userid']}': name,
      },
    );
  }

  /// The history has `{id, name}` where a live message has only the id.
  static Map<String, dynamic> _flat(Map row) => {
    for (final MapEntry(:key, :value) in row.entries)
      '$key':
          const {'user', 'channel', 'messagetype', 'replytoid'}.contains(key) &&
              value is Map
          ? value['id']
          : value,
  };

  static String _userName(Map user) {
    final full = [
      for (final key in const ['firstName', 'lastName'])
        if (_text(user[key]) case final part when part.isNotEmpty) part,
    ].join(' ');
    return full.isNotEmpty ? full : _text(user['screenname']);
  }

  static String _fileName(Map file) {
    final name = _text(file['name']);
    final asset = file['assetid'];
    return name.isNotEmpty
        ? name
        : asset is Map && _text(asset['name']).isNotEmpty
        ? _text(asset['name'])
        : 'File';
  }

  /// An empty value can arrive as the name of its server variable.
  static String _text(Object? value) =>
      value is String && !value.startsWith(r'$') ? value.trim() : '';

  /// Notes between the server's own parts.
  static bool _isHidden(ChatMessage message) =>
      message.messageType == 'system' || message.messageType == 'status';

  void _onMessage(ChatMessage message) {
    final chat = state.value;
    if (chat == null ||
        message.isKeepAlive ||
        message.channel != chat.channel) {
      return;
    }
    if (message.command == 'messagereload') {
      // Someone changed the message or its goal.
      ref.invalidate(goalsProvider);
      unawaited(refresh());
      return;
    }
    if (_isHidden(message)) return;
    final messages = [...chat.messages];
    final outcome = mergeChatMessage(messages, message);
    if (outcome == ChatMergeOutcome.needsReload) {
      unawaited(refresh());
    } else if (outcome != ChatMergeOutcome.ignored) {
      state = AsyncData(
        chat.copyWith(
          messages: messages,
          pending: outcome == ChatMergeOutcome.added
              ? _confirm(chat.pending, message)
              : null,
        ),
      );
    }
  }

  void _onConnection(SocketConnectionState connection) {
    final chat = state.value;
    if (chat == null) return;
    final connected = connection == SocketConnectionState.connected;
    state = AsyncData(chat.copyWith(connected: connected));
    // What was written while there was no connection.
    if (connected) unawaited(refresh());
  }

  /// Loads the messages and goals that are shown again. Without them the chat
  /// stays as it is; a next refresh gets them.
  Future<void> refresh() {
    // One at a time, or an older answer could replace a newer one.
    _refreshAgain = _refreshing != null;
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<void> _refresh() async {
    do {
      _refreshAgain = false;
      await _reload();
    } while (_refreshAgain && ref.mounted);
  }

  Future<void> _reload() async {
    try {
      for (var page = 1; page <= (state.value?.page ?? 0); page++) {
        final data = await _history(ref.read(mediadbServiceProvider), page);
        if (!ref.mounted) return;
        state = AsyncData(_merge(state.requireValue, data));
      }
    } on MediadbException {
      // The header shows when the connection is lost.
    }
  }

  Future<void> loadOlder() async {
    final page = (await future).page + 1;
    final data = await _history(ref.read(mediadbServiceProvider), page);
    if (!ref.mounted) return;
    if (state.value case final chat?) {
      state = AsyncData(_merge(chat, data).copyWith(page: page));
    }
  }

  /// [pending] without the message that [arrived] is.
  List<PendingMessage> _confirm(
    List<PendingMessage> pending,
    ChatMessage arrived,
  ) {
    if (arrived.userId != _me) return pending;
    final text = arrived.text.trim();
    final sent = pending.where((p) => p.text == text).firstOrNull;
    if (sent == null) return pending;
    _timers.remove(sent.id)?.cancel();
    return [
      for (final p in pending)
        if (p != sent) p,
    ];
  }

  /// Sends [text], which must not be blank. It shows as pending until the
  /// server sends it back.
  void send(String text) {
    final chat = state.value;
    if (chat == null || !_socket.isConnected) {
      throw const MediadbException('Not connected to the chat');
    }
    final message = PendingMessage(++_lastPending, text.trim());
    state = AsyncData(chat.copyWith(pending: [...chat.pending, message]));
    _timers[message.id] = Timer(_confirmWithin, () => _expire(message));
    _socket.sendMessage(
      message: message.text,
      user: _me,
      channel: chat.channel,
      extraData: {
        'channeltype': 'emeteamchat',
        'moduleid': 'librarycollection',
        'entityid': groupId,
        'dataid': groupId,
        'collectionid': groupId,
      },
    );
  }

  Future<void> _expire(PendingMessage message) async {
    await refresh(); // it may have been saved all the same
    if (!ref.mounted) return;
    final chat = state.value;
    if (chat == null || !chat.pending.contains(message)) return;
    state = AsyncData(
      chat.copyWith(
        pending: [
          for (final p in chat.pending)
            p == message ? PendingMessage(p.id, p.text, failed: true) : p,
        ],
      ),
    );
  }

  /// Sends a failed message again.
  void retry(PendingMessage message) {
    send(message.text);
    final chat = state.requireValue;
    state = AsyncData(
      chat.copyWith(
        pending: [
          for (final p in chat.pending)
            if (p.id != message.id) p,
        ],
      ),
    );
  }

  /// Runs the choice behind a link in a message of the assistant, whose answer
  /// arrives as a message.
  Future<void> choose(Map<String, String> choice) async => _socket.postChatLink(
    '/services/chat/changescenario.json',
    channel: (await future).channel,
    data: choice,
  );
}
