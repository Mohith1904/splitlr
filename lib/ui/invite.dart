import 'dart:async';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app/config.dart';
import '../app/state.dart';
import '../core/ids.dart';
import '../data/models.dart';
import '../services/page.dart';
import 'group_bits.dart';
import 'groups.dart';
import 'kit.dart';
import 'people_picker.dart';
import 'qr.dart';

String inviteLink(String gid, String token) => '${AppConfig.webOrigin}/join/$gid/$token';

/// `K7M 2QX`, easier to read out than six characters in a row.
String spacedCode(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// Signs in on a page that needs an account, asks for the number, and comes back to it.
Future<void> signInHere(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider.notifier);
  if (await session.signIn() && session.asksNumber && context.mounted) unawaited(context.push('/number'));
}

/// Adds people by name, or lets them in with a link, a QR code or the group ID.
class InvitePage extends ConsumerStatefulWidget {
  const InvitePage(this.gid, {super.key});
  final String gid;

  @override
  ConsumerState<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends ConsumerState<InvitePage> with Unsaved {
  late final _typed = TextEditingController()..addListener(_look);
  List<Picked> _people = const [];
  Future<(String token, String code)>? _invite;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<(String, String)> _load(Group g, {bool renew = false}) async {
    final ledger = ref.read(ledgerProvider);
    final token = await ledger.inviteToken(g, renew: renew);
    return (token, await ledger.groupCode(g));
  }

  /// Names that aren't added yet would be lost.
  void _look() {
    final now = _people.isNotEmpty || _typed.text.trim().isNotEmpty;
    if (now != touched) setState(() => touched = now);
  }

  Future<void> _add(Group g) async {
    final typed = PeopleField.read(ref, _typed.text);
    final all = [..._people, if (typed != null && !_people.any(typed.same)) typed];
    if (all.isEmpty) return;
    final uid = ref.read(meProvider).uid;
    final fresh = all.where((p) => !g.active.any((m) => p.isMember(m, uid))).toList();
    final ledger = ref.read(ledgerProvider);
    await keepFigures(ref, fresh.map((p) => p.name));
    await ledger.addMembers(g, await membersFrom(ledger, fresh));
    _typed.clear();
    if (!mounted) return;
    setState(() => _people = const []);
    _look();
    toast('${nameList(all.map((p) => p.name))} added');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final g = ref.watch(groupProvider(widget.gid));
    if (g == null) {
      return AppPage(title: 'Invite', fallback: '/groups/${widget.gid}', children: const [Loading()]);
    }
    final me = ref.watch(meProvider);
    final hasCloud = ref.watch(cloudProvider) != null;
    if (!me.guest) _invite ??= _load(g);
    final requests = g.code == null
        ? const <JoinRequest>[]
        : ref.watch(requestsProvider(g.id)).value ?? const <JoinRequest>[];
    final title = g.isDirect ? 'this space' : g.name;

    return guarded(
      fallback: '/groups/${g.id}',
      AppPage(
        title: g.isDirect ? 'Invite' : 'Add people',
        fallback: '/groups/${g.id}',
        children: [
          for (final r in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RequestCard(group: g, request: r),
            ),
          if (!g.isDirect) ...[
            const SizedBox(height: 8),
            PeopleField(
              controller: _typed,
              picked: _people,
              hide: {
                for (final m in g.active) ...[?m.contactFor(me.uid), ?m.uid],
              },
              onChanged: (p) => setState(() {
                _people = p;
                _look();
              }),
              helper: "They don't need the app.",
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: _typed,
              builder: (_, _) => BusyButton(
                label: 'Add',
                onPressed: _people.isEmpty && _typed.text.trim().isEmpty ? null : () => _add(g),
              ),
            ),
          ],
          if (me.guest) ...[
            if (!g.isDirect) const SizedBox(height: 24),
            Notice(
              hasCloud ? 'Sign in so friends can join' : 'Nobody can join yet. The setup guide shows how.',
              icon: LucideIcons.cloudOff,
              action: !hasCloud
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: BusyButton(
                        label: 'Sign in with Google',
                        onPressed: () async {
                          await signInHere(context, ref);
                        },
                      ),
                    ),
            ),
          ] else
            FutureBuilder(
              future: _invite,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Notice(
                      explain(snap.error!),
                      icon: LucideIcons.wifiOff,
                      action: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton(
                          onPressed: () => setState(() => _invite = _load(g)),
                          child: const Text('Try again'),
                        ),
                      ),
                    ),
                  );
                }
                if (!snap.hasData) return const Loading();
                final (token, code) = snap.data!;
                final link = inviteLink(g.id, token);
                void copyLink() {
                  Clipboard.setData(ClipboardData(text: link));
                  toast('Link copied');
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!g.isDirect) const SectionTitle('Invite link'),
                    Panel(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(child: QrCode(link, size: 180)),
                          const SizedBox(height: 12),
                          Text(
                            'Anyone with this link can join',
                            textAlign: TextAlign.center,
                            style: Type.small.copyWith(color: c.muted),
                          ),
                          const SizedBox(height: 14),
                          if (canShare)
                            FilledButton.icon(
                              onPressed: () => attempt(
                                () => SharePlus.instance.share(
                                  ShareParams(text: 'Join $title on Splitlr so we can split bills: $link'),
                                ),
                              ),
                              icon: const Icon(LucideIcons.share2, size: 19),
                              label: const Text('Share'),
                            )
                          else
                            FilledButton.icon(
                              onPressed: copyLink,
                              icon: const Icon(LucideIcons.copy, size: 19),
                              label: const Text('Copy'),
                            ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (canShare) ...[
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: copyLink,
                                    icon: const Icon(LucideIcons.copy, size: 18),
                                    label: const Text('Copy'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    if (await confirm(
                                      context,
                                      title: 'Make a new link?',
                                      text: 'The old link stops working. Nobody is removed.',
                                      action: 'New link',
                                    )) {
                                      setState(() => _invite = _load(g, renew: true));
                                    }
                                  },
                                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                                  label: const Text('New link'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SectionTitle('Group ID'),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  spacedCode(code),
                                  semanticsLabel: code.split('').join(' '),
                                  style: Type.title.copyWith(letterSpacing: 2),
                                ),
                                Text(
                                  'They type it under Groups, Join. Then you let them in.',
                                  style: Type.small.copyWith(color: c.muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(LucideIcons.copy, size: 20),
                            tooltip: 'Copy the group ID',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: code));
                              toast('Group ID copied');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Type a group ID to ask to join, or paste an invite link.
class JoinPage extends ConsumerStatefulWidget {
  const JoinPage({super.key});
  @override
  ConsumerState<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends ConsumerState<JoinPage> {
  final _text = TextEditingController();
  String? _problem;
  ({String gid, String name})? _found;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    setState(() {
      _problem = null;
      _found = null;
    });
    final link = RegExp(r'/join/([A-Za-z0-9-]+)/([A-Za-z0-9]+)').firstMatch(_text.text);
    if (link != null) {
      context.pushReplacement('/join/${link[1]}/${link[2]}');
      return;
    }
    final code = normaliseCode(_text.text);
    if (code.length != 6) {
      setState(() => _problem = 'A group ID has 6 letters and numbers');
      return;
    }
    final found = await ref.read(ledgerProvider).findGroup(code);
    if (!mounted) return;
    if (found == null) {
      setState(() => _problem = 'No group has this ID');
    } else if (ref.read(groupProvider(found.gid)) != null) {
      context.pushReplacement('/groups/${found.gid}');
    } else {
      setState(() => _found = found);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = ref.watch(meProvider);
    final found = _found;
    // Let in while this page is open.
    if (found != null && ref.watch(groupProvider(found.gid)) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.pushReplacement('/groups/${found.gid}');
      });
    }
    final asked = found != null && ref.watch(asksProvider).containsKey(found.gid);

    return AppPage(
      title: 'Join a group',
      fallback: '/groups',
      children: me.guest
          ? const [_NeedsAccount()]
          : [
              const SizedBox(height: 8),
              TextField(
                controller: _text,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.go,
                decoration: InputDecoration(
                  labelText: 'Group ID or invite link',
                  hintText: 'K7M 2QX',
                  errorText: _problem,
                ),
                onChanged: (_) => _problem == null && _found == null
                    ? null
                    : setState(() {
                        _problem = null;
                        _found = null;
                      }),
                onSubmitted: (_) => attempt(_find),
              ),
              const SizedBox(height: 12),
              if (found == null)
                BusyButton(label: 'Find', onPressed: _find)
              else
                Panel(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(found.name, style: Type.heading),
                      if (asked) ...[
                        const SizedBox(height: 4),
                        Text('Waiting for someone to let you in', style: Type.body.copyWith(color: c.muted)),
                      ],
                      const SizedBox(height: 14),
                      if (asked)
                        OutlinedButton(
                          onPressed: () => attempt(() async {
                            await ref.read(ledgerProvider).stopAsking(found.gid);
                            await ref.read(asksProvider.notifier).remove(found.gid);
                          }),
                          child: const Text('Cancel request'),
                        )
                      else
                        BusyButton(
                          label: 'Ask to join',
                          onPressed: () async {
                            await ref.read(ledgerProvider).askToJoin(found.gid);
                            await ref.read(asksProvider.notifier).add(found.gid, found.name);
                          },
                        ),
                    ],
                  ),
                ),
            ],
    );
  }
}

class _NeedsAccount extends ConsumerWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(cloudProvider) == null
      ? const EmptyNote(title: 'Not connected yet', text: 'The setup guide shows how')
      : Panel(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sign in to join', style: Type.heading),
              const SizedBox(height: 18),
              BusyButton(
                label: 'Sign in with Google',
                onPressed: () async {
                  await signInHere(context, ref);
                },
              ),
            ],
          ),
        );
}

