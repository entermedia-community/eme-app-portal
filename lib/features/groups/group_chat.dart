import 'package:eme_app_sdk/eme_app_sdk.dart'
    show ChatMessage, currentUserProvider;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../providers/goals_provider.dart';
import '../../providers/group_chat_provider.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/states.dart';
import 'chat_message_body.dart';
import 'goal_card.dart';
import 'group_form_page.dart' show groupDetailsPath, groupGoalsPath, groupPath;
import 'group_logo.dart';

/// The chat of one group.
class GroupChatView extends ConsumerWidget {
  const GroupChatView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);
    final group = groups.value?.where((g) => g.id == groupId).firstOrNull;
    // The server would open the chat of any group.
    if (group == null) {
      return Column(
        children: [
          DetailHeader(title: 'Group', onClose: () => context.go('/groups')),
          const Divider(),
          Expanded(
            child: groups.isLoading
                ? const LoadingState()
                : groups.hasError
                ? ErrorState(
                    title: 'Could not load this group',
                    error: groups.error!,
                    onRetry: () => ref.invalidate(groupsProvider),
                  )
                : const EmptyState(
                    icon: Ph.usersThree,
                    title: 'You are not in this group',
                  ),
          ),
        ],
      );
    }

    final chat = ref.watch(groupChatProvider(groupId));
    final theme = Theme.of(context);
    final members = group.team.length;
    final wide = isWideLayout(context);
    void showDetails() => context.go(groupDetailsPath(groupId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 12 : 4, 8, 8, 8),
          child: Row(
            children: [
              if (!wide)
                IconButton(
                  icon: const Icon(Ph.arrowLeft, size: 20),
                  tooltip: 'Back to the list',
                  onPressed: () => context.go('/groups'),
                ),
              Expanded(
                child: InkWell(
                  onTap: showDetails,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        LogoImage.of(group),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                chat.hasValue && !chat.requireValue.connected
                                    ? 'Connecting…'
                                    : members == 1
                                    ? '1 member'
                                    : '$members members',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Ph.flag, size: 20),
                tooltip: 'Goals',
                onPressed: () => context.go(groupGoalsPath(groupId)),
              ),
              IconButton(
                icon: const Icon(Ph.info, size: 20),
                tooltip: 'Group details',
                onPressed: showDetails,
              ),
              if (wide)
                IconButton(
                  icon: const Icon(Ph.x, size: 20),
                  tooltip: 'Close',
                  onPressed: () => context.go('/groups'),
                ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: chat.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load this chat',
              error: e,
              onRetry: () => ref.invalidate(groupChatProvider(groupId)),
            ),
            data: (chat) => Column(
              children: [
                Expanded(
                  child: chat.messages.isEmpty && chat.pending.isEmpty
                      ? const EmptyState(
                          icon: Ph.chatCircle,
                          title: 'No messages yet',
                          message: 'Write the first one below.',
                        )
                      : _Messages(
                          groupId: groupId,
                          chat: chat,
                          names: {
                            ...chat.names,
                            for (final member in group.team)
                              member.userId: member.displayName,
                            'agent': 'Assistant',
                          },
                        ),
                ),
                const Divider(),
                _Composer(groupId: groupId, connected: chat.connected),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

void _showError(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

class _Messages extends ConsumerStatefulWidget {
  const _Messages({
    required this.groupId,
    required this.chat,
    required this.names,
  });

  final String groupId;
  final GroupChat chat;
  final Map<String, String> names;

  @override
  ConsumerState<_Messages> createState() => _MessagesState();
}

class _MessagesState extends ConsumerState<_Messages> {
  bool _loadingOlder = false;

  /// The message that is being made a goal.
  String? _flagging;

  GroupChatNotifier get _notifier =>
      ref.read(groupChatProvider(widget.groupId).notifier);

  Future<void> _loadOlder() async {
    setState(() => _loadingOlder = true);
    try {
      await _notifier.loadOlder();
    } catch (e) {
      if (mounted) _showError(context, 'Could not load older messages: $e');
    }
    if (mounted) setState(() => _loadingOlder = false);
  }

  Future<void> _choose(Map<String, String> choice) async {
    try {
      await _notifier.choose(choice);
    } catch (_) {
      if (mounted) _showError(context, 'The assistant did not get your choice');
    }
  }

  Future<void> _makeGoal(
    ChatMessage message, {
    required bool priorities,
  }) async {
    if (_flagging != null) return;
    setState(() => _flagging = message.messageId);
    try {
      await ref
          .read(goalActionsProvider(widget.groupId))
          .fromMessage(message.messageId, priorities: priorities);
    } catch (e) {
      if (mounted) _showError(context, 'Could not make a goal: $e');
    }
    if (mounted) setState(() => _flagging = null);
  }

  void _retry(PendingMessage message) {
    try {
      _notifier.retry(message);
    } catch (e) {
      _showError(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final me = ref.watch(currentUserProvider)?.username;
    final pending = chat.pending.length;
    final messages = chat.messages;
    final hasOlder = chat.page < chat.pages;
    return SelectionArea(
      // From the bottom up, so it opens at and stays with the newest.
      child: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.all(16),
        itemCount: pending + messages.length + (hasOlder ? 1 : 0),
        itemBuilder: (context, i) {
          if (i < pending) {
            final message = chat.pending[pending - 1 - i];
            return _Bubble(
              key: ValueKey('pending-${message.id}'),
              mine: true,
              footer: message.failed ? null : 'Sending…',
              onRetry: message.failed ? () => _retry(message) : null,
              child: Text(message.text),
            );
          }
          final index = messages.length - 1 - (i - pending);
          if (index < 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Center(
                child: OutlinedButton(
                  onPressed: _loadingOlder ? null : _loadOlder,
                  child: Text(_loadingOlder ? 'Loading…' : 'Older messages'),
                ),
              ),
            );
          }
          final message = messages[index];
          final before = index == 0 ? null : messages[index - 1];
          final day = formatDay(message.createdAt);
          final newDay = before == null || formatDay(before.createdAt) != day;
          return Column(
            key: ValueKey(message.messageId),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (newDay)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              _message(
                message,
                mine: message.userId == me,
                showName: newDay || before.userId != message.userId,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _message(
    ChatMessage message, {
    required bool mine,
    required bool showName,
  }) {
    final files = widget.chat.attachments[message.messageId] ?? const [];
    final working =
        (message.messageStatus?.isActive ?? false) &&
        message.text.trim().isEmpty;
    final goal = widget.chat.goals[message.messageId];
    return _Bubble(
      mine: mine,
      bare: goal != null,
      menu:
          !widget.chat.canEdit ||
              goal != null ||
              message.text.trim().isEmpty ||
              (message.messageStatus?.isActive ?? false)
          ? null
          : PopupMenuButton<bool>(
              tooltip: 'Message actions',
              enabled: _flagging == null,
              onSelected: (priorities) =>
                  _makeGoal(message, priorities: priorities),
              itemBuilder: (_) => const [
                PopupMenuItem(value: false, child: Text('Flag as goal')),
                PopupMenuItem(
                  value: true,
                  child: Text('Make priority actions'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Ph.dotsThree, size: 20),
              ),
            ),
      name: mine || !showName
          ? null
          : widget.names[message.userId] ?? message.userId,
      footer: formatTime(message.createdAt),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (goal != null)
            GoalCard(
              groupId: widget.groupId,
              goal: goal,
              canEdit: widget.chat.canEdit,
              page: groupPath(widget.groupId),
            )
          else if (working)
            const Text('Working on it…')
          else if (message.text.trim().isNotEmpty || files.isEmpty)
            ChatMessageBody(message: message, onChoice: _choose),
          for (final file in files)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Ph.paperclip, size: 16, semanticLabel: 'Attached'),
                const SizedBox(width: 4),
                Flexible(child: Text(file)),
              ],
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.mine,
    required this.child,
    this.name,
    this.footer,
    this.menu,
    this.bare = false,
    this.onRetry,
  });

  final bool mine;
  final Widget child;
  final String? name;
  final String? footer;

  /// Button beside the [footer].
  final Widget? menu;

  /// The child has its own background.
  final bool bare;

  /// Set when the message was not sent.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: 8,
          left: mine ? 48 : 0,
          right: mine ? 0 : 48,
        ),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (name != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(name!, style: theme.textTheme.labelMedium),
              ),
            Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: bare
                  ? null
                  : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: bare
                  ? null
                  : BoxDecoration(
                      color: mine
                          ? scheme.secondaryContainer
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
              child: child,
            ),
            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Ph.warningCircle, size: 16),
                label: const Text('Not sent. Try again'),
                style: TextButton.styleFrom(foregroundColor: scheme.error),
              )
            else if (footer != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      footer!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (menu case final menu?) ...[
                      const SizedBox(width: 4),
                      menu,
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.groupId, required this.connected});

  final String groupId;
  final bool connected;

  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  late final Map<String, String> _drafts = ref.read(chatDraftsProvider);
  late final _text = TextEditingController(text: _drafts[widget.groupId]);
  late final _focus = FocusNode(onKeyEvent: _onKey);

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Enter sends, Shift+Enter starts a new line.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.enter ||
        event is KeyUpEvent ||
        HardwareKeyboard.instance.isShiftPressed ||
        _text.value.isComposingRangeValid) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _send();
    return KeyEventResult.handled;
  }

  void _send() {
    final text = _text.text;
    if (text.trim().isEmpty) return;
    try {
      ref.read(groupChatProvider(widget.groupId).notifier).send(text);
    } catch (e) {
      return _showError(context, '$e');
    }
    _text.clear();
    _drafts.remove(widget.groupId);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            focusNode: _focus,
            autofocus: isWideLayout(context),
            minLines: 1,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Message'),
            onChanged: (text) => _drafts[widget.groupId] = text,
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: widget.connected ? _send : null,
          icon: const Icon(Ph.paperPlaneTilt, size: 20),
          tooltip: 'Send',
        ),
      ],
    ),
  );
}
