import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app/config.dart';
import '../app/state.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/numbers.dart';
import '../core/upi.dart';
import '../data/models.dart';
import '../data/transfer.dart';
import '../services/biometrics.dart';
import '../services/files.dart';
import '../services/page.dart';
import '../services/pin.dart';
import '../services/push.dart';
import '../services/reminders.dart';
import '../services/start_times.dart';
import 'group_bits.dart';
import 'group_settings.dart';
import 'home_opening.dart';
import 'kit.dart';
import 'lock.dart';
import 'private_actions.dart';

final _biometricsProvider = FutureProvider<bool>((_) => Biometrics.available());

const _allow = "Allow notifications in your phone's settings";

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final me = ref.watch(meProvider);
    final profile = ref.watch(profileProvider).value ?? const Profile();
    final settings = ref.watch(settingsProvider);
    final store = ref.watch(settingsProvider.notifier);
    final ledger = ref.watch(ledgerProvider);
    final hasCloud = ref.watch(cloudProvider) != null;
    final name = profile.name.isEmpty ? me.name : profile.name;
    final cur = Currency.of(profile.currency);
    final deleted = (ref.watch(allGroupsProvider).value ?? const <Group>[]).where((g) => g.deleted).toList();
    final finger = ref.watch(_biometricsProvider).value ?? false;

    Future<void> chooseLock() async {
      final next = await pickOne<LockScope>(
        context,
        title: 'PIN lock',
        selected: settings.lock,
        options: const [
          (LockScope.off, 'Off'),
          (LockScope.privateOnly, 'Personal only'),
          (LockScope.wholeApp, 'The whole app'),
        ],
      );
      if (next == null || next == settings.lock || !context.mounted) return;
      if (settings.lock != LockScope.off && !await unlock(context, ref)) return;
      if (!context.mounted) return;
      final pin = Pin(ref.read(prefsProvider));
      if (next == LockScope.off) {
        await pin.clear();
        await store.change((s) => s.copyWith(lock: LockScope.off, biometrics: false));
        return;
      }
      if (!pin.isSet && !await setPin(context, ref)) return;
      await store.change((s) => s.copyWith(lock: next));
      toast('PIN lock is on');
    }

    Future<void> startOver() async {
      if (!await confirm(
        context,
        title: 'Start over?',
        text: 'This clears everything in the preview',
        action: 'Start over',
        danger: true,
      )) {
        return;
      }
      await ref.read(localStoreProvider).clear();
      await ref.read(prefsProvider).clear();
      ref
        ..invalidate(settingsProvider)
        ..invalidate(sessionProvider);
    }

    return AppPage(
      title: 'Settings',
      children: [
        if (me.guest) ...[
          Panel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(AppConfig.preview ? 'This is a preview' : 'Saved on this device only', style: Type.strong),
                const SizedBox(height: 4),
                Text(
                  AppConfig.preview
                      ? 'It stays in this browser. No signing in, no invites, no notifications.'
                      : hasCloud
                      ? 'Sign in to keep it safe and share with friends'
                      : 'The setup guide shows how to turn on signing in',
                  style: Type.body.copyWith(color: c.muted),
                ),
                if (AppConfig.preview) ...[
                  const SizedBox(height: 14),
                  OutlinedButton(onPressed: startOver, child: const Text('Start over')),
                ],
                if (hasCloud) ...[
                  const SizedBox(height: 14),
                  BusyButton(
                    label: 'Sign in with Google',
                    onPressed: () async {
                      final session = ref.read(sessionProvider.notifier);
                      if (!await session.signIn()) return;
                      toast('Signed in. Everything is synced.');
                      if (session.asksNumber && context.mounted) unawaited(context.push('/number'));
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Panel.rows([
          Semantics(
            label: 'Your name',
            child: RowTile(
              leading: hasPhoto(ref, me.photoUrl)
                  ? Avatar(name, photoUrl: me.photoUrl)
                  : FaceToChange(name, title: 'Your picture'),
              title: name,
              subtitle: me.email,
              chevron: true,
              onTap: () async {
                final v = await askText(
                  context,
                  title: 'Your name',
                  helper: 'Friends see this',
                  initial: name,
                  action: 'Save',
                  caps: TextCapitalization.words,
                );
                if (v != null && v.isNotEmpty) {
                  attempt(() => ledger.editProfile(name: v, groups: ref.read(groupsProvider)));
                }
              },
            ),
          ),
          if (!me.guest || AppConfig.preview)
            ChoiceField(
              icon: LucideIcons.smartphone,
              label: profile.phone == null ? 'Add mobile number' : 'Mobile number',
              value: profile.phone == null ? null : shownNumber(profile.phone!),
              onTap: () async {
                final v = await askText(
                  context,
                  title: 'Your mobile number',
                  helper: 'So friends can find you. Nobody sees it.',
                  initial: profile.phone == null ? '' : shownNumber(profile.phone!),
                  action: 'Save',
                  keyboard: TextInputType.phone,
                  // Empty takes it away again.
                  check: (v) => v.isEmpty ? null : numberProblem(v),
                );
                if (v != null) attempt(() => ledger.editProfile(phone: v));
              },
            ),
          ChoiceField(
            icon: LucideIcons.qrCode,
            label: profile.upiId == null ? 'Add UPI ID' : 'UPI ID',
            value: profile.upiId,
            onTap: () async {
              final v = await askText(
                context,
                title: 'Your UPI ID',
                helper: 'Friends in your groups can see it',
                initial: profile.upiId ?? '',
                action: 'Save',
                keyboard: TextInputType.emailAddress,
                caps: TextCapitalization.none,
                check: upiProblem,
              );
              if (v != null) attempt(() => ledger.editProfile(upiId: v, groups: ref.read(groupsProvider)));
            },
          ),
          Semantics(
            hint: cur.name,
            child: ChoiceField(
              icon: LucideIcons.coins,
              label: 'Currency',
              value: cur.symbol,
              onTap: () async {
                final v = await pickCurrency(context, profile.currency);
                if (v != null) attempt(() => ledger.editProfile(currency: v));
              },
            ),
          ),
        ]),
        const SectionTitle('Look'),
        Choices(
          options: const [
            (Look.system, kIsWeb ? 'Same as device' : 'Same as phone'),
            (Look.light, 'Light'),
            (Look.dark, 'Dark'),
          ],
          value: settings.look,
          onChanged: (v) => store.change((s) => s.copyWith(look: v)),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Row(
            children: [
              Expanded(
                child: SwitchRow(
                  icon: LucideIcons.sparkles,
                  title: 'Opening film',
                  value: settings.opening,
                  onChanged: (v) => store.change((s) => s.copyWith(opening: v)),
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.play, size: 20),
                tooltip: 'Watch the film',
                onPressed: () {
                  HomeOpening.forget();
                  front.play(Film.whole);
                  // Home takes a moment to put together, so the film gets going first.
                  final router = GoRouter.of(context);
                  Timer(const Duration(milliseconds: 400), () => router.go('/'));
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        const SectionTitle('Privacy'),
        Panel.rows([
          ChoiceField(
            icon: LucideIcons.lock,
            label: 'PIN lock',
            value: switch (settings.lock) {
              LockScope.off => 'Off',
              LockScope.privateOnly => 'Personal',
              LockScope.wholeApp => 'Whole app',
            },
            onTap: chooseLock,
          ),
          if (settings.lock != LockScope.off) ...[
            if (finger)
              SwitchRow(
                icon: LucideIcons.fingerprint,
                title: 'Fingerprint',
                value: settings.biometrics,
                onChanged: (on) async {
                  if (on && !await Biometrics.ask('Confirm your fingerprint')) return;
                  await store.change((s) => s.copyWith(biometrics: on));
                },
              ),
            ChoiceField(
              icon: LucideIcons.keyRound,
              label: 'Change PIN',
              value: null,
              onTap: () async {
                if (await unlock(context, ref) && context.mounted && await setPin(context, ref)) {
                  toast('PIN changed');
                }
              },
            ),
          ],
          SwitchRow(
            icon: LucideIcons.eyeOff,
            title: 'Hide personal debts',
            value: settings.hidePrivate,
            onChanged: (v) async {
              if (!v && ref.read(privateLockedProvider) && !await unlock(context, ref)) return;
              await store.change((s) => s.copyWith(hidePrivate: v));
            },
          ),
        ]),
        SectionTitle(Push.canReceive && !me.guest ? 'Notifications' : 'Reminders'),
        Panel.rows([
          if (kIsWeb)
            const RowTile(leading: IconBadge(LucideIcons.bellRing), title: 'Only in the Android app')
          else
            SwitchRow(
              icon: LucideIcons.bellRing,
              title: 'Remind me about due dates',
              text: 'The day before, on the day, and after',
              value: settings.reminders,
              onChanged: (v) async {
                await store.change((s) => s.copyWith(reminders: v));
                if (v && !await Reminders.ask()) {
                  toast(_allow);
                }
              },
            ),
          if (Push.canReceive && !me.guest)
            SwitchRow(
              icon: LucideIcons.bell,
              title: 'Changes in your groups',
              value: settings.push,
              onChanged: (v) => attempt(() async {
                if (!await store.setPush(v)) {
                  toast(_allow);
                }
              }),
            ),
        ]),
        const SectionTitle('Your data'),
        Panel.rows([
          ChoiceField(
            icon: LucideIcons.download,
            label: 'Back up',
            value: null,
            onTap: () => attempt(() async {
              toast('Making a backup');
              final b = await makeBackup(ref.read(storeProvider), me, ref.read(allGroupsProvider).value ?? const []);
              if (await saveJsonFile('splitlr-backup-${dayKey(today())}.json', b.encode())) {
                toast('Backup saved');
              }
            }),
          ),
          ChoiceField(
            icon: LucideIcons.upload,
            label: 'Restore',
            value: null,
            onTap: () => attempt(() async {
              final file = await openTextFile(label: 'Splitlr backup', extensions: const ['json']);
              if (file == null) return;
              final b = Backup.decode(file.$2);
              if (!context.mounted ||
                  !await confirm(
                    context,
                    title: 'Restore the backup of ${shortDay(b.made)}?',
                    text: 'It brings back what is missing. Anything newer stays as it is.',
                    action: 'Restore',
                  )) {
                return;
              }
              final r = await restoreBackup(
                b,
                ref.read(storeProvider),
                me,
                ref.read(allGroupsProvider).value ?? const [],
              );
              toast(
                r.records + r.groups == 0
                    ? 'Nothing was missing'
                    : 'Brought back ${r.records} records${r.groups == 0 ? '' : ' and ${r.groups} ${r.groups == 1 ? 'group' : 'groups'}'}',
              );
            }),
          ),
          ChoiceField(
            icon: LucideIcons.fileDown,
            label: 'Bring from Splitwise',
            value: null,
            onTap: () => context.push('/import'),
          ),
          if (deleted.isNotEmpty)
            ChoiceField(
              icon: LucideIcons.trash2,
              label: 'Recently deleted',
              value: '${deleted.length}',
              onTap: () => context.push('/settings/deleted'),
            ),
        ]),
        const SectionTitle('About'),
        Panel.rows([
          ChoiceField(
            icon: LucideIcons.scale,
            label: 'Open source licences',
            value: null,
            onTap: () => showLicensePage(context: context, applicationName: 'Splitlr'),
          ),
          ChoiceField(
            icon: LucideIcons.info,
            label: 'Version',
            value: AppConfig.version,
            onTap: () => showSheet<void>(context, (_) => const _LastStart()),
          ),
          if (!me.guest)
            ChoiceField(icon: LucideIcons.logOut, label: 'Sign out', value: null, onTap: () => _signOut(context, ref)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 14, 2, 0),
          child: Text(
            'Splitlr never moves money\nExchange rates from frankfurter.dev',
            style: Type.small.copyWith(color: c.muted),
          ),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final synced = await ref.read(cloudProvider)!.allSynced();
    if (!context.mounted) return;
    if (!await confirm(
      context,
      title: 'Sign out?',
      text: synced
          ? 'Everything is saved in your account'
          : 'Some changes are not saved yet. Go online first, or you lose them.',
      action: synced ? 'Sign out' : 'Sign out anyway',
      danger: !synced,
    )) {
      return;
    }
    await Pin(ref.read(prefsProvider)).clear();
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(lock: LockScope.off, biometrics: false, push: false));
    await ref.read(sessionProvider.notifier).signOut();
    // The browser keeps the old account's data in memory until it reloads.
    reloadPage();
  }
}

class DeletedGroupsPage extends ConsumerWidget {
  const DeletedGroupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(meProvider).uid;
    final gone = (ref.watch(allGroupsProvider).value ?? const <Group>[]).where((g) => g.deleted).toList();
    return AppPage(
      title: 'Recently deleted',
      fallback: '/settings',
      children: [
        if (gone.isEmpty)
          Panel(
            padding: const EdgeInsets.all(24),
            child: Text('Nothing here', style: Type.heading),
          )
        else
          Panel.rows([
            for (final g in gone)
              RowTile(
                leading: IconBadge(groupIcon(g.kind)),
                title: g.isDirect
                    ? 'With ${g.members.values.where((m) => m.uid != uid).firstOrNull?.name ?? 'a friend'}'
                    : g.name,
                subtitle: nameList(g.active.where((m) => m.uid != uid).map((m) => m.name.split(' ').first)),
                trailing: TextButton(
                  onPressed: () {
                    attempt(() => ref.read(ledgerProvider).setGroupDeleted(g, false));
                    toast('${g.isDirect ? 'Shared bills' : g.name} restored');
                  },
                  child: const Text('Restore'),
                ),
              ),
          ]),
      ],
    );
  }
}

/// What the last start did, and when. Seconds since the page or the app was opened.
class _LastStart extends StatelessWidget {
  const _LastStart();

  @override
  Widget build(BuildContext context) => SheetBody(
    title: 'Last start',
    padded: false,
    children: [
      for (final (what, at) in StartTimes.all)
        RowTile(
          title: what,
          titleStyle: Type.body,
          dense: true,
          trailing: Text('${(at / 1000).toStringAsFixed(1)} s', style: Type.amount),
        ),
      const SizedBox(height: 8),
    ],
  );
}