/// Opened from an invite link: pick which name is yours and you're in.
class AcceptInvitePage extends ConsumerStatefulWidget {
  const AcceptInvitePage(this.gid, this.token, {super.key});
  final String gid, token;

  @override
  ConsumerState<AcceptInvitePage> createState() => _AcceptInvitePageState();
}

class _AcceptInvitePageState extends ConsumerState<AcceptInvitePage> {
  Future<Group>? _group;

  Future<void> _join(Group g, {String? as}) async {
    await ref.read(ledgerProvider).takeSeat(g, widget.token, as: as);
    await ref.read(asksProvider.notifier).remove(g.id);
    if (!mounted) return;
    context.go('/groups/${g.id}');
    toast("You're in${g.isDirect ? '' : ' ${g.name}'}");
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = ref.watch(meProvider);
    if (me.guest) {
      return const AppPage(title: 'Join a group', children: [_NeedsAccount()]);
    }
    if (ref.watch(groupProvider(widget.gid)) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/groups/${widget.gid}');
      });
      return const Scaffold(body: Loading());
    }
    // Wait for your own groups first, in case you're already in this one.
    if (!ref.watch(allGroupsProvider).hasValue) return const Scaffold(body: Loading());
    _group ??= ref.read(ledgerProvider).openInvite(widget.gid, widget.token);

    return FutureBuilder(
      future: _group,
      builder: (context, snap) {
        if (snap.hasError) {
          return AppPage(
            title: 'Join a group',
            children: [
              EmptyNote(
                title: "Couldn't open the invite",
                text: explain(snap.error!),
                action: OutlinedButton(onPressed: () => setState(() => _group = null), child: const Text('Try again')),
              ),
            ],
          );
        }
        final g = snap.data;
        if (g == null) return const Scaffold(body: Loading());
        final open = g.members.values.where((m) => !m.joined).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        final host = g.members.values.where((m) => m.joined).firstOrNull?.name ?? 'A friend';
        if (g.isDirect && open.isEmpty) {
          return AppPage(
            title: 'Join a group',
            children: [
              Panel(
                padding: const EdgeInsets.all(24),
                child: Text('This invite has been used', style: Type.heading),
              ),
            ],
          );
        }
        return AppPage(
          title: '',
          // The website has it at the top already.
          titleWidget: context.wide
              ? const SizedBox.shrink()
              : const Align(alignment: Alignment.centerLeft, heightFactor: 1, child: Wordmark()),
          children: [
            const SizedBox(height: 8),
            Semantics(
              header: true,
              child: Text(
                g.isDirect ? '$host shares bills with you' : 'Join ${g.name}',
                style: Type.title.copyWith(fontSize: 28),
              ),
            ),
            if (open.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Pick your name', style: Type.body.copyWith(color: c.muted)),
            ],
            const SizedBox(height: 18),
            if (open.isNotEmpty) ...[
              Panel.rows([
                for (final m in open)
                  RowTile(
                    leading: Avatar(m.name, ghost: true),
                    title: m.name,
                    chevron: true,
                    onTap: () => attempt(() => _join(g, as: m.id)),
                  ),
              ]),
              const SizedBox(height: 12),
            ],
            if (!g.isDirect)
              BusyButton(
                label: open.isEmpty ? 'Join' : 'None of these',
                outlined: open.isNotEmpty,
                onPressed: () => _join(g),
              ),
          ],
        );
      },
    );
  }
}
