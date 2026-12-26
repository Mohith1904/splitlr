import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../ui/activity.dart';
import '../ui/expense_editor.dart';
import '../ui/expense_page.dart';
import '../ui/group_page.dart';
import '../ui/group_settings.dart';
import '../ui/friends.dart';
import '../ui/groups.dart';
import '../ui/home.dart';
import '../ui/import_page.dart';
import '../ui/invite.dart';
import '../ui/kit.dart' show AppPage, EmptyNote, LeaveGuard, ModalWatcher, PaletteOf;
import '../ui/loan_editor.dart';
import '../ui/lock.dart';
import '../ui/make_public.dart';
import '../ui/motion.dart';
import '../ui/number_page.dart';
import '../ui/pool_page.dart';
import '../ui/prefill.dart';
import '../ui/private.dart';
import '../ui/search.dart';
import '../ui/settings.dart';
import '../ui/settle.dart';
import '../ui/shell.dart';
import '../ui/spending.dart';
import '../ui/welcome.dart';
import 'config.dart';
import 'state.dart' show Session;

GoRouter buildRouter(ValueListenable<Me?> session, Session Function() who) {
  GoRouter.optionURLReflectsImperativeAPIs = true;

  Page<void> tab(GoRouterState s, Widget child) => CustomTransitionPage(
    key: s.pageKey,
    child: child,
    transitionDuration: Motion.enter,
    reverseTransitionDuration: Motion.leave,
    transitionsBuilder: (_, animation, next, child) => SoftPage(animation, next, rise: 8, child: child),
  );
  String gid(GoRouterState s) => s.pathParameters['gid']!;

  /// Starts the page anew when a link or a notification opens the same kind of page for
  /// something else. Otherwise it would go on showing the first one.
  Widget own(GoRouterState s, Widget page) => KeyedSubtree(key: ValueKey('${s.uri}'), child: page);

  final router = GoRouter(
    refreshListenable: session,
    observers: [ModalWatcher()],
    redirect: (context, state) {
      final known = session.value != null;
      final at = state.uri.path;
      if (!known && at != '/welcome') {
        final to = state.uri.toString();
        return to == '/' ? '/welcome' : '/welcome?next=${Uri.encodeQueryComponent(to)}';
      }
      if (known && at == '/welcome') return afterSignIn(who(), state.uri.queryParameters['next']);
      // Nobody can find you without an account.
      if (at == '/number' && session.value!.guest && !AppConfig.preview) return '/';
      return null;
    },
    errorBuilder: (_, _) => const AppPage(
      title: 'Not found',
      children: [EmptyNote(title: 'There is nothing at this address', text: 'Check the link, or go back home.')],
    ),
    routes: [
      GoRoute(
        path: '/welcome',
        builder: (_, s) => WelcomePage(next: s.uri.queryParameters['next']),
      ),
      GoRoute(
        path: '/number',
        builder: (_, s) => NumberPage(next: s.uri.queryParameters['next']),
      ),
      ShellRoute(
        observers: [ModalWatcher()],
        builder: (_, s, child) => Shell(path: s.uri.path, child: child),
        routes: [
          GoRoute(path: '/', pageBuilder: (_, s) => tab(s, const HomePage())),
          GoRoute(path: '/friends', pageBuilder: (_, s) => tab(s, const FriendsPage())),
          GoRoute(path: '/groups', pageBuilder: (_, s) => tab(s, const GroupsPage())),
          GoRoute(path: '/activity', pageBuilder: (_, s) => tab(s, const ActivityPage())),
          GoRoute(
            path: '/private',
            pageBuilder: (_, s) => tab(s, const PrivateGate(child: PrivatePage())),
          ),
          GoRoute(path: '/spending', pageBuilder: (_, s) => tab(s, const SpendingPage())),

          GoRoute(
            path: '/add',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => ExpenseEditor(prefill: s.extra as Prefill?),
          ),
          GoRoute(
            path: '/spending/:sid',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => own(s, ExpenseEditor(spendId: s.pathParameters['sid'])),
          ),

          GoRoute(path: '/groups/new', onExit: LeaveGuard.mayLeave, builder: (_, _) => const NewGroupPage()),
          GoRoute(path: '/groups/:gid', builder: (_, s) => own(s, GroupPage(gid(s)))),
          GoRoute(
            path: '/groups/:gid/invite',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => own(s, InvitePage(gid(s))),
          ),
          GoRoute(path: '/groups/:gid/settings', builder: (_, s) => GroupSettingsPage(gid(s))),
          GoRoute(
            path: '/groups/:gid/split',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => own(s, DefaultSplitPage(gid(s))),
          ),
          GoRoute(path: '/groups/:gid/deleted', builder: (_, s) => DeletedEntriesPage(gid(s))),
          GoRoute(path: '/groups/:gid/pool', builder: (_, s) => own(s, PoolPage(gid(s)))),
          GoRoute(
            path: '/groups/:gid/settle',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) {
              final q = s.uri.queryParameters;
              return own(s, SettlePage(gid: gid(s), from: q['from'], to: q['to'], editId: q['edit']));
            },
          ),
          GoRoute(
            path: '/groups/:gid/e/:eid',
            builder: (_, s) => own(s, ExpensePage(gid: gid(s), eid: s.pathParameters['eid']!)),
          ),
          GoRoute(
            path: '/groups/:gid/e/:eid/edit',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => own(s, ExpenseEditor(groupId: gid(s), entryId: s.pathParameters['eid'])),
          ),

          GoRoute(
            path: '/private/add',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => PrivateGate(child: LoanEditor(prefill: s.extra as Prefill?)),
          ),
          GoRoute(
            path: '/private/loan/:lid',
            onExit: LeaveGuard.mayLeave,
            builder: (_, s) => PrivateGate(child: own(s, LoanEditor(loanId: s.pathParameters['lid']))),
          ),
          GoRoute(
            path: '/private/deleted',
            builder: (_, s) => PrivateGate(child: DeletedLoansPage(s.uri.queryParameters['who'])),
          ),
          GoRoute(
            path: '/private/:pid/show',
            builder: (_, s) => PrivateGate(child: own(s, MakePublicPage(s.pathParameters['pid']!))),
          ),
          GoRoute(
            path: '/private/:pid',
            builder: (_, s) => PrivateGate(child: PrivatePersonPage(s.pathParameters['pid']!)),
          ),

          GoRoute(
            path: '/people/:key',
            // On the website this is the list of friends with one of them open.
            pageBuilder: (context, s) {
              final page = PersonPage(s.pathParameters['key']!);
              return context.wide ? tab(s, page) : MaterialPage(key: s.pageKey, child: page);
            },
          ),
          GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
          GoRoute(path: '/settings/deleted', builder: (_, _) => const DeletedGroupsPage()),
          GoRoute(path: '/import', builder: (_, _) => const ImportPage()),
          GoRoute(path: '/join', builder: (_, _) => const JoinPage()),
          GoRoute(
            path: '/join/:gid/:token',
            builder: (_, s) => own(s, AcceptInvitePage(gid(s), s.pathParameters['token']!)),
          ),
        ],
      ),
    ],
  );
  // A sheet or a menu belongs to the page it was opened on, however that is left.
  Object? page() => router.routerDelegate.currentConfiguration.isEmpty ? null : router.state.pageKey;
  var last = page();
  router.routerDelegate.addListener(() {
    final now = page();
    if (now != last) ModalWatcher.closeAll();
    last = now;
  });
  return router;
}
